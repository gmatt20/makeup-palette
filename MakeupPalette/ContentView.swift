import MakeupFace
import PhotosUI
import SwiftUI

/// The composition root: the one place that knows which renderers exist.
/// Everything else talks to `bridge` through `MakeupEffectBridge` and reads
/// `MakeupLook`. Adding a live camera means adding a third renderer here.
struct ContentView: View {
  /// Whose face the makeup is drawn on.
  private enum Subject: String {
    case model
    case photo
  }

  /// The 3D stand-in face. `@State` keeps one instance alive across posture changes, so the
  /// viewing angle and the loaded model survive folding and rotation.
  @State private var faceRenderer: FaceModelRenderer
  /// The user's own photo, once they pick one.
  @State private var photoRenderer = PhotoRenderer()
  @State private var bridge: StudioMakeupBridge
  // RevenueCat when the SDK + API key are configured, else the offline mock.
  @State private var premium: any PremiumStore = PremiumStoreFactory.make()
  @State private var library = LookLibrary()
  /// Non-nil while "Preview All" replaces the studio with the 2×2 camera grid.
  @State private var previewAll: PreviewAllSession?
  @State private var sharedLook: SharedLook?
  @State private var pickedPhoto: PhotosPickerItem?
  @State private var photoError: String?
  @State private var isLoadingPhoto = false
  @State private var showPaywall = false
  @State private var showOnboarding = false
  @AppStorage("onboarding.seen.v1") private var hasSeenOnboarding = false
  @AppStorage("studio.subject") private var subject = Subject.model

  init() {
    let face = FaceModelRenderer()
    _faceRenderer = State(initialValue: face)
    _bridge = State(initialValue: StudioMakeupBridge(renderer: face))
  }

  var body: some View {
    ZStack {
      if let session = previewAll {
        PreviewAllGridView(
          session: session,
          baseLook: bridge.look,
          isLocked: { $0.isPremium && !premium.isSubscribed },
          onSelect: { option in
            if option.isPremium && !premium.isSubscribed {
              showPaywall = true
            } else {
              bridge.select(option, for: session.category)
              withAnimation(.smooth) { previewAll = nil }
            }
          },
          onPrevious: { previewAll?.showPreviousPage() },
          onNext: { previewAll?.showNextPage() },
          onCancel: { withAnimation(.smooth) { previewAll = nil } }
        ) { look in
          switch subject {
          case .model: FaceLookPreview(look: look, light: bridge.light)
          case .photo: PhotoLookPreview(renderer: photoRenderer, look: look)
          }
        }
        .transition(.opacity)
      } else {
        DuoStudioLayout {
          CameraPreviewView {
            ZStack {
              // The 3D face stays mounted even while a photo covers it: its
              // RealityKit view only draws reliably if it has been on screen
              // since it loaded, and this also makes switching back instant.
              // No "Your look" label or rotation bar; drag still rotates the face.
              MakeupFacePreview(controller: faceRenderer.controller, showsChrome: false)
                .opacity(subject == .model ? 1 : 0)
                .allowsHitTesting(subject == .model)
                .accessibilityHidden(subject != .model)

              if subject == .photo {
                PhotoFaceView(renderer: photoRenderer)
              }
            }
          } effects: {
            // Both renderers draw the makeup on the face itself, so the mock effect badges
            // are not needed. To return to the mock camera, swap in MockCameraFeedView()
            // and MockCameraEffectsView(look: bridge.look).
            EmptyView()
          }
        } cameraChrome: {
          ZStack {
            MirrorLightFrame(light: bridge.light)
            StudioControls(bridge: bridge, onShare: shareLook) {
              MirrorLightButton(light: bridge.light) { bridge.setLight($0) }
              subjectButtons
            }
            // Step the controls inside the lit band.
            .padding(MirrorLightFrame.width(for: bridge.light) * 0.6)
            .animation(.smooth(duration: 0.25), value: bridge.light.isOn)
          }
        } palette: {
          MakeupPaletteView(bridge: bridge, premium: premium, library: library) { category in
            withAnimation(.smooth) { previewAll = PreviewAllSession(category: category) }
          }
        } crease: { axis in
          CreaseOpacitySlider(opacity: bridge.opacity, axis: axis) { bridge.applyOpacity($0) }
        }
        .transition(.opacity)
      }
    }
    .sheet(item: $sharedLook) { shared in
      ShareLookSheet(shared: shared)
    }
    .sheet(isPresented: $showPaywall) {
      PaywallView(store: premium)
    }
    .sheet(isPresented: $showOnboarding, onDismiss: { hasSeenOnboarding = true }) {
      OnboardingView { showOnboarding = false }
        .presentationDetents([.large])
    }
    .alert("Couldn't Use That Photo", isPresented: Binding(
      get: { photoError != nil },
      set: { if !$0 { photoError = nil } }
    )) {
      Button("OK", role: .cancel) {}
    } message: {
      Text(photoError ?? "")
    }
    .onChange(of: pickedPhoto) { _, item in
      guard let item else { return }
      pickedPhoto = nil
      Task { await usePhoto(from: item) }
    }
    #if DEBUG
    .environment(\.forcedFoldMode, DemoLaunchOptions.forcedFoldMode)
    #endif
    .task { await restoreSubject() }
    .onAppear {
      #if DEBUG
      if DemoLaunchOptions.isDemo {
        startDemo()
        return
      }
      #endif
      if !hasSeenOnboarding { showOnboarding = true }
    }
  }

  /// Camera buttons for choosing whose face to try makeup on.
  @ViewBuilder
  private var subjectButtons: some View {
    PhotosPicker(selection: $pickedPhoto, matching: .images, photoLibrary: .shared()) {
      if isLoadingPhoto {
        ProgressView()
      } else {
        Label(subject == .photo ? "Change Photo" : "Try On My Photo", systemImage: "person.crop.square")
      }
    }
    .disabled(isLoadingPhoto)

    if subject == .photo {
      Button("Use Model Face", systemImage: "cube") {
        subject = .model
        bridge.use(faceRenderer)
      }
    }
  }

  /// Loads a picked photo, finds the face, and switches the studio to it.
  /// A photo with no usable face leaves everything as it was.
  private func usePhoto(from item: PhotosPickerItem) async {
    isLoadingPhoto = true
    defer { isLoadingPhoto = false }
    do {
      guard let data = try await item.loadTransferable(type: Data.self),
            let image = UIImage(data: data)
      else { throw FaceAnalysisError.noFace }
      try await photoRenderer.load(image)
      if let photo = photoRenderer.photo { PhotoSubjectStore.save(photo) }
      subject = .photo
      bridge.use(photoRenderer)
    } catch {
      photoError = error.localizedDescription
    }
  }

  /// Brings back the photo from last launch, if the user was trying on their own face.
  private func restoreSubject() async {
    guard subject == .photo else { return }
    // Let the 3D face finish loading first. In the simulator, RealityKit draws
    // nothing for a model that loads after the photo pipeline (Vision + Core
    // Image) has already run; loading in this order avoids that, and the wait
    // is bounded so a failed model never blocks the photo.
    for _ in 0..<40 where !faceRenderer.isReady {
      try? await Task.sleep(for: .milliseconds(250))
    }
    guard let photo = PhotoSubjectStore.load(),
          (try? await photoRenderer.load(photo)) != nil
    else {
      subject = .model
      return
    }
    bridge.use(photoRenderer)
  }

  /// Captures the face as rendered and opens the share sheet.
  private func shareLook() {
    // Never share the bare "before" face by accident.
    bridge.setShowingOriginal(false)
    let look = bridge.look
    Task {
      guard let image = await bridge.snapshot() else { return }
      sharedLook = SharedLook(image: image, look: look)
    }
  }

  #if DEBUG
  /// Auto-drives the palette for the launch-video capture when the app is
  /// launched with `-BragDemo YES`. Debug builds only.
  private func startDemo() {
    Task { @MainActor in
      subject = .model
      bridge.use(faceRenderer)
      // Wait for the face to finish loading before touching anything.
      while !faceRenderer.isReady {
        try? await Task.sleep(nanoseconds: 250_000_000)
      }
      bridge.resetAll()
      bridge.applyOpacity(1)
      try? await Task.sleep(nanoseconds: 1_200_000_000)
      bridge.select(MakeupCatalog.lipOptions[0], for: .lips)     // Classic Red
      try? await Task.sleep(nanoseconds: 2_000_000_000)
      bridge.select(MakeupCatalog.blushOptions[0], for: .blush)  // Soft Pink
      try? await Task.sleep(nanoseconds: 2_000_000_000)
      bridge.select(MakeupCatalog.browOptions[2], for: .brow)    // Chestnut
      try? await Task.sleep(nanoseconds: 2_400_000_000)
      // Opacity dip + return, to show the crease slider affecting the render.
      bridge.applyOpacity(0.4)
      try? await Task.sleep(nanoseconds: 1_600_000_000)
      bridge.applyOpacity(1.0)
      try? await Task.sleep(nanoseconds: 1_600_000_000)
      // Swap shades to show live re-tint.
      bridge.select(MakeupCatalog.lipOptions[2], for: .lips)     // Rosy Pink
      try? await Task.sleep(nanoseconds: 1_800_000_000)
      // Preview-all grid takeover.
      withAnimation(.smooth) { previewAll = PreviewAllSession(category: .lips) }
    }
  }
  #endif
}

#if DEBUG
/// Launch arguments used only to record the demo video.
enum DemoLaunchOptions {
  /// `-BragDemo YES` plays the scripted demo instead of onboarding.
  static var isDemo: Bool {
    ProcessInfo.processInfo.arguments.contains("-BragDemo")
      || UserDefaults.standard.bool(forKey: "BragDemo")
  }

  /// `-BragForceMode <closed|portraitOpen|landscapeOpen|bent>` pins the fold state.
  static var forcedFoldMode: ForcedFoldMode? {
    let args = ProcessInfo.processInfo.arguments
    guard let index = args.firstIndex(of: "-BragForceMode"), index + 1 < args.count
    else { return nil }
    return ForcedFoldMode(rawValue: args[index + 1])
  }
}
#endif
