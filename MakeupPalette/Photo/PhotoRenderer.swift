import Observation
import UIKit

/// Draws a `MakeupLook` on the user's own photo.
///
/// The second renderer behind the bridge, beside the 3D face. Everything runs
/// on device: Vision finds the face once when the photo is loaded, and each
/// render repaints the look from those landmarks. Because it works from a
/// real face, it can also draw brow shapes and touch-ups, and measure skin tone.
@MainActor
@Observable
final class PhotoRenderer: MakeupRenderer {
  let capabilities: RendererCapabilities = [.finishes, .browShapes, .touchUps]

  /// What the photo view shows: the made-up photo, or the original while comparing.
  private(set) var displayImage: UIImage?
  private(set) var skinTone: MakeupColor?

  @ObservationIgnored var onReady: (() -> Void)?
  @ObservationIgnored private var compositor: PhotoCompositor?
  @ObservationIgnored private var original: UIImage?
  @ObservationIgnored private var rendered: UIImage?
  @ObservationIgnored private var showsOriginal = false
  @ObservationIgnored private var light = StudioLight.off
  /// The bare photo under the current light, for before/after. Nil until the
  /// next render redraws it.
  @ObservationIgnored private var litOriginal: UIImage?

  /// Longest side photos are scaled down to. Enough detail for a phone screen
  /// while keeping each render fast.
  private static let maxDimension: CGFloat = 1400

  var isReady: Bool { compositor != nil }

  /// Takes a new photo. Throws `FaceAnalysisError` if no usable face is found,
  /// leaving any previous photo in place.
  func load(_ image: UIImage) async throws {
    let normalized = Self.normalized(image)
    guard let cgImage = normalized.cgImage else { throw FaceAnalysisError.noFace }
    let compositor = try await Task.detached(priority: .userInitiated) {
      PhotoCompositor(source: cgImage, geometry: try PhotoFaceAnalyzer.analyze(cgImage))
    }.value
    let tone = await Task.detached { compositor.skinTone() }.value

    self.compositor = compositor
    original = normalized
    litOriginal = nil
    rendered = nil
    skinTone = tone
    showsOriginal = false
    displayImage = normalized
    onReady?()
  }

  /// The photo as loaded (scaled, upright), for saving between launches.
  var photo: UIImage? { original }

  func render(_ look: MakeupLook) async throws {
    guard let image = await image(for: look) else { return }
    rendered = image
    if litOriginal == nil {
      // Compare should show the same light with the makeup taken off.
      litOriginal = light.isOn ? await self.image(for: .none) : original
    }
    displayImage = showsOriginal ? (litOriginal ?? original) : image
  }

  func setLight(_ light: StudioLight) {
    guard light != self.light else { return }
    self.light = light
    litOriginal = nil
  }

  /// `look` painted on the photo, without changing what is displayed. Used by
  /// side-by-side previews.
  func image(for look: MakeupLook) async -> UIImage? {
    guard let compositor else { return nil }
    let scale = original?.scale ?? 1
    let light = light
    return await Task.detached(priority: .userInitiated) {
      compositor.render(look, light: light).map { UIImage(cgImage: $0, scale: scale, orientation: .up) }
    }.value
  }

  func setShowingOriginal(_ showing: Bool) {
    showsOriginal = showing
    displayImage = showing ? (litOriginal ?? original) : (rendered ?? original)
  }

  func snapshot() async -> UIImage? {
    rendered ?? original
  }

  /// Redraws the photo upright in sRGB at a bounded size, so landmark
  /// coordinates, masks, and pixels all share one coordinate space.
  private static func normalized(_ image: UIImage) -> UIImage {
    let longest = max(image.size.width, image.size.height)
    let ratio = longest > maxDimension ? maxDimension / longest : 1
    let size = CGSize(width: (image.size.width * ratio).rounded(),
                      height: (image.size.height * ratio).rounded())
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    format.preferredRange = .standard
    return UIGraphicsImageRenderer(size: size, format: format).image { _ in
      image.draw(in: CGRect(origin: .zero, size: size))
    }
  }
}

/// Keeps the user's photo between launches, on device only.
enum PhotoSubjectStore {
  private static var url: URL {
    FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
      .appendingPathComponent("Glammie/subject.jpg")
  }

  static func save(_ image: UIImage) {
    guard let data = image.jpegData(compressionQuality: 0.9) else { return }
    try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                             withIntermediateDirectories: true)
    try? data.write(to: url, options: .atomic)
  }

  static func load() -> UIImage? {
    (try? Data(contentsOf: url)).flatMap(UIImage.init(data:))
  }

  static func delete() {
    try? FileManager.default.removeItem(at: url)
  }
}
