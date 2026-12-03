import SwiftUI

/// The Looks tab: curated presets, the user's saved looks, and a button to
/// save the current face. Applying anything here is one `bridge.applyLook`,
/// so it is a single undo step like any other edit.
struct LooksTabView<Bridge: MakeupEffectBridge>: View {
  var bridge: Bridge
  var library: LookLibrary
  var isSubscribed: Bool
  var onLocked: () -> Void

  @State private var isNaming = false
  @State private var newName = ""

  var body: some View {
    VStack(alignment: .leading, spacing: 26) {
      section("Presets") {
        ForEach(MakeupCatalog.presets) { preset in
          let look = preset.look(opacity: bridge.opacity)
          let isLocked = preset.isPremium && !isSubscribed
          LookCard(
            name: preset.name,
            detail: preset.tagline,
            colors: preset.options.map(\.tint),
            isSelected: look == bridge.look,
            isLocked: isLocked
          ) {
            isLocked ? onLocked() : bridge.applyLook(look)
          }
        }
      }

      VStack(alignment: .leading, spacing: 12) {
        section("My Looks") {
          SaveLookCard(isEnabled: !bridge.look.isEmpty) {
            newName = ""
            isNaming = true
          }

          ForEach(library.saved) { saved in
            // Saved looks carry their own products; the master opacity stays
            // whatever the user has it on now.
            var look = saved.look
            let _ = look.opacity = bridge.opacity
            LookCard(
              name: saved.name,
              detail: productCount(look),
              colors: look.activeOptions.map(\.tint),
              isSelected: look == bridge.look,
              isLocked: false
            ) {
              bridge.applyLook(look)
            }
            .contextMenu {
              Button("Delete Look", systemImage: "trash", role: .destructive) {
                withAnimation { library.delete(saved) }
              }
            }
            .accessibilityAction(named: "Delete look") { library.delete(saved) }
          }
        }

        if !library.saved.isEmpty {
          Text("Touch and hold a saved look to delete it.")
            .font(PaletteTypography.label)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 20)
        }
      }
    }
    .alert("Save Look", isPresented: $isNaming) {
      TextField("Name", text: $newName)
      Button("Save") {
        withAnimation { library.save(bridge.look, named: newName) }
      }
      Button("Cancel", role: .cancel) {}
    } message: {
      Text("Name this look so you can put it back on later.")
    }
  }

  private func productCount(_ look: MakeupLook) -> String {
    let count = look.activeOptions.count
    return count == 1 ? "1 product" : "\(count) products"
  }

  private func section<Content: View>(
    _ title: String,
    @ViewBuilder content: () -> Content
  ) -> some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(title)
        .font(PaletteTypography.section)
        .padding(.horizontal, 20)

      ScrollView(.horizontal) {
        HStack(alignment: .top, spacing: 12) {
          content()
        }
        .padding(.horizontal, 20)
      }
      .scrollIndicators(.hidden)
    }
  }
}

/// A full look shown as a strip of its shades, with a name and a short detail.
private struct LookCard: View {
  var name: String
  var detail: String
  var colors: [MakeupColor]
  var isSelected: Bool
  var isLocked: Bool
  var action: () -> Void

  @Environment(\.swatchReflection) private var reflection

  private var borderColor: Color {
    if isLocked { return PaletteStyle.premiumGold }
    return isSelected ? .black : Color(white: 0.8)
  }

  var body: some View {
    Button(action: action) {
      VStack(alignment: .leading, spacing: 8) {
        ZStack {
          HStack(spacing: 0) {
            ForEach(Array(colors.enumerated()), id: \.offset) { _, color in
              Color(makeupColor: color)
            }
          }
          .background(Color(white: 0.95))

          if isLocked {
            Image(systemName: "lock.fill")
              .font(.system(size: 17, weight: .bold))
              .foregroundStyle(PaletteStyle.premiumGold)
              .padding(6)
              .background(.white.opacity(0.85), in: Circle())
          }
        }
        .frame(width: 148, height: 66)
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .overlay {
          RoundedRectangle(cornerRadius: 14)
            .strokeBorder(borderColor, lineWidth: isLocked || isSelected ? 2 : 1)
        }

        VStack(alignment: .leading, spacing: 2) {
          Text(name)
            .font(.custom("HelveticaNeue-Medium", size: 15, relativeTo: .subheadline))
            .lineLimit(1)
          Text(detail)
            .font(.custom("HelveticaNeue", size: 12, relativeTo: .caption))
            .foregroundStyle(.secondary)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
        }
      }
      .frame(width: 148, alignment: .leading)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .swatchReflectionEffect(reflection)
    .accessibilityElement(children: .ignore)
    .accessibilityAddTraits(.isButton)
    .accessibilityLabel("\(name), \(detail)\(isLocked ? ", premium locked" : "")")
    .accessibilityValue(isSelected ? "Applied" : "")
  }
}

/// The first tile in My Looks: saves whatever is on the face right now.
private struct SaveLookCard: View {
  var isEnabled: Bool
  var action: () -> Void

  @Environment(\.swatchReflection) private var reflection

  var body: some View {
    Button(action: action) {
      VStack(alignment: .leading, spacing: 8) {
        Image(systemName: "plus")
          .font(.title2)
          .frame(width: 148, height: 66)
          .background(Color(white: 0.95), in: RoundedRectangle(cornerRadius: 14))
          .overlay {
            RoundedRectangle(cornerRadius: 14)
              .strokeBorder(
                Color(white: 0.8),
                style: StrokeStyle(lineWidth: 1, dash: [5, 4])
              )
          }

        VStack(alignment: .leading, spacing: 2) {
          Text("Save Current Look")
            .font(.custom("HelveticaNeue-Medium", size: 15, relativeTo: .subheadline))
            .lineLimit(1)
          Text(isEnabled ? "Keep what you have on" : "Put some makeup on first")
            .font(.custom("HelveticaNeue", size: 12, relativeTo: .caption))
            .foregroundStyle(.secondary)
            .lineLimit(2)
            .multilineTextAlignment(.leading)
        }
      }
      .frame(width: 148, alignment: .leading)
      .contentShape(Rectangle())
      .opacity(isEnabled ? 1 : 0.45)
    }
    .buttonStyle(.plain)
    .disabled(!isEnabled)
    .swatchReflectionEffect(reflection)
  }
}
