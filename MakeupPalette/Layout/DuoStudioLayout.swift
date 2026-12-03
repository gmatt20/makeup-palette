import SwiftUI

/// A fold state the layout can be pinned to, overriding the real hinge.
///
/// Only the demo-video recording sets this (debug builds, via a launch
/// argument). It is an optional environment value defaulting to nil, so the
/// layout needs nothing injected to work normally.
enum ForcedFoldMode: String {
  case closed
  case portraitOpen
  case landscapeOpen
  case bent
}

private struct ForcedFoldModeKey: EnvironmentKey {
  static let defaultValue: ForcedFoldMode? = nil
}

extension EnvironmentValues {
  var forcedFoldMode: ForcedFoldMode? {
    get { self[ForcedFoldModeKey.self] }
    set { self[ForcedFoldModeKey.self] = newValue }
  }
}

struct DuoStudioLayout<Camera: View, Chrome: View, Palette: View, Crease: View>: View {
  @Environment(\.horizontalSizeClass) private var horizontalSizeClass
  @Environment(\.forcedFoldMode) private var forcedFoldMode
  @State private var hingeIsOpen: Bool?
  @State private var hingeAngleDegrees: Double?
  @State private var hingeFullyOpen: Bool?

  private var camera: Camera
  /// Controls drawn over the camera. Unlike the camera itself, they stay
  /// inside the safe area, clear of the status bar and sensor housing.
  private var cameraChrome: Chrome
  private var palette: Palette
  /// Control placed inside the fold while partially folded, laid out along
  /// the crease's long axis.
  private var crease: (Axis) -> Crease

  init(
    @ViewBuilder camera: () -> Camera,
    @ViewBuilder cameraChrome: () -> Chrome,
    @ViewBuilder palette: () -> Palette,
    @ViewBuilder crease: @escaping (Axis) -> Crease
  ) {
    self.camera = camera()
    self.cameraChrome = cameraChrome()
    self.palette = palette()
    self.crease = crease
  }

  var body: some View {
    if #available(iOS 27.1, *) {
      GeometryReader { geometry in
        let isInnerDisplay = !geometry.reservedRegions(
          kind: .division,
          options: .includeInactive
        ).isEmpty

        // Only active regions come back by default: the division is active
        // while partially folded and drops out once the device lies flat.
        let realCrease = geometry.reservedRegions(kind: .division).first

        // Demo override: mode dictates layout state, taking precedence over hinge.
        let fake = forcedFoldMode
        let realIsPortrait = geometry.size.height >= geometry.size.width
        let isPortrait: Bool = {
          switch fake {
          case .portraitOpen, .bent, .closed: return true
          case .landscapeOpen: return false
          case .none: return realIsPortrait
          }
        }()
        let longAxis: Axis = isPortrait ? .vertical : .horizontal
        let isReflecting = fake == .bent
          || (fake == nil && (hingeAngleDegrees.map { $0 > 3 && $0 < 87 } ?? false))
        let showsCrease = fake == .bent || (fake == nil && realCrease != nil)
        let effectiveOpen: Bool = {
          switch fake {
          case .closed: return false
          case .portraitOpen, .landscapeOpen, .bent: return true
          case .none: return hingeIsOpen ?? isInnerDisplay
          }
        }()
        let effectiveFullyOpen: Bool = {
          switch fake {
          case .landscapeOpen: return true
          case .portraitOpen: return true
          case .bent, .closed: return false
          case .none: return hingeFullyOpen ?? false
          }
        }()
        let opacityPlacement: OpacityPlacement = showsCrease
          ? .crease
          : isPortrait
            ? .top
            : (effectiveFullyOpen ? .bottom : .leading)

        if effectiveOpen {
          ArrangementView {
            // Fill to the physical top edge (under the status bar) instead of
            // leaving a safe-area gap above the face.
            camera
              .ignoresSafeArea(.container, edges: .top)
              .overlay { cameraChrome }
          } secondary: {
            palette
              .environment(
                \.swatchReflection,
                SwatchReflection(isActive: isReflecting, longAxis: longAxis)
              )
              .environment(\.opacityPlacement, opacityPlacement)
          }
          // Give the camera the larger share of the split (≈64%) so the
          // makeup panel is the smaller region.
          .splitArrangementLayoutRatio(0.64)
          .arrangementViewStyle(.split)
          .overlay {
            if let activeCrease = realCrease {
              creaseControl(in: activeCrease)
                .transition(.opacity)
            } else if showsCrease {
              // Forced .bent mode: overlay the crease control across the middle
              // of the palette region (which sits on the trailing/bottom side
              // depending on orientation).
              fakeCreaseOverlay(portrait: isPortrait, size: geometry.size)
                .transition(.opacity)
            }
          }
          .animation(.smooth, value: showsCrease)
        } else {
          camera.ignoresSafeArea()
            .overlay { cameraChrome }
        }
      }
      .background(Color(white: 0.22).ignoresSafeArea())
      .onHingeChange { _, context in
        hingeIsOpen = context.hinge.map { $0.status != .closed }
        hingeAngleDegrees = context.hinge.map { $0.angle.degrees }
        hingeFullyOpen = context.hinge.map { $0.status == .fullyOpen }
      }
    } else {
      GeometryReader { geometry in
        if horizontalSizeClass == .regular {
          if geometry.size.width > geometry.size.height {
            HStack(spacing: 0) {
              camera.overlay { cameraChrome }
              palette
            }
          } else {
            VStack(spacing: 0) {
              camera.overlay { cameraChrome }
              palette
            }
          }
        } else {
          camera.ignoresSafeArea()
            .overlay { cameraChrome }
        }
      }
      .background(Color(white: 0.22).ignoresSafeArea())
    }
  }

  /// Fallback crease overlay used when a `.bent` state is forced through
  /// `forcedFoldMode`. Places the crease control across the split boundary
  /// derived from the layout ratio.
  @available(iOS 27.1, *)
  @ViewBuilder
  private func fakeCreaseOverlay(portrait: Bool, size: CGSize) -> some View {
    let ratio: CGFloat = 0.64
    let axis: Axis = portrait ? .horizontal : .vertical
    let length: CGFloat = portrait ? min(size.width - 48, 460)
                                   : min(size.height - 48, 460)
    let x = portrait ? size.width / 2 : size.width * ratio
    let y = portrait ? size.height * ratio : size.height / 2
    crease(axis)
      .frame(
        width: axis == .horizontal ? length : nil,
        height: axis == .vertical ? length : nil
      )
      .position(x: x, y: y)
  }

  /// Centers the crease control on the division region, running along its
  /// long side with a little breathing room at each end.
  @available(iOS 27.1, *)
  private func creaseControl(in region: ReservedRegion) -> some View {
    let band = region.frame
    let axis: Axis = band.width >= band.height ? .horizontal : .vertical
    let length = min((axis == .horizontal ? band.width : band.height) - 48, 460)

    return crease(axis)
      .frame(
        width: axis == .horizontal ? max(length, 0) : nil,
        height: axis == .vertical ? max(length, 0) : nil
      )
      .position(x: band.midX, y: band.midY)
  }
}
