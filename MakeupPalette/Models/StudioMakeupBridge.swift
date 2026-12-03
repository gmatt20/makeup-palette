import Observation
import UIKit

/// The app's bridge: it owns the look being edited (with undo and
/// persistence) and feeds it to whichever `MakeupRenderer` is active.
///
/// Edits land in `editor` synchronously — that is what `look` reads back — and
/// are saved straight away. Rendering is asynchronous, so this type runs a
/// **latest-value-wins render queue**: one loop draws the newest look, and
/// edits that arrive mid-render just mark it stale. A slider or color-wheel
/// drag always settles on its final value, and nothing is dropped because a
/// renderer was busy.
///
/// Switching renderer (3D face ↔ the user's photo) keeps the look, the undo
/// history, and the palette exactly as they are.
@MainActor
@Observable
final class StudioMakeupBridge: LookEditingBridge {
  var editor: MakeupLookEditor
  private(set) var renderer: any MakeupRenderer
  private(set) var isShowingOriginal = false
  private(set) var isRendering = false
  private(set) var renderError: String?
  private(set) var light: StudioLight

  @ObservationIgnored private let defaults: UserDefaults
  private static let lightKey = "studio.light.v1"
  @ObservationIgnored private let persistence: LookPersistence
  /// True when `look` has changed since the last render started.
  @ObservationIgnored private var needsRender = true
  @ObservationIgnored private var renderLoop: Task<Void, Never>?

  init(renderer: any MakeupRenderer, defaults: UserDefaults = .standard) {
    persistence = LookPersistence(defaults: defaults)
    // Hydrate from the saved look so the palette and the face agree from the
    // first frame; the first render makes the face match it.
    editor = MakeupLookEditor(look: persistence.load())
    self.defaults = defaults
    light = defaults.data(forKey: Self.lightKey)
      .flatMap { try? JSONDecoder().decode(StudioLight.self, from: $0) } ?? .off
    self.renderer = renderer
    attach(renderer)
  }

  var capabilities: RendererCapabilities { renderer.capabilities }
  var skinTone: MakeupColor? { renderer.skinTone }

  /// Makes `newRenderer` the one that draws the look, and draws it.
  func use(_ newRenderer: any MakeupRenderer) {
    guard newRenderer !== renderer else { return }
    renderer.setShowingOriginal(false)
    renderer.onReady = nil
    isShowingOriginal = false
    renderError = nil
    renderer = newRenderer
    attach(newRenderer)
  }

  func lookDidChange() {
    persistence.save(look)
    needsRender = true
    startRenderLoopIfNeeded()
  }

  func setLight(_ light: StudioLight) {
    guard light != self.light else { return }
    self.light = light
    if let data = try? JSONEncoder().encode(light) {
      defaults.set(data, forKey: Self.lightKey)
    }
    renderer.setLight(light)
    needsRender = true
    startRenderLoopIfNeeded()
  }

  func setShowingOriginal(_ showing: Bool) {
    isShowingOriginal = showing
    renderer.setShowingOriginal(showing)
  }

  func retryRender() {
    needsRender = true
    startRenderLoopIfNeeded()
  }

  func snapshot() async -> UIImage? {
    await renderer.snapshot()
  }

  private func attach(_ renderer: any MakeupRenderer) {
    renderer.setLight(light)
    renderer.onReady = { [weak self] in self?.startRenderLoopIfNeeded() }
    needsRender = true
    startRenderLoopIfNeeded()
  }

  private func startRenderLoopIfNeeded() {
    // Not ready yet: `onReady` starts the loop once the renderer has a face.
    guard needsRender, renderLoop == nil, renderer.isReady else { return }
    renderLoop = Task { [weak self] in await self?.runRenderLoop() }
  }

  private func runRenderLoop() async {
    defer {
      isRendering = false
      renderLoop = nil
    }
    while needsRender {
      needsRender = false
      // Read both each pass: the renderer can be swapped mid-loop.
      let target = renderer
      guard target.isReady else {
        needsRender = true
        return
      }
      isRendering = true
      do {
        try await target.render(look)
        renderError = nil
      } catch {
        // The previously rendered look stays visible; the UI offers a retry.
        renderError = error.localizedDescription
      }
    }
  }
}
