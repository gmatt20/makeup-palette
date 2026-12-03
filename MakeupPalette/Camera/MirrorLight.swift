import SwiftUI
import UIKit

/// The glowing frame around the camera, like the bulbs around a makeup
/// mirror. On a real device it lights the user's face; `ScreenBrightnessBoost`
/// turns the screen up so it actually does.
struct MirrorLightFrame: View {
  var light: StudioLight

  /// How wide the lit band is for a given light. Shared so controls can step
  /// inside it.
  static func width(for light: StudioLight) -> CGFloat {
    light.isOn ? 16 + 26 * CGFloat(min(max(light.brightness, 0), 1)) : 0
  }

  var body: some View {
    let width = Self.width(for: light)
    let color = Color(makeupColor: light.tone.color)

    ZStack {
      if light.isOn {
        // A soft bloom spilling inward, under a crisp bright band.
        Rectangle()
          .strokeBorder(color.opacity(0.55), lineWidth: width * 1.25)
          .blur(radius: width * 0.3)
        Rectangle()
          .strokeBorder(color, lineWidth: width)
        ScreenBrightnessBoost()
          .frame(width: 0, height: 0)
      }
    }
    .ignoresSafeArea()
    .allowsHitTesting(false)
    .accessibilityHidden(true)
    .animation(.smooth(duration: 0.25), value: light)
  }
}

/// The camera button that turns the mirror light on and opens its settings.
/// Tap toggles; the settings popover has tone and brightness.
struct MirrorLightButton: View {
  var light: StudioLight
  var onChange: (StudioLight) -> Void

  @State private var showsSettings = false

  var body: some View {
    Button("Mirror Light", systemImage: light.isOn ? "lightbulb.max.fill" : "lightbulb") {
      if light.isOn {
        showsSettings = true
      } else {
        var next = light
        next.isOn = true
        onChange(next)
        showsSettings = true
      }
    }
    .accessibilityValue(light.isOn ? "On, \(light.tone.title)" : "Off")
    .popover(isPresented: $showsSettings) {
      MirrorLightSettings(light: light, onChange: onChange)
        .presentationCompactAdaptation(.popover)
    }
  }
}

private struct MirrorLightSettings: View {
  var light: StudioLight
  var onChange: (StudioLight) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      Toggle("Mirror Light", isOn: Binding(
        get: { light.isOn },
        set: { isOn in update { $0.isOn = isOn } }
      ))
      .font(.headline)

      Picker("Tone", selection: Binding(
        get: { light.tone },
        set: { tone in update { $0.tone = tone } }
      )) {
        ForEach(StudioLight.Tone.allCases) { tone in
          Text(tone.title).tag(tone)
        }
      }
      .pickerStyle(.segmented)
      .disabled(!light.isOn)

      HStack(spacing: 10) {
        Image(systemName: "sun.min")
        Slider(
          value: Binding(
            get: { Double(light.brightness) },
            set: { value in update { $0.brightness = Float(value) } }
          ),
          in: 0...1
        ) {
          Text("Brightness")
        }
        Image(systemName: "sun.max.fill")
      }
      .foregroundStyle(.secondary)
      .disabled(!light.isOn)

      Text("Lights your face from the screen and shows the makeup under the same light.")
        .font(.footnote)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
    .padding(18)
    .frame(width: 300)
  }

  private func update(_ change: (inout StudioLight) -> Void) {
    var next = light
    change(&next)
    onChange(next)
  }
}

/// Turns the screen to full brightness while it is in the view tree, and puts
/// it back afterwards. This is what makes the frame a real light source.
private struct ScreenBrightnessBoost: UIViewRepresentable {
  func makeUIView(context: Context) -> BoostView { BoostView() }
  func updateUIView(_ uiView: BoostView, context: Context) {}

  static func dismantleUIView(_ uiView: BoostView, coordinator: ()) {
    uiView.restore()
  }

  final class BoostView: UIView {
    private var previous: CGFloat?
    private weak var boostedScreen: UIScreen?
    private var observers: [NSObjectProtocol] = []

    override func didMoveToWindow() {
      super.didMoveToWindow()
      if window == nil {
        restore()
      } else {
        boost()
        // Hand the user's own brightness back whenever the app isn't in front.
        let center = NotificationCenter.default
        observers = [
          center.addObserver(forName: UIApplication.willResignActiveNotification,
                             object: nil, queue: .main) { [weak self] _ in self?.restore() },
          center.addObserver(forName: UIApplication.didBecomeActiveNotification,
                             object: nil, queue: .main) { [weak self] _ in self?.boost() }
        ]
      }
    }

    private func boost() {
      // The screen this view is actually on, not a global one.
      guard previous == nil, let screen = window?.windowScene?.screen else { return }
      previous = screen.brightness
      boostedScreen = screen
      screen.brightness = 1
    }

    func restore() {
      if let previous, let boostedScreen {
        boostedScreen.brightness = previous
      }
      previous = nil
      if window == nil {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
      }
    }
  }
}
