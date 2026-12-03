import SwiftUI

/// The Touch Up tab: retouching that isn't makeup. Shown only when the active
/// renderer can do it (the user's photo, not the 3D face). Everything starts
/// at zero so the try-on shows what makeup alone does.
struct TouchUpTabView: View {
  var touchUps: TouchUps
  var onChange: (TouchUps) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 22) {
      Text("These change the photo itself, not your makeup. Leave them off to see what the makeup alone does.")
        .font(PaletteTypography.label)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)

      TouchUpSlider(title: "Smooth Skin", value: touchUps.skinSmoothing) { value in
        var next = touchUps
        next.skinSmoothing = value
        onChange(next)
      }

      VStack(alignment: .leading, spacing: 6) {
        TouchUpSlider(title: "Whiten Teeth", value: touchUps.teethWhitening) { value in
          var next = touchUps
          next.teethWhitening = value
          onChange(next)
        }
        Text("Works when your teeth are showing in the photo.")
          .font(.custom("HelveticaNeue", size: 12, relativeTo: .caption))
          .foregroundStyle(.secondary)
      }
    }
    .padding(.horizontal, 20)
  }
}

private struct TouchUpSlider: View {
  var title: String
  var value: Float
  var onChange: (Float) -> Void

  private var percent: Int { Int((min(max(value, 0), 1) * 100).rounded()) }

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack {
        Text(title)
          .font(PaletteTypography.section)
        Spacer()
        Text(percent == 0 ? "Off" : "\(percent)%")
          .font(PaletteTypography.label)
          .monospacedDigit()
          .foregroundStyle(.secondary)
      }

      Slider(
        value: Binding(get: { Double(value) }, set: { onChange(Float($0)) }),
        in: 0...1
      ) {
        Text(title)
      }
      .labelsHidden()
      .tint(PaletteStyle.accent)
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel(title)
    .accessibilityValue(percent == 0 ? "Off" : "\(percent) percent")
  }
}
