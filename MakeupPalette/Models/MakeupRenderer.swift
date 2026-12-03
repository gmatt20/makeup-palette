import UIKit

/// What a renderer can draw beyond tinted products. The palette hides controls
/// the active renderer can't honor instead of offering ones that do nothing.
struct RendererCapabilities: OptionSet {
  let rawValue: Int

  /// Matte / satin / gloss / shimmer.
  static let finishes = RendererCapabilities(rawValue: 1 << 0)
  /// Parametric brow shapes (`BrowShape`).
  static let browShapes = RendererCapabilities(rawValue: 1 << 1)
  /// Skin smoothing and teeth whitening (`TouchUps`).
  static let touchUps = RendererCapabilities(rawValue: 1 << 2)
}

/// Something that draws a `MakeupLook` on a face: the 3D stand-in, the user's
/// photo, or a live camera later.
///
/// A renderer knows nothing about the palette, undo, or persistence — it is
/// handed finished looks by `StudioMakeupBridge`, which also guarantees that
/// `render` is never called again until the previous call returns.
@MainActor
protocol MakeupRenderer: AnyObject {
  var capabilities: RendererCapabilities { get }
  /// False while the renderer is still loading its face.
  var isReady: Bool { get }
  /// Called by the renderer when `isReady` becomes true.
  var onReady: (() -> Void)? { get set }
  /// The subject's own skin color, when the renderer can measure it.
  var skinTone: MakeupColor? { get }

  /// Draws `look`. Throws if it could not; the previous look stays visible.
  func render(_ look: MakeupLook) async throws
  /// Sets the light the face is shown under. Takes effect on the next
  /// `render`; the bridge always renders after calling this.
  func setLight(_ light: StudioLight)
  /// Shows the bare face (true) or the made-up face (false).
  func setShowingOriginal(_ showing: Bool)
  /// The face as currently drawn, for sharing.
  func snapshot() async -> UIImage?
}
