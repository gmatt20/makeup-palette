import SwiftUI

/// One product's row: its name and applied shade, a horizontal run of
/// swatches (None, Preview All, then the shades), and — once a shade is on —
/// that product's own intensity slider.
struct PaletteCategoryRow: View {
  var category: MakeupCategory
  var options: [MakeupOption]
  var appliedOption: MakeupOption?
  var intensity: Float
  /// The applied finish, shown only when `showsFinishes` and the product has finishes.
  var finish: MakeupFinish
  var showsFinishes: Bool
  var isSubscribed: Bool
  var onSelect: (MakeupOption?) -> Void
  var onEdit: (MakeupOption) -> Void
  var onIntensity: (Float) -> Void
  var onFinish: (MakeupFinish) -> Void
  var onLocked: () -> Void
  var onPreviewAll: () -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text(category.title)
          .font(PaletteTypography.section)

        if let appliedOption {
          Text(appliedOption.name)
            .font(PaletteTypography.label)
            .foregroundStyle(.secondary)
            .lineLimit(1)
        }
      }
      .padding(.horizontal, 20)

      ScrollView(.horizontal) {
        HStack(spacing: 10) {
          PaletteSwatchButton(
            category: category,
            option: nil,
            isSelected: appliedOption == nil,
            isLocked: false,
            onSelect: { onSelect(nil) },
            onEdit: {},
            onLocked: onLocked
          )

          PreviewAllButton(category: category, action: onPreviewAll)

          ForEach(options) { option in
            let isSelected = appliedOption?.id == option.id
            // When selected, show the live (possibly recolored) applied color.
            let display = isSelected ? (appliedOption ?? option) : option
            PaletteSwatchButton(
              category: category,
              option: display,
              isSelected: isSelected,
              isLocked: option.isPremium && !isSubscribed,
              onSelect: { onSelect(option) },
              onEdit: { onEdit(display) },
              onLocked: onLocked
            )
          }
        }
        .padding(.horizontal, 20)
      }
      .scrollIndicators(.hidden)

      if let appliedOption {
        VStack(alignment: .leading, spacing: 10) {
          IntensitySlider(title: category.title, value: intensity, onChange: onIntensity)

          if showsFinishes, !category.finishes.isEmpty {
            FinishPicker(
              title: category.title,
              finishes: category.finishes,
              selected: finish,
              onSelect: onFinish
            )
          }

          if let product = MakeupCatalog.similarProduct(to: appliedOption),
             let url = product.searchURL {
            Link(destination: url) {
              HStack(spacing: 4) {
                Text("Similar to \(product.displayName)")
                  .lineLimit(1)
                Image(systemName: "arrow.up.right")
                  .font(.system(size: 10, weight: .semibold))
              }
              .font(PaletteTypography.label)
              .foregroundStyle(PaletteStyle.accent)
            }
            .accessibilityHint("Searches the web for this product")
          }
        }
        .padding(.horizontal, 20)
        .transition(.opacity)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .animation(.snappy(duration: 0.2), value: appliedOption != nil)
  }
}

/// Matte / Satin / Gloss / Shimmer chips for a product that has finishes.
private struct FinishPicker: View {
  var title: String
  var finishes: [MakeupFinish]
  var selected: MakeupFinish
  var onSelect: (MakeupFinish) -> Void

  var body: some View {
    HStack(spacing: 6) {
      Text("Finish")
        .font(PaletteTypography.label)
        .foregroundStyle(.secondary)
        .padding(.trailing, 6)

      ForEach(finishes) { finish in
        let isSelected = finish == selected
        Button {
          onSelect(finish)
        } label: {
          Text(finish.title)
            .font(.custom("HelveticaNeue-Medium", size: 13, relativeTo: .footnote))
            .foregroundStyle(isSelected ? .white : .black)
            .padding(.horizontal, 11)
            .frame(minHeight: 30)
            .background(isSelected ? Color.black : Color(white: 0.94), in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) finish, \(finish.title)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
      }
    }
  }
}

private struct PaletteSwatchButton: View {
  var category: MakeupCategory
  var option: MakeupOption?
  var isSelected: Bool
  var isLocked: Bool
  var onSelect: () -> Void
  var onEdit: () -> Void
  var onLocked: () -> Void

  @Environment(\.swatchReflection) private var reflection

  private var isEditable: Bool { option?.editableColor != nil }

  private var borderColor: Color {
    if isLocked { return PaletteStyle.premiumGold }
    return isSelected ? .black : Color(white: 0.8)
  }

  private var borderWidth: CGFloat {
    isLocked ? 2 : (isSelected ? 2 : 1)
  }

  var body: some View {
    VStack(spacing: 8) {
      ZStack {
        RoundedRectangle(cornerRadius: 14)
          .fill(Color(white: 0.95))

        swatchContent

        if isLocked {
          Image(systemName: "lock.fill")
            .font(.system(size: 17, weight: .bold))
            .foregroundStyle(PaletteStyle.premiumGold)
            .padding(6)
            .background(.white.opacity(0.85), in: Circle())
        }
      }
      .frame(width: 66, height: 66)
      .clipShape(RoundedRectangle(cornerRadius: 14))
      .overlay {
        RoundedRectangle(cornerRadius: 14)
          .strokeBorder(borderColor, lineWidth: borderWidth)
      }

      Text(option?.name ?? "None")
        .font(PaletteTypography.label)
        .lineLimit(1)
    }
    .frame(width: 90, height: 104)
    .swatchReflectionEffect(reflection)
    .contentShape(Rectangle())
    // Locked premium -> paywall; otherwise press applies, hold edits color.
    .onTapGesture { isLocked ? onLocked() : onSelect() }
    .onLongPressGesture(minimumDuration: 0.35) {
      if isLocked {
        onLocked()
      } else if isEditable {
        onEdit()
      }
    }
    .accessibilityElement(children: .combine)
    .accessibilityAddTraits(.isButton)
    .accessibilityLabel("\(category.title), \(option?.name ?? "None")\(isLocked ? ", premium locked" : "")")
    .accessibilityValue(isSelected ? "Selected" : "Not selected")
    .accessibilityAction(named: isLocked ? "Unlock premium" : "Edit color") {
      if isLocked {
        onLocked()
      } else if isEditable {
        onEdit()
      }
    }
  }

  @ViewBuilder
  private var swatchContent: some View {
    if let option {
      switch option.swatch {
      case .color(let color):
        Color(makeupColor: color)
      case .png(let assetName):
        Image(assetName)
          .resizable()
          .scaledToFill()
      }
    } else {
      Text("—")
        .font(.title2)
        .foregroundStyle(.secondary)
    }
  }
}

/// Tile between "None" and the swatches that opens the 2×2 Preview All grid,
/// trying four of the row's options on at once.
private struct PreviewAllButton: View {
  var category: MakeupCategory
  var action: () -> Void

  @Environment(\.swatchReflection) private var reflection

  var body: some View {
    Button(action: action) {
      VStack(spacing: 8) {
        Image(systemName: "square.grid.2x2")
          .font(.title2)
          .frame(width: 66, height: 66)
          .background(Color(white: 0.95), in: RoundedRectangle(cornerRadius: 14))
          .overlay {
            RoundedRectangle(cornerRadius: 14)
              .strokeBorder(Color(white: 0.8), lineWidth: 1)
          }

        Text("Preview All")
          .font(PaletteTypography.label)
          .lineLimit(1)
      }
      .frame(width: 90, height: 104)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .swatchReflectionEffect(reflection)
    .accessibilityLabel("\(category.title), Preview All")
    .accessibilityHint("Shows four \(category.title.lowercased()) options side by side")
  }
}
