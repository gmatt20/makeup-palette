import Combine
import MakeupCore
import MakeupFace
import UIKit

/// Draws a `MakeupLook` on the 3D stand-in face.
///
/// The adapter between the app's renderer-agnostic look and
/// `MakeupFaceController`. It can draw tinted products and finishes; brow
/// shapes and touch-ups need a real photo, so it doesn't claim them.
@MainActor
final class FaceModelRenderer: MakeupRenderer {
  /// The single face session for the whole app. Never recreate this on fold or rotation.
  let controller = MakeupFaceController()

  let capabilities: RendererCapabilities = [.finishes]
  let skinTone: MakeupColor? = nil
  var onReady: (() -> Void)?

  private var statusObserver: AnyCancellable?
  private var gain = LightGain.neutral

  init() {
    // `@Published` fires in willSet, so hop a turn before anyone reads `status`.
    statusObserver = controller.$status.sink { [weak self] status in
      guard status == .ready else { return }
      Task { @MainActor in self?.onReady?() }
    }
  }

  var isReady: Bool { controller.status == .ready }

  func render(_ look: MakeupLook) async throws {
    let target = try look.coreLook()
    if gain != controller.light {
      try await controller.setLight(gain)
    }
    // The controller restores its own last look at launch; skip the composite
    // when it already matches.
    guard target != controller.look else { return }
    try await controller.setLook(target)
  }

  func setLight(_ light: StudioLight) {
    gain = light.coreGain
  }

  func setShowingOriginal(_ showing: Bool) {
    controller.setComparison(showing)
  }

  func snapshot() async -> UIImage? {
    await controller.snapshot()
  }
}

extension MakeupLook {
  /// Translates the app's look into the 3D face's treatments: each product
  /// paints one or more of the model's UV regions at `strength(for:)`.
  func coreLook() throws -> MakeupCore.MakeupLook {
    var core = MakeupCore.MakeupLook()
    for (category, option) in effects {
      let style = try MakeupStyle(
        color: try option.tint.coreColor(),
        intensity: Double(strength(for: category)),
        finish: finish(for: category).coreFinish
      )
      for treatment in category.coreTreatments {
        core.set(treatment, style: style)
      }
    }
    return core
  }
}

extension StudioLight {
  /// The light as the 3D face's per-channel texture multiplier.
  var coreGain: LightGain {
    LightGain(red: Double(gain.red), green: Double(gain.green), blue: Double(gain.blue))
  }
}

private extension MakeupFinish {
  var coreFinish: Finish {
    switch self {
    case .matte: .matte
    case .satin: .satin
    case .gloss: .gloss
    case .shimmer: .shimmer
    }
  }
}

private extension MakeupColor {
  /// The app models color as `Float` and does not validate it; `MakeupCore` validates and
  /// stores `Double`, throwing on non-finite or out-of-range components.
  func coreColor() throws -> MakeupCore.MakeupColor {
    try MakeupCore.MakeupColor(red: Double(red), green: Double(green), blue: Double(blue))
  }
}

extension MakeupCategory {
  /// The regions of the 3D face model this product paints.
  var coreTreatments: [Treatment] {
    switch self {
    case .lips: [.lipstick]
    case .lipLiner: [.lipLiner]
    case .blush: [.blush]
    case .bronzer: [.bronzer]
    case .contour: [.cheekContour, .noseContour, .jawContour, .templeContour]
    case .highlight: [.cheekHighlight, .noseHighlight, .cupidBowHighlight]
    case .eyeshadow: [.eyeshadow]
    case .eyeliner: [.eyeliner]
    case .mascara: [.mascara]
    case .brow: [.browFill]
    case .foundation: [.foundation]
    case .concealer: [.concealer]
    }
  }
}
