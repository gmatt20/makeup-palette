import SwiftUI

/// Horizontal master-opacity slider for the top (portrait, at the crease) and bottom
/// (fully open) placements. Writes straight through to the FC via `applyOpacity`.
struct HorizontalOpacitySlider: View {
  var opacity: Float
  var onChange: (Float) -> Void

  var body: some View {
    HStack(spacing: 12) {
      Text("Opacity")
        .font(PaletteTypography.section)

      Slider(
        value: Binding(
          get: { Double(opacity) },
          set: { onChange(Float($0)) }
        ),
        in: 0...1
      ) {
        Text("Opacity")
      }
      .labelsHidden()
      .tint(PaletteStyle.accent)

      Text("\(Int((min(max(opacity, 0), 1) * 100).rounded()))%")
        .font(PaletteTypography.label)
        .monospacedDigit()
        .frame(width: 44, alignment: .trailing)
    }
    .accessibilityElement(children: .combine)
    .accessibilityHint("Adjusts all applied makeup effects")
  }
}

/// Vertical opacity slider pinned to the palette's left edge, sitting at the
/// hinge when the device is open in landscape at ~90°. Writes straight through
/// to the FC via `applyOpacity` and applies to every active effect.
struct VerticalOpacitySlider: View {
  var opacity: Float
  var onChange: (Float) -> Void

  private let accent = PaletteStyle.accent
  private let trackWidth: CGFloat = 8
  private let thumbSize: CGFloat = 26

  private var clamped: CGFloat { CGFloat(min(max(opacity, 0), 1)) }
  private var percent: Int { Int((min(max(opacity, 0), 1) * 100).rounded()) }

  var body: some View {
    VStack(spacing: 10) {
      Text("\(percent)%")
        .font(PaletteTypography.label)
        .monospacedDigit()

      GeometryReader { geo in
        let height = geo.size.height
        let usable = max(height - thumbSize, 1)
        let thumbY = (1 - clamped) * usable + thumbSize / 2

        ZStack {
          Capsule()
            .fill(Color(white: 0.9))
            .frame(width: trackWidth)

          VStack(spacing: 0) {
            Spacer(minLength: 0)
            Capsule()
              .fill(accent)
              .frame(width: trackWidth, height: clamped * usable + thumbSize / 2)
          }

          Circle()
            .fill(.white)
            .frame(width: thumbSize, height: thumbSize)
            .overlay { Circle().strokeBorder(accent, lineWidth: 2) }
            .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
            .position(x: geo.size.width / 2, y: thumbY)
        }
        .frame(width: geo.size.width, height: height)
        .contentShape(Rectangle())
        .gesture(
          DragGesture(minimumDistance: 0)
            .onChanged { value in
              let y = min(max(value.location.y - thumbSize / 2, 0), usable)
              onChange(Float(1 - (y / usable)))
            }
        )
      }
      .frame(maxWidth: .infinity)

      Text("Opacity")
        .font(.custom("HelveticaNeue-Bold", size: 12))
        .fixedSize()
        .rotationEffect(.degrees(-90))
        .frame(height: 64)
    }
    .accessibilityElement()
    .accessibilityLabel("Opacity")
    .accessibilityValue("\(percent) percent")
    .accessibilityHint("Adjusts all applied makeup effects")
    .accessibilityAdjustableAction { direction in
      switch direction {
      case .increment: onChange(min(opacity + 0.05, 1))
      case .decrement: onChange(max(opacity - 0.05, 0))
      default: break
      }
    }
  }
}

/// A single product's strength, shown under its swatches while a shade is on.
/// The master opacity scales on top of this; see `MakeupLook.strength(for:)`.
struct IntensitySlider: View {
  /// The product name, for VoiceOver.
  var title: String
  var value: Float
  var onChange: (Float) -> Void

  private var percent: Int { Int((min(max(value, 0), 1) * 100).rounded()) }

  var body: some View {
    HStack(spacing: 12) {
      Text("Intensity")
        .font(PaletteTypography.label)
        .foregroundStyle(.secondary)

      Slider(
        value: Binding(
          get: { Double(value) },
          set: { onChange(Float($0)) }
        ),
        in: 0...1
      ) {
        Text("\(title) intensity")
      }
      .labelsHidden()
      .tint(PaletteStyle.accent)

      Text("\(percent)%")
        .font(PaletteTypography.label)
        .monospacedDigit()
        .foregroundStyle(.secondary)
        .frame(width: 44, alignment: .trailing)
    }
    .accessibilityElement(children: .combine)
    .accessibilityLabel("\(title) intensity")
    .accessibilityValue("\(percent) percent")
  }
}
