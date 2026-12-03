import SwiftUI

/// First-launch tips. Several of the app's best gestures are invisible
/// (hold to recolor, hold to compare, the opacity slider moving into the
/// fold), so they are spelled out once.
struct OnboardingView: View {
  var onDone: () -> Void

  private struct Tip: Identifiable {
    let id: String
    let systemImage: String
    let title: String
    let detail: String
  }

  private let tips = [
    Tip(
      id: "tap",
      systemImage: "hand.tap",
      title: "Tap a shade to try it on",
      detail: "Pick a face area, then a shade. Each product gets its own intensity slider."
    ),
    Tip(
      id: "photo",
      systemImage: "person.crop.square",
      title: "Try it on your own face",
      detail: "Tap the photo button on the camera and pick a selfie. It stays on your phone."
    ),
    Tip(
      id: "hold",
      systemImage: "paintpalette",
      title: "Touch and hold to mix your own",
      detail: "Hold any shade to open the color wheel and recolor it live."
    ),
    Tip(
      id: "compare",
      systemImage: "circle.lefthalf.filled",
      title: "Hold Compare for before and after",
      detail: "Drag the face to turn it. Undo is always one tap away."
    ),
    Tip(
      id: "looks",
      systemImage: "sparkles",
      title: "Start from a look",
      detail: "The Looks tab has one-tap full faces, and keeps the ones you save."
    ),
    Tip(
      id: "fold",
      systemImage: "rectangle.portrait.split.2x1",
      title: "Fold for the opacity slider",
      detail: "Bend the phone and the overall opacity control moves into the crease."
    )
  ]

  var body: some View {
    VStack(spacing: 0) {
      ScrollView {
        VStack(alignment: .leading, spacing: 24) {
          VStack(alignment: .leading, spacing: 6) {
            Text("Welcome to Glammie")
              .font(.custom("HelveticaNeue-Bold", size: 26, relativeTo: .title))
            Text("Try on a full face of makeup before you buy it.")
              .font(.custom("HelveticaNeue", size: 16, relativeTo: .body))
              .foregroundStyle(.secondary)
          }

          VStack(alignment: .leading, spacing: 20) {
            ForEach(tips) { tip in
              HStack(alignment: .top, spacing: 14) {
                Image(systemName: tip.systemImage)
                  .font(.system(size: 20, weight: .medium))
                  .foregroundStyle(PaletteStyle.accent)
                  .frame(width: 32)

                VStack(alignment: .leading, spacing: 3) {
                  Text(tip.title)
                    .font(.custom("HelveticaNeue-Medium", size: 16, relativeTo: .body))
                  Text(tip.detail)
                    .font(.custom("HelveticaNeue", size: 14, relativeTo: .subheadline))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                }
              }
              .accessibilityElement(children: .combine)
            }
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
        .padding(.top, 32)
        .padding(.bottom, 16)
      }

      Button(action: onDone) {
        Text("Start")
          .font(.custom("HelveticaNeue-Bold", size: 18, relativeTo: .headline))
          .frame(maxWidth: .infinity)
          .padding(.vertical, 14)
          .background(PaletteStyle.accent, in: RoundedRectangle(cornerRadius: 16))
          .foregroundStyle(.white)
      }
      .buttonStyle(.plain)
      .padding(.horizontal, 24)
      .padding(.bottom, 20)
    }
    .background(.white)
    .foregroundStyle(.black)
    .environment(\.colorScheme, .light)
  }
}
