import Observation
import UIKit

/// A bridge with no renderer behind it: it edits, saves, and restores the look
/// so the palette works on its own. Pair it with `MockCameraEffectsView`, which
/// draws the look as badges.
@MainActor
@Observable
final class MockMakeupEffectBridge: LookEditingBridge {
  var editor: MakeupLookEditor
  private(set) var isShowingOriginal = false
  private(set) var light = StudioLight.off

  let isRendering = false
  let renderError: String? = nil
  let capabilities: RendererCapabilities = []
  let skinTone: MakeupColor? = nil

  @ObservationIgnored private let persistence: LookPersistence

  init(defaults: UserDefaults = .standard) {
    persistence = LookPersistence(defaults: defaults)
    editor = MakeupLookEditor(look: persistence.load())
  }

  func lookDidChange() {
    persistence.save(look)
  }

  func setShowingOriginal(_ showing: Bool) {
    isShowingOriginal = showing
  }

  func setLight(_ light: StudioLight) {
    self.light = light
  }

  func retryRender() {}

  func snapshot() async -> UIImage? { nil }
}
