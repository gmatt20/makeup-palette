import CoreGraphics
import CoreImage

/// Paints a `MakeupLook` onto one photo of a face.
///
/// A value holding the photo and its face geometry; `render` is pure and safe
/// to run off the main thread. The tint math deliberately matches the 3D
/// face's (`MakeupBlend`): a product's color is shaded by the skin's own
/// lightness, so detail and shadow show through like real makeup.
struct PhotoCompositor: @unchecked Sendable {
  let source: CGImage
  let geometry: FaceGeometry

  /// Products are layered in the order they're applied in real life.
  private static let layerOrder: [MakeupCategory] = [
    .foundation, .concealer, .bronzer, .contour, .blush, .highlight,
    .eyeshadow, .eyeliner, .mascara, .brow, .lipLiner, .lips
  ]

  // Color management off: the blend math works on sRGB values directly, the
  // same way the 3D face's texture composer does.
  private static let context = CIContext(options: [
    .workingColorSpace: NSNull(),
    .outputColorSpace: NSNull()
  ])

  private var size: CGSize { CGSize(width: source.width, height: source.height) }
  private var extent: CGRect { CGRect(origin: .zero, size: size) }
  private var masks: PhotoMaskBuilder { PhotoMaskBuilder(geometry: geometry, size: size) }

  func render(_ look: MakeupLook, light: StudioLight = .off) -> CGImage? {
    let masks = masks
    var current = CIImage(cgImage: source, options: [.colorSpace: NSNull()])

    if look.touchUps.skinSmoothing > 0 {
      let sigma = Double(geometry.faceWidth) * 0.012
      let blurred = current.clampedToExtent().applyingGaussianBlur(sigma: sigma).cropped(to: extent)
      current = blend(blurred, over: current, mask: masks.skinMask(),
                      amount: 0.7 * CGFloat(look.touchUps.skinSmoothing))
    }

    // Shading always comes from the (smoothed) bare face, never from a
    // product already painted, so layers don't darken each other.
    let lightness = current.applyingFilter("CIColorControls", parameters: [kCIInputSaturationKey: 0])

    for category in Self.layerOrder {
      guard let option = look.effects[category] else { continue }
      let strength = CGFloat(look.strength(for: category))
      guard strength > 0 else { continue }
      let finish = look.finish(for: category)
      let mask = masks.mask(for: category, browShape: look.browShape)

      current = blend(tint(lightness, with: option.tint, finish: finish),
                      over: current, mask: mask, amount: 0.8 * strength)
      if let shine = shine(finish, lightness: lightness) {
        let white = CIImage(color: .white).cropped(to: extent)
        current = blend(white, over: current, mask: multiply(shine, mask), amount: strength)
      }
    }

    if look.touchUps.teethWhitening > 0 {
      let whitened = current.applyingFilter("CIColorControls", parameters: [
        kCIInputSaturationKey: 0.4,
        kCIInputBrightnessKey: 0.05
      ])
      current = blend(whitened, over: current, mask: masks.teethMask(),
                      amount: 0.9 * CGFloat(look.touchUps.teethWhitening))
    }

    if light.isOn {
      // The light falls on everything, makeup included, so it goes on last.
      let gain = light.gain
      current = current.applyingFilter("CIColorMatrix", parameters: [
        "inputRVector": CIVector(x: CGFloat(gain.red), y: 0, z: 0, w: 0),
        "inputGVector": CIVector(x: 0, y: CGFloat(gain.green), z: 0, w: 0),
        "inputBVector": CIVector(x: 0, y: 0, z: CGFloat(gain.blue), w: 0)
      ])
    }

    return Self.context.createCGImage(
      current, from: extent, format: .RGBA8,
      colorSpace: source.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)
    )
  }

  /// The subject's skin color, for matching a foundation shade.
  ///
  /// Samples a few patches of bare skin and keeps the best-lit one: shadow
  /// makes skin read darker than it is, and a foundation chosen from a shaded
  /// cheek comes out several shades too deep.
  func skinTone() -> MakeupColor? {
    let image = CIImage(cgImage: source, options: [.colorSpace: NSNull()])
    let radius = geometry.faceWidth * 0.035
    var best: MakeupColor?
    var bestLightness: Float = -1
    for point in masks.skinSamplePoints() {
      // Core Image's origin is bottom-left.
      let rect = CGRect(x: point.x - radius, y: size.height - point.y - radius,
                        width: radius * 2, height: radius * 2).intersection(extent)
      guard !rect.isEmpty else { continue }
      let average = image.applyingFilter("CIAreaAverage", parameters: [
        kCIInputExtentKey: CIVector(cgRect: rect)
      ])
      var pixel = [UInt8](repeating: 0, count: 4)
      Self.context.render(average, toBitmap: &pixel, rowBytes: 4,
                          bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                          format: .RGBA8, colorSpace: nil)
      let color = MakeupColor(red: Float(pixel[0]) / 255, green: Float(pixel[1]) / 255,
                              blue: Float(pixel[2]) / 255)
      let lightness = 0.2126 * color.red + 0.7152 * color.green + 0.0722 * color.blue
      if lightness > bestLightness {
        bestLightness = lightness
        best = color
      }
    }
    return best
  }

  // MARK: - Blend steps

  /// `color` shaded by the skin's lightness. Matte flattens that shading.
  private func tint(_ lightness: CIImage, with color: MakeupColor, finish: MakeupFinish) -> CIImage {
    let (scale, bias): (CGFloat, CGFloat) = finish == .matte ? (0.30, 0.66) : (0.55, 0.45)
    let rgb = [CGFloat(color.red), CGFloat(color.green), CGFloat(color.blue)]
    return lightness.applyingFilter("CIColorMatrix", parameters: [
      "inputRVector": CIVector(x: scale * rgb[0], y: 0, z: 0, w: 0),
      "inputGVector": CIVector(x: 0, y: scale * rgb[1], z: 0, w: 0),
      "inputBVector": CIVector(x: 0, y: 0, z: scale * rgb[2], w: 0),
      "inputBiasVector": CIVector(x: bias * rgb[0], y: bias * rgb[1], z: bias * rgb[2], w: 0)
    ])
  }

  /// Where white light is added for finishes that shine, as a mask.
  private func shine(_ finish: MakeupFinish, lightness: CIImage) -> CIImage? {
    switch finish {
    case .matte, .satin:
      return nil
    case .gloss:
      // Only what was already catching light gets a wet-looking highlight.
      return remap(lightness, scale: 2.2, bias: -1.25, gain: 0.55)
    case .shimmer:
      guard let noise = CIFilter(name: "CIRandomGenerator")?.outputImage else { return nil }
      // Sparse bright flecks, enlarged so they survive display scaling.
      let flecks = remap(
        noise.samplingNearest().transformed(by: CGAffineTransform(scaleX: 2, y: 2)).cropped(to: extent),
        scale: 30, bias: -28.95, gain: 0.6
      )
      let glow = remap(lightness, scale: 2, bias: -1, gain: 0.18)
      return flecks.applyingFilter("CIAdditionCompositing", parameters: [
        kCIInputBackgroundImageKey: glow
      ])
    }
  }

  /// `clamp(red * scale + bias) * gain` on every channel, as a gray image.
  private func remap(_ image: CIImage, scale: CGFloat, bias: CGFloat, gain: CGFloat) -> CIImage {
    let row = CIVector(x: scale, y: 0, z: 0, w: 0)
    return image
      .applyingFilter("CIColorMatrix", parameters: [
        "inputRVector": row, "inputGVector": row, "inputBVector": row,
        "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0),
        "inputBiasVector": CIVector(x: bias, y: bias, z: bias, w: 1)
      ])
      .applyingFilter("CIColorClamp")
      .applyingFilter("CIColorMatrix", parameters: [
        "inputRVector": CIVector(x: gain, y: 0, z: 0, w: 0),
        "inputGVector": CIVector(x: 0, y: gain, z: 0, w: 0),
        "inputBVector": CIVector(x: 0, y: 0, z: gain, w: 0)
      ])
  }

  private func multiply(_ a: CIImage, _ b: CIImage) -> CIImage {
    a.applyingFilter("CIMultiplyCompositing", parameters: [kCIInputBackgroundImageKey: b])
  }

  /// `top` over `bottom` where `mask` is white, scaled by `amount`.
  private func blend(_ top: CIImage, over bottom: CIImage, mask: CIImage, amount: CGFloat) -> CIImage {
    let a = min(max(amount, 0), 1)
    let scaled = mask.applyingFilter("CIColorMatrix", parameters: [
      "inputRVector": CIVector(x: a, y: 0, z: 0, w: 0),
      "inputGVector": CIVector(x: 0, y: a, z: 0, w: 0),
      "inputBVector": CIVector(x: 0, y: 0, z: a, w: 0)
    ])
    return top.applyingFilter("CIBlendWithMask", parameters: [
      kCIInputBackgroundImageKey: bottom,
      kCIInputMaskImageKey: scaled
    ])
  }
}
