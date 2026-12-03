import SwiftUI

/// Controls and status drawn over the camera: hold-to-compare, share, a
/// "still drawing" indicator, and a retry banner when a render fails.
///
/// Reads and writes only through the bridge, so it works over any renderer.
struct StudioControls<Bridge: MakeupEffectBridge, Accessory: View>: View {
  var bridge: Bridge
  var onShare: () -> Void
  /// Extra buttons stacked under Share, e.g. choosing whose face to try on.
  /// Styled to match by this view.
  @ViewBuilder var accessory: Accessory

  private var hasMakeup: Bool { !bridge.look.isEmpty }

  var body: some View {
    ZStack {
      VStack(spacing: 10) {
        CompareButton(
          isShowingOriginal: bridge.isShowingOriginal,
          isEnabled: hasMakeup
        ) { bridge.setShowingOriginal($0) }

        Button("Share Look", systemImage: "square.and.arrow.up", action: onShare)
          .disabled(!hasMakeup)

        accessory
      }
      .labelStyle(.iconOnly)
      .font(.title3.weight(.semibold))
      .buttonStyle(.glass)
      .buttonBorderShape(.circle)
      .controlSize(.large)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)

      statusChip
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

      if let error = bridge.renderError {
        RenderErrorBanner(message: error) { bridge.retryRender() }
          .frame(maxHeight: .infinity, alignment: .bottom)
          .transition(.move(edge: .bottom).combined(with: .opacity))
      }
    }
    .padding(12)
    .environment(\.colorScheme, .dark)
    .animation(.smooth(duration: 0.2), value: bridge.isShowingOriginal)
    .animation(.smooth(duration: 0.2), value: bridge.renderError)
    // Releasing the hold can be missed if the look is cleared mid-press.
    .onChange(of: hasMakeup) { _, hasMakeup in
      if !hasMakeup, bridge.isShowingOriginal { bridge.setShowingOriginal(false) }
    }
  }

  @ViewBuilder
  private var statusChip: some View {
    if bridge.isShowingOriginal {
      Text("Original")
        .font(.caption.weight(.semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.black.opacity(0.55), in: Capsule())
        .transition(.opacity)
    } else if bridge.isRendering {
      // Renders are usually quicker than this delay; the spinner only shows
      // when one is genuinely slow.
      ProgressView()
        .tint(.white)
        .padding(8)
        .background(.black.opacity(0.55), in: Circle())
        .accessibilityLabel("Applying makeup")
        .transition(.opacity.animation(.default.delay(0.4)))
    }
  }
}

/// Press and hold to see the bare face; release to bring the makeup back.
private struct CompareButton: View {
  var isShowingOriginal: Bool
  var isEnabled: Bool
  var onChange: (Bool) -> Void

  var body: some View {
    Image(systemName: isShowingOriginal ? "circle.righthalf.filled" : "circle.lefthalf.filled")
      .font(.title3.weight(.semibold))
      .foregroundStyle(.white)
      .frame(width: 52, height: 52)
      .glassEffect(.regular.interactive(), in: Circle())
      .opacity(isEnabled ? 1 : 0.45)
      .contentShape(Circle())
      // A zero-distance drag is the dependable "finger is down" signal:
      // it starts on touch-down and always ends on lift or cancel.
      .gesture(
        DragGesture(minimumDistance: 0)
          .onChanged { _ in
            if isEnabled, !isShowingOriginal { onChange(true) }
          }
          .onEnded { _ in onChange(false) }
      )
      .sensoryFeedback(.impact(weight: .light), trigger: isShowingOriginal)
      .accessibilityElement()
      .accessibilityAddTraits(.isButton)
      .accessibilityLabel("Compare with original")
      .accessibilityValue(isShowingOriginal ? "Showing original" : "Showing makeup")
      .accessibilityHint("Touch and hold to see your face without makeup")
      // VoiceOver can't hold, so the action toggles instead.
      .accessibilityAction {
        if isEnabled { onChange(!isShowingOriginal) }
      }
  }
}

private struct RenderErrorBanner: View {
  var message: String
  var onRetry: () -> Void

  var body: some View {
    HStack(spacing: 12) {
      Image(systemName: "exclamationmark.triangle.fill")
        .foregroundStyle(.yellow)

      VStack(alignment: .leading, spacing: 2) {
        Text("Couldn't apply that makeup")
          .font(.subheadline.weight(.semibold))
        Text(message)
          .font(.caption)
          .foregroundStyle(.white.opacity(0.8))
          .lineLimit(3)
      }
      .foregroundStyle(.white)

      Spacer(minLength: 0)

      Button("Retry", action: onRetry)
        .buttonStyle(.borderedProminent)
        .tint(.white)
        .foregroundStyle(.black)
    }
    .padding(14)
    .background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 16))
  }
}
