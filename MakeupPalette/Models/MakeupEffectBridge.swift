import UIKit

/// The single seam between the makeup palette (MP) and whatever renders the
/// face (FC). The palette writes intent through these calls and reads back
/// `look`; it never touches a renderer. A renderer adapter (the 3D face today,
/// a live camera later) conforms to this and nothing in the palette changes.
@MainActor
protocol MakeupEffectBridge: AnyObject {
  /// The look being edited. Updates synchronously with every write, whether
  /// or not the renderer has caught up yet.
  var look: MakeupLook { get }

  var canUndo: Bool { get }
  var canRedo: Bool { get }

  /// True while the renderer shows the bare face for a before/after compare.
  var isShowingOriginal: Bool { get }
  /// True while the renderer is still drawing the latest look.
  var isRendering: Bool { get }
  /// Why the last render failed, or nil. The previous look stays on screen.
  var renderError: String? { get }

  /// Applies `option` to `category`, or clears the category when nil.
  func select(_ option: MakeupOption?, for category: MakeupCategory)
  /// Sets one product's own strength, 0...1.
  func setIntensity(_ value: Float, for category: MakeupCategory)
  /// Sets the master strength applied on top of every product, 0...1.
  func applyOpacity(_ value: Float)
  /// Replaces the whole look (a preset or a saved look) in one step.
  func applyLook(_ look: MakeupLook)
  /// Removes all makeup. Undoable.
  func resetAll()
  func undo()
  func redo()

  /// Sets a product's finish. Ignored for categories without finishes.
  func setFinish(_ finish: MakeupFinish, for category: MakeupCategory)
  /// Sets the brow shape, or removes it when nil.
  func setBrowShape(_ shape: BrowShape?)
  /// Sets the retouching amounts.
  func setTouchUps(_ touchUps: TouchUps)

  /// The mirror light. A viewing condition, not part of the look: it is not
  /// undone, saved with a look, or shared.
  var light: StudioLight { get }
  func setLight(_ light: StudioLight)

  /// What the active renderer can draw. The palette hides the rest.
  var capabilities: RendererCapabilities { get }
  /// The subject's own skin color, when the renderer can measure it.
  var skinTone: MakeupColor? { get }

  /// Shows the bare face (true) or the made-up face (false). Never edits the look.
  func setShowingOriginal(_ showing: Bool)
  /// Asks the renderer to draw the current look again after a failure.
  func retryRender()
  /// The face as currently rendered, for sharing. Nil when the renderer has
  /// no image to give.
  func snapshot() async -> UIImage?
}

extension MakeupEffectBridge {
  var opacity: Float { look.opacity }

  func selectedOption(for category: MakeupCategory) -> MakeupOption? {
    look.option(for: category)
  }
}

/// Shared editing behavior for bridges. A conforming bridge stores a
/// `MakeupLookEditor` and reacts in `lookDidChange()` (save, re-render); every
/// write call in `MakeupEffectBridge` is implemented here once, so the mock,
/// the 3D face, and any future renderer edit, undo, and redo identically.
@MainActor
protocol LookEditingBridge: MakeupEffectBridge {
  var editor: MakeupLookEditor { get set }
  /// Called after any edit that actually changed `look`.
  func lookDidChange()
}

extension LookEditingBridge {
  var look: MakeupLook { editor.look }
  var canUndo: Bool { editor.canUndo }
  var canRedo: Bool { editor.canRedo }

  func select(_ option: MakeupOption?, for category: MakeupCategory) {
    if editor.select(option, for: category) { lookDidChange() }
  }

  func setIntensity(_ value: Float, for category: MakeupCategory) {
    if editor.setIntensity(value, for: category) { lookDidChange() }
  }

  func applyOpacity(_ value: Float) {
    if editor.setOpacity(value) { lookDidChange() }
  }

  func applyLook(_ look: MakeupLook) {
    if editor.replace(with: look) { lookDidChange() }
  }

  func resetAll() {
    if editor.reset() { lookDidChange() }
  }

  func undo() {
    if editor.undo() { lookDidChange() }
  }

  func redo() {
    if editor.redo() { lookDidChange() }
  }

  func setFinish(_ finish: MakeupFinish, for category: MakeupCategory) {
    if editor.setFinish(finish, for: category) { lookDidChange() }
  }

  func setBrowShape(_ shape: BrowShape?) {
    if editor.setBrowShape(shape) { lookDidChange() }
  }

  func setTouchUps(_ touchUps: TouchUps) {
    if editor.setTouchUps(touchUps) { lookDidChange() }
  }
}
