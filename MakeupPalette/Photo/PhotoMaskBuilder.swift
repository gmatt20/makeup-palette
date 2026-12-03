import CoreGraphics
import CoreImage

/// Draws the soft grayscale mask for each product from a face's landmark
/// points: white where the product goes, black elsewhere, feathered at the
/// edges. Every size is a fraction of the face's width, so the same recipe
/// fits a close-up or a face that is small in the frame.
///
/// These recipes are the photo renderer's counterpart to the 3D model's baked
/// UV masks. They are code, not artwork, so they need no licensing and adapt
/// to any face.
struct PhotoMaskBuilder {
  let geometry: FaceGeometry
  let size: CGSize

  /// The face-width unit.
  private var u: CGFloat { geometry.faceWidth }
  private var up: CGVector { geometry.up }

  func mask(for category: MakeupCategory, browShape: BrowShape?) -> CIImage {
    switch category {
    case .lips:
      return draw(blur: 0.006) { context in
        context.addPath(Self.closedPath(geometry.outerLips))
        if geometry.innerLips.count >= 3 {
          context.addPath(Self.closedPath(geometry.innerLips))
        }
        context.fillPath(using: .evenOdd)
      }

    case .lipLiner:
      return draw(blur: 0.004) { context in
        context.addPath(Self.closedPath(geometry.outerLips))
        context.setLineWidth(0.012 * u)
        context.strokePath()
      }

    case .brow:
      let softness = browShape?.softness ?? 1
      return draw(blur: 0.005 * softness) { context in
        for brow in geometry.eyebrows {
          if let browShape {
            let ends = browEnds(brow)
            let outline = browShape.outline(head: ends.head, tail: ends.tail, up: up)
            context.addPath(Self.polygon(outline))
            context.fillPath()
          } else {
            let path = Self.closedPath(brow)
            context.addPath(path)
            context.fillPath()
            context.addPath(path)
            context.setLineWidth(0.01 * u)
            context.strokePath()
          }
        }
      }

    case .eyeliner:
      return draw(blur: 0.0025) { context in
        for eye in geometry.eyes {
          var lid = upperLid(eye).map { $0.moved(up, by: 0.004 * u) }
          guard let corner = lid.last else { continue }
          // A small wing, out and up from the outer corner.
          let outward = geometry.outward(from: corner)
          let wing = CGVector(dx: outward.dx * 0.75 + up.dx * 0.5, dy: outward.dy * 0.75 + up.dy * 0.5)
          lid.append(corner.moved(wing.normalized, by: 0.035 * u))
          context.addPath(Self.openPath(lid))
          context.setLineWidth(0.010 * u)
          context.setLineCap(.round)
          context.strokePath()
        }
      }

    case .mascara:
      return draw(blur: 0.006) { context in
        for eye in geometry.eyes {
          let lid = upperLid(eye).map { $0.moved(up, by: 0.009 * u) }
          context.addPath(Self.openPath(lid))
          context.setLineWidth(0.016 * u)
          context.setLineCap(.round)
          context.strokePath()
        }
      }

    case .eyeshadow:
      return draw(blur: 0.018) { context in
        for eye in geometry.eyes {
          let lid = upperLid(eye)
          guard lid.count >= 2, let outer = lid.last else { continue }
          let eyeCenter = eye.centroid
          let brow = geometry.eyebrows.map(\.centroid)
            .min { $0.distance(to: eyeCenter) < $1.distance(to: eyeCenter) } ?? eyeCenter
          // Cover a little over half of the lid-to-brow gap.
          let height = CGVector(from: eyeCenter, to: brow).dot(up) * 0.55
          let outward = geometry.outward(from: outer)
          var top = lid.map { $0.moved(up, by: height) }
          top[top.count - 1] = top[top.count - 1].moved(outward, by: 0.03 * u)
          context.addPath(Self.closedPath(lid + top.reversed()))
          context.fillPath()
        }
      }

    case .blush:
      return draw(blur: 0.05) { context in
        for cheek in cheeks() {
          ellipse(context, at: cheek.center.moved(up, by: 0.02 * u),
                  along: cheek.sweep, radii: CGSize(width: 0.12 * u, height: 0.075 * u))
        }
      }

    case .bronzer:
      return draw(blur: 0.05) { context in
        for cheek in cheeks() {
          let low = cheek.center.moved(cheek.outward, by: 0.05 * u).moved(up, by: -0.06 * u)
          ellipse(context, at: low, along: cheek.sweep,
                  radii: CGSize(width: 0.11 * u, height: 0.06 * u))
          let temple = cheek.eye.moved(up, by: 0.30 * u).moved(cheek.outward, by: 0.16 * u)
          ellipse(context, at: temple, along: cheek.sweep,
                  radii: CGSize(width: 0.08 * u, height: 0.06 * u))
        }
      }

    case .contour:
      return draw(blur: 0.028) { context in
        context.setLineCap(.round)
        for cheek in cheeks() {
          // The hollow under the cheekbone: from near the ear toward the mouth.
          let start = cheek.center.moved(cheek.outward, by: 0.16 * u).moved(up, by: -0.01 * u)
          context.move(to: start)
          context.addLine(to: start.mixed(with: cheek.mouthCorner, 0.5))
          context.setLineWidth(0.035 * u)
          context.strokePath()
        }
        // Down each side of the nose.
        let right = CGVector(dx: -up.dy, dy: up.dx)
        for side in [CGFloat(-1), 1] where geometry.noseCrest.count >= 2 {
          let line = geometry.noseCrest.map { $0.moved(right, by: side * 0.035 * u) }
          context.addPath(Self.openPath(line))
          context.setLineWidth(0.012 * u)
          context.strokePath()
        }
      }

    case .highlight:
      return draw(blur: 0.014) { context in
        for cheek in cheeks() {
          let top = cheek.center.moved(up, by: 0.085 * u).moved(cheek.outward, by: 0.04 * u)
          ellipse(context, at: top, along: cheek.sweep,
                  radii: CGSize(width: 0.07 * u, height: 0.026 * u))
        }
        if geometry.noseCrest.count >= 2 {
          context.addPath(Self.openPath(geometry.noseCrest))
          context.setLineWidth(0.014 * u)
          context.setLineCap(.round)
          context.strokePath()
        }
        // Cupid's bow: just above the top of the lips.
        if let lipTop = geometry.outerLips.max(by: { height(of: $0) < height(of: $1) }) {
          let bow = CGPoint(x: geometry.outerLips.centroid.x, y: lipTop.y).moved(up, by: 0.014 * u)
          ellipse(context, at: bow, along: up, radii: CGSize(width: 0.014 * u, height: 0.014 * u))
        }
      }

    case .concealer:
      return draw(blur: 0.022) { context in
        let right = CGVector(dx: -up.dy, dy: up.dx)
        for eye in geometry.eyeCenters {
          ellipse(context, at: eye.moved(up, by: -0.085 * u), along: right,
                  radii: CGSize(width: 0.08 * u, height: 0.035 * u))
        }
      }

    case .foundation:
      return skinMask()
    }
  }

  /// The skin of the face: inside the jawline and an estimated forehead,
  /// minus the eyes, brows, and lips. Used for foundation and skin smoothing.
  func skinMask() -> CIImage {
    draw(blur: 0.03) { context in
      guard let first = geometry.contour.first, let last = geometry.contour.last else { return }
      let path = CGMutablePath()
      path.addPath(Self.openPath(geometry.contour))
      // Vision's contour stops at the temples; close it with a forehead arc.
      path.addCurve(
        to: first,
        control1: last.moved(up, by: 0.62 * u),
        control2: first.moved(up, by: 0.62 * u)
      )
      path.closeSubpath()
      context.addPath(path)
      context.fillPath()

      // Knock the features back out.
      context.setFillColor(gray: 0, alpha: 1)
      context.setStrokeColor(gray: 0, alpha: 1)
      let features: [(points: [CGPoint], margin: CGFloat)] =
        geometry.eyes.map { ($0, 0.035) }
        + geometry.eyebrows.map { ($0, 0.02) }
        + [(geometry.outerLips, 0.012)]
      for (feature, margin) in features {
        let path = Self.closedPath(feature)
        context.addPath(path)
        context.fillPath()
        context.addPath(path)
        context.setLineWidth(margin * u)
        context.strokePath()
      }
    }
  }

  /// Inside the mouth, where teeth show when the lips are parted.
  func teethMask() -> CIImage {
    draw(blur: 0.003) { context in
      guard geometry.innerLips.count >= 3 else { return }
      context.addPath(Self.closedPath(geometry.innerLips))
      context.fillPath()
    }
  }

  /// Points that are reliably bare skin, for measuring skin tone: each cheek
  /// and the middle of the forehead.
  func skinSamplePoints() -> [CGPoint] {
    let forehead = geometry.eyebrows.map(\.centroid).centroid.moved(up, by: 0.12 * u)
    return cheeks().map { $0.center.moved(up, by: -0.02 * u) } + [forehead]
  }

  // MARK: - Face anchors

  private struct Cheek {
    var eye: CGPoint
    var mouthCorner: CGPoint
    /// Middle of the cheek, the apple.
    var center: CGPoint
    var outward: CGVector
    /// Out and up toward the temple: the direction blush is swept.
    var sweep: CGVector
  }

  private func cheeks() -> [Cheek] {
    geometry.eyeCenters.map { eye in
      let outward = geometry.outward(from: eye)
      let mouthCorner = geometry.outerLips.max {
        CGVector(from: geometry.center, to: $0).dot(outward)
          < CGVector(from: geometry.center, to: $1).dot(outward)
      } ?? geometry.outerLips.centroid
      let center = eye.mixed(with: mouthCorner, 0.5).moved(outward, by: 0.10 * u)
      let sweep = CGVector(
        dx: outward.dx * 0.85 + up.dx * 0.5,
        dy: outward.dy * 0.85 + up.dy * 0.5
      ).normalized
      return Cheek(eye: eye, mouthCorner: mouthCorner, center: center, outward: outward, sweep: sweep)
    }
  }

  /// How far `point` sits toward the forehead, relative to the face center.
  private func height(of point: CGPoint) -> CGFloat {
    CGVector(from: geometry.center, to: point).dot(up)
  }

  /// The upper eyelid, ordered from the inner corner to the outer corner.
  private func upperLid(_ eye: [CGPoint]) -> [CGPoint] {
    guard let any = eye.first else { return [] }
    let outward = geometry.outward(from: eye.centroid)
    func reach(_ point: CGPoint) -> CGFloat { CGVector(from: any, to: point).dot(outward) }
    let sorted = eye.sorted { reach($0) < reach($1) }
    guard let inner = sorted.first, let outer = sorted.last else { return [] }
    // Points above the corner-to-corner line belong to the upper lid.
    let mid = inner.mixed(with: outer, 0.5)
    let upper = sorted.dropFirst().dropLast().filter { CGVector(from: mid, to: $0).dot(up) > 0 }
    return [inner] + upper + [outer]
  }

  /// A brow's head (nearest the nose) and tail (outer end).
  private func browEnds(_ brow: [CGPoint]) -> (head: CGPoint, tail: CGPoint) {
    let outward = geometry.outward(from: brow.centroid)
    func reach(_ point: CGPoint) -> CGFloat { CGVector(from: geometry.center, to: point).dot(outward) }
    let sorted = brow.sorted { reach($0) < reach($1) }
    return (sorted.first ?? .zero, sorted.last ?? .zero)
  }

  // MARK: - Drawing

  /// Renders white shapes on black, then feathers them by `blur` face-widths.
  private func draw(blur: CGFloat, _ shapes: (CGContext) -> Void) -> CIImage {
    let width = Int(size.width)
    let height = Int(size.height)
    let empty = CIImage(color: .black).cropped(to: CGRect(origin: .zero, size: size))
    guard width > 0, height > 0,
          let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue
          )
    else { return empty }

    context.setFillColor(gray: 0, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    // Landmarks use a top-left origin; Core Graphics bitmaps are bottom-left.
    context.translateBy(x: 0, y: CGFloat(height))
    context.scaleBy(x: 1, y: -1)
    context.setFillColor(gray: 1, alpha: 1)
    context.setStrokeColor(gray: 1, alpha: 1)
    context.setLineJoin(.round)
    shapes(context)

    guard let image = context.makeImage() else { return empty }
    let mask = CIImage(cgImage: image, options: [.colorSpace: NSNull()])
    let sigma = Double(blur * u)
    guard sigma > 0.3 else { return mask }
    return mask.clampedToExtent().applyingGaussianBlur(sigma: sigma).cropped(to: mask.extent)
  }

  private func ellipse(_ context: CGContext, at center: CGPoint, along axis: CGVector, radii: CGSize) {
    context.saveGState()
    context.translateBy(x: center.x, y: center.y)
    context.rotate(by: atan2(axis.dy, axis.dx))
    context.fillEllipse(in: CGRect(x: -radii.width, y: -radii.height,
                                   width: radii.width * 2, height: radii.height * 2))
    context.restoreGState()
  }

  private static func polygon(_ points: [CGPoint]) -> CGPath {
    let path = CGMutablePath()
    guard let first = points.first else { return path }
    path.move(to: first)
    points.dropFirst().forEach { path.addLine(to: $0) }
    path.closeSubpath()
    return path
  }

  /// A smooth closed curve through sparse landmark points.
  private static func closedPath(_ points: [CGPoint]) -> CGPath {
    let path = CGMutablePath()
    guard points.count >= 3 else { return polygon(points) }
    path.move(to: points[points.count - 1].mixed(with: points[0], 0.5))
    for index in points.indices {
      let next = points[(index + 1) % points.count]
      path.addQuadCurve(to: points[index].mixed(with: next, 0.5), control: points[index])
    }
    path.closeSubpath()
    return path
  }

  /// A smooth open curve that starts and ends exactly on its end points.
  private static func openPath(_ points: [CGPoint]) -> CGPath {
    let path = CGMutablePath()
    guard let first = points.first, let last = points.last else { return path }
    path.move(to: first)
    guard points.count > 2 else {
      path.addLine(to: last)
      return path
    }
    for index in 1..<(points.count - 1) {
      path.addQuadCurve(to: points[index].mixed(with: points[index + 1], 0.5), control: points[index])
    }
    path.addLine(to: last)
    return path
  }
}
