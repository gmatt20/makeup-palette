import SwiftUI

/// Full-screen 2×2 grid of faces, each wearing a different option from one
/// category, with vertical up / down / close controls at the bottom right.
/// Tapping a face picks that option.
///
/// Renderer-agnostic: the grid only hands each cell a finished `MakeupLook`,
/// and the caller supplies `cell`, the view that draws a look. Swapping the 3D
/// face for a live camera means passing a different `cell`, nothing else.
struct PreviewAllGridView<Cell: View>: View {
  var session: PreviewAllSession
  var baseLook: MakeupLook
  /// Whether an option is a premium shade the user has not unlocked.
  var isLocked: (MakeupOption) -> Bool
  /// The user tapped a face. Receives the option as shown, including any
  /// custom recolor carried over from the base look.
  var onSelect: (MakeupOption) -> Void
  var onPrevious: () -> Void
  var onNext: () -> Void
  var onCancel: () -> Void
  @ViewBuilder var cell: (MakeupLook) -> Cell

  private let columns = [
    GridItem(.flexible(), spacing: 2),
    GridItem(.flexible(), spacing: 2)
  ]

  var body: some View {
    let cells = session.looks(over: baseLook)

    GeometryReader { geometry in
      // Two rows split the full height; the 2pt gutter is subtracted once.
      let rowHeight = (geometry.size.height - 2) / 2

      LazyVGrid(columns: columns, spacing: 2) {
        // Keyed by grid slot (not option) so paging re-applies the look to the
        // existing renderer instead of rebuilding four faces each time.
        ForEach(Array(cells.enumerated()), id: \.offset) { _, entry in
          let option = entry.look.option(for: session.category) ?? entry.option
          let locked = isLocked(entry.option)

          cell(entry.look)
            .frame(height: rowHeight)
            .overlay(alignment: .bottomLeading) {
              OptionChip(option: option, isLocked: locked)
                .padding(10)
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .onTapGesture { onSelect(option) }
            .accessibilityElement(children: .ignore)
            .accessibilityAddTraits(.isButton)
            .accessibilityLabel("\(session.category.title) preview, \(option.name)\(locked ? ", premium locked" : "")")
            .accessibilityHint(locked ? "Opens premium" : "Applies this shade")
        }
      }
    }
    .background(.black)
    .ignoresSafeArea()
    .overlay(alignment: .bottomTrailing) {
      PreviewAllControls(
        session: session,
        onPrevious: onPrevious,
        onNext: onNext,
        onCancel: onCancel
      )
      .padding(.trailing, 12)
      .padding(.bottom, 8)
      // Hug the physical side in landscape instead of sitting inside the
      // (wide) sensor-housing safe-area inset; the bottom inset still keeps
      // the column clear of the home indicator and rounded corner.
      .ignoresSafeArea(.container, edges: .horizontal)
    }
    .sensoryFeedback(.selection, trigger: session.visibleOptions.map(\.id))
  }
}

/// Names the shade a cell is wearing.
private struct OptionChip: View {
  var option: MakeupOption
  var isLocked: Bool

  var body: some View {
    HStack(spacing: 7) {
      Circle()
        .fill(Color(makeupColor: option.tint))
        .frame(width: 14, height: 14)
        .overlay { Circle().strokeBorder(.white.opacity(0.6), lineWidth: 1) }

      Text(option.name)
        .font(.caption.weight(.semibold))
        .lineLimit(1)

      if isLocked {
        Image(systemName: "lock.fill")
          .font(.caption2.weight(.bold))
          .foregroundStyle(PaletteStyle.premiumGold)
      }
    }
    .foregroundStyle(.white)
    .padding(.horizontal, 10)
    .padding(.vertical, 7)
    .background(.black.opacity(0.55), in: Capsule())
  }
}

private struct PreviewAllControls: View {
  var session: PreviewAllSession
  var onPrevious: () -> Void
  var onNext: () -> Void
  var onCancel: () -> Void

  private var canCycle: Bool { session.pageCount > 1 }

  var body: some View {
    VStack(spacing: 8) {
      Button("Previous Variations", systemImage: "chevron.up", action: onPrevious)
        .disabled(!canCycle)

      Button("Next Variations", systemImage: "chevron.down", action: onNext)
        .disabled(!canCycle)

      Button("Close Preview All", systemImage: "xmark", action: onCancel)
    }
    .labelStyle(.iconOnly)
    .font(.title3.weight(.semibold))
    .buttonStyle(.glass)
    .buttonBorderShape(.circle)
    .controlSize(.large)
    .environment(\.colorScheme, .dark)
  }
}
