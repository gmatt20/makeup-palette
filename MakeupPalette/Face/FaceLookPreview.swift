import MakeupFace
import SwiftUI

/// A self-contained 3D face wearing one `MakeupLook`, for side-by-side
/// previews such as the Preview All grid.
///
/// This is the 3D-face renderer's implementation of "draw this look in a
/// cell". It lives in `Face/` with the rest of the adapter so camera-side
/// views like `PreviewAllGridView` stay renderer-agnostic and only pass a
/// `MakeupLook` in. The controller is ephemeral (nothing is saved) and shares
/// the model and textures with the main face through the package's cache.
struct FaceLookPreview: View {
  var look: MakeupLook
  /// The mirror light, so previews match the main face.
  var light = StudioLight.off

  /// One value to restart the work when either input changes.
  private struct Input: Equatable {
    var look: MakeupLook
    var light: StudioLight
  }

  @State private var controller = MakeupFaceController(persistsLook: false)

  var body: some View {
    MakeupFacePreview(controller: controller, showsChrome: false)
      .task(id: Input(look: look, light: light)) {
        await controller.load()
        // load() returns early if a load was already in flight; wait for
        // readiness before applying so the look isn't dropped.
        while controller.status != .ready {
          if case .failed = controller.status { return }
          try? await Task.sleep(for: .milliseconds(60))
          if Task.isCancelled { return }
        }
        guard let target = try? look.coreLook() else { return }
        // A previous look may still be compositing; wait it out rather than
        // dropping this one.
        while !Task.isCancelled {
          do {
            try await controller.setLight(light.coreGain)
            try await controller.setLook(target)
            return
          } catch FacePreviewError.busy {
            try? await Task.sleep(for: .milliseconds(50))
          } catch {
            return
          }
        }
      }
  }
}
