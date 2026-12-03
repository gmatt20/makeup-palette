import SwiftUI

/// The white makeup panel: a header with undo/redo/reset, a tab per face area
/// plus a Looks tab, and the master opacity control placed by the layout.
///
/// Talks to the renderer only through `Bridge` — see `MakeupEffectBridge`.
struct MakeupPaletteView<Bridge: MakeupEffectBridge>: View {
  var bridge: Bridge
  var premium: any PremiumStore
  var library: LookLibrary
  /// Asks the layout to open the 2×2 "Preview All" grid for a category.
  var onPreviewAll: (MakeupCategory) -> Void

  @State private var editingOption: MakeupOption?
  @State private var editingCategory: MakeupCategory?
  @State private var showPaywall = false
  // Scene storage, not @State: the whole studio is swapped out for the Preview
  // All grid, and the palette should come back on the tab the user left.
  @SceneStorage("palette.selectedTab") private var selectedTabID = PaletteTab.group(.lips).id

  // Chosen by the layout from fold + orientation so opacity hugs the hinge.
  @Environment(\.opacityPlacement) private var opacityPlacement

  /// Touch Up only appears when the active renderer can retouch.
  private var tabs: [PaletteTab] {
    MakeupGroup.allCases.map(PaletteTab.group)
      + (bridge.capabilities.contains(.touchUps) ? [.touchUp] : [])
      + [.looks]
  }

  private var selectedTab: PaletteTab {
    tabs.first { $0.id == selectedTabID } ?? .group(.lips)
  }

  var body: some View {
    placedContent
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(.white)
      .foregroundStyle(.black)
      .environment(\.colorScheme, .light)
      // Ids only, so streaming a recolor doesn't buzz on every drag tick.
      .sensoryFeedback(.selection, trigger: bridge.look.effects.mapValues(\.id))
      .sheet(item: $editingOption) { option in
        SwatchColorEditor(option: option) { recolored in
          if let category = editingCategory {
            bridge.select(recolored, for: category)
          }
        }
        .presentationDetents([.medium, .large])
      }
      .sheet(isPresented: $showPaywall) {
        PaywallView(store: premium)
      }
  }

  @ViewBuilder
  private var placedContent: some View {
    switch opacityPlacement {
    case .leading:
      HStack(spacing: 0) {
        verticalOpacity
        paletteBody
      }
    case .top:
      VStack(spacing: 0) {
        horizontalOpacity
          .padding(.horizontal, 20)
          .padding(.top, 14)
          .padding(.bottom, 6)
        paletteBody
      }
    case .bottom:
      VStack(spacing: 0) {
        paletteBody
        horizontalOpacity
          .padding(.horizontal, 20)
          .padding(.top, 6)
          .padding(.bottom, 16)
      }
    case .crease:
      paletteBody
    }
  }

  private var verticalOpacity: some View {
    VerticalOpacitySlider(opacity: bridge.opacity) { bridge.applyOpacity($0) }
      .frame(width: 58)
      .padding(.leading, 8)
      .padding(.vertical, 18)
  }

  private var horizontalOpacity: some View {
    HorizontalOpacitySlider(opacity: bridge.opacity) { bridge.applyOpacity($0) }
  }

  private var paletteBody: some View {
    VStack(spacing: 0) {
      header
      tabBar
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 26) {
          switch selectedTab {
          case .looks:
            LooksTabView(
              bridge: bridge,
              library: library,
              isSubscribed: premium.isSubscribed,
              onLocked: { showPaywall = true }
            )
          case .touchUp:
            TouchUpTabView(touchUps: bridge.look.touchUps) { bridge.setTouchUps($0) }
          case .group(let group):
            if group == .skin, let skinTone = bridge.skinTone {
              SkinMatchButton { matchSkin(skinTone) }
            }
            ForEach(group.categories) { category in
              categoryRow(category)
              if category == .brow {
                browShapeSection
              }
            }
          }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 18)
        .padding(.bottom, 24)
      }
      .scrollIndicators(.hidden)
    }
  }

  private var header: some View {
    HStack(spacing: 4) {
      Text("Makeup")
        .font(PaletteTypography.title)

      Spacer(minLength: 8)

      HeaderButton(title: "Undo", systemImage: "arrow.uturn.backward", isEnabled: bridge.canUndo) {
        bridge.undo()
      }
      HeaderButton(title: "Redo", systemImage: "arrow.uturn.forward", isEnabled: bridge.canRedo) {
        bridge.redo()
      }
      // No confirmation: a reset is one undo away.
      HeaderButton(title: "Remove All Makeup", systemImage: "trash", isEnabled: !bridge.look.isEmpty) {
        bridge.resetAll()
      }
    }
    .padding(.leading, 20)
    .padding(.trailing, 12)
    .padding(.top, 16)
  }

  private var tabBar: some View {
    ScrollView(.horizontal) {
      HStack(spacing: 8) {
        ForEach(tabs) { tab in
          TabChip(
            title: tab.title,
            systemImage: tab.systemImage,
            isSelected: tab == selectedTab,
            activeCount: activeCount(in: tab)
          ) {
            withAnimation(.snappy(duration: 0.2)) { selectedTabID = tab.id }
          }
        }
      }
      .padding(.leading, 20)
      // Extra room so the last tab can scroll clear of the status-bar items
      // that overlap the palette's top corner in landscape.
      .padding(.trailing, 64)
      .padding(.vertical, 10)
    }
    .scrollIndicators(.hidden)
  }

  /// How many things in the tab are currently applied.
  private func activeCount(in tab: PaletteTab) -> Int {
    switch tab {
    case .looks:
      0
    case .touchUp:
      (bridge.look.touchUps.skinSmoothing > 0 ? 1 : 0) + (bridge.look.touchUps.teethWhitening > 0 ? 1 : 0)
    case .group(let group):
      group.categories.count { bridge.selectedOption(for: $0) != nil }
    }
  }

  @ViewBuilder
  private var browShapeSection: some View {
    if bridge.capabilities.contains(.browShapes) {
      BrowShapeRow(selected: bridge.look.browShape) { shape in
        // A shape is only the outline; give it a color to fill if none is on.
        if shape != nil, bridge.selectedOption(for: .brow) == nil {
          bridge.select(MakeupCatalog.browOptions[1], for: .brow)
        }
        bridge.setBrowShape(shape)
      }
    } else {
      Text("Brow shapes work on your own photo. Tap the photo button on the camera to add one.")
        .font(PaletteTypography.label)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 20)
    }
  }

  /// Picks the foundation closest to the measured skin tone, and a concealer
  /// a touch lighter, the way concealer is usually chosen.
  private func matchSkin(_ tone: MakeupColor) {
    if let foundation = MakeupCatalog.closestOption(to: tone, in: .foundation) {
      bridge.select(foundation, for: .foundation)
    }
    let lighter = MakeupColor(
      red: min(tone.red * 1.06, 1),
      green: min(tone.green * 1.06, 1),
      blue: min(tone.blue * 1.06, 1)
    )
    if let concealer = MakeupCatalog.closestOption(to: lighter, in: .concealer) {
      bridge.select(concealer, for: .concealer)
    }
  }

  private func categoryRow(_ category: MakeupCategory) -> some View {
    PaletteCategoryRow(
      category: category,
      options: MakeupCatalog.options(for: category),
      appliedOption: bridge.selectedOption(for: category),
      intensity: bridge.look.intensity(for: category),
      finish: bridge.look.finish(for: category),
      showsFinishes: bridge.capabilities.contains(.finishes),
      isSubscribed: premium.isSubscribed,
      onSelect: { option in
        bridge.select(option, for: category)
      },
      onEdit: { option in
        // Make the swatch active so color tweaks preview live on the FC.
        bridge.select(option, for: category)
        editingCategory = category
        editingOption = option
      },
      onIntensity: { bridge.setIntensity($0, for: category) },
      onFinish: { bridge.setFinish($0, for: category) },
      onLocked: { showPaywall = true },
      onPreviewAll: { onPreviewAll(category) }
    )
  }
}

/// A palette tab: one face area's products, retouching, or the Looks library.
private enum PaletteTab: Hashable, Identifiable {
  case looks
  case touchUp
  case group(MakeupGroup)

  var id: String {
    switch self {
    case .looks: "looks"
    case .touchUp: "touchUp"
    case .group(let group): "group.\(group.rawValue)"
    }
  }

  var title: String {
    switch self {
    case .looks: "Looks"
    case .touchUp: "Touch Up"
    case .group(let group): group.title
    }
  }

  var systemImage: String? {
    switch self {
    case .looks: "sparkles"
    case .touchUp: "wand.and.stars"
    case .group: nil
    }
  }
}

/// Skin tab shortcut: picks the foundation and concealer nearest the skin
/// tone measured from the user's photo.
private struct SkinMatchButton: View {
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 10) {
        Image(systemName: "eyedropper.halffull")
          .font(.system(size: 17, weight: .medium))
        VStack(alignment: .leading, spacing: 2) {
          Text("Match My Skin")
            .font(.custom("HelveticaNeue-Medium", size: 15, relativeTo: .subheadline))
          Text("Picks the closest foundation and concealer from your photo. A starting point, not a guarantee.")
            .font(.custom("HelveticaNeue", size: 12, relativeTo: .caption))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
        }
        Spacer(minLength: 0)
      }
      .padding(14)
      .background(Color(white: 0.95), in: RoundedRectangle(cornerRadius: 14))
      .contentShape(RoundedRectangle(cornerRadius: 14))
    }
    .buttonStyle(.plain)
    .padding(.horizontal, 20)
  }
}

private struct TabChip: View {
  var title: String
  var systemImage: String?
  var isSelected: Bool
  var activeCount: Int
  var action: () -> Void

  var body: some View {
    Button(action: action) {
      HStack(spacing: 6) {
        if let systemImage {
          Image(systemName: systemImage)
            .font(.system(size: 13, weight: .semibold))
        }
        Text(title)
          .font(.custom("HelveticaNeue-Medium", size: 15, relativeTo: .subheadline))
        if activeCount > 0 {
          Text("\(activeCount)")
            .font(.custom("HelveticaNeue-Bold", size: 11, relativeTo: .caption2))
            .monospacedDigit()
            .foregroundStyle(isSelected ? .black : .white)
            .frame(minWidth: 18, minHeight: 18)
            .background(isSelected ? .white : PaletteStyle.accent, in: Capsule())
        }
      }
      .foregroundStyle(isSelected ? .white : .black)
      .padding(.horizontal, 14)
      .frame(minHeight: 36)
      .background(isSelected ? Color.black : Color(white: 0.94), in: Capsule())
      .contentShape(Capsule())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
    .accessibilityValue(activeCount > 0 ? "\(activeCount) applied" : "")
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}

private struct HeaderButton: View {
  var title: String
  var systemImage: String
  var isEnabled: Bool
  var action: () -> Void

  var body: some View {
    Button(title, systemImage: systemImage, action: action)
      .labelStyle(.iconOnly)
      .font(.system(size: 17, weight: .medium))
      .frame(width: 40, height: 40)
      .contentShape(Rectangle())
      .buttonStyle(.plain)
      .foregroundStyle(isEnabled ? .black : Color(white: 0.78))
      .disabled(!isEnabled)
  }
}

/// Colors shared by palette components.
enum PaletteStyle {
  static let accent = Color(red: 0.71, green: 0.32, blue: 0.43)
  static let premiumGold = Color(red: 0.83, green: 0.62, blue: 0.16)
}
