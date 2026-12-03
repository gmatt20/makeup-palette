import SwiftUI

/// The Brow Shape row: None plus each `BrowShape` preset, drawn from the same
/// outline the renderer uses so the tile shows exactly the shape applied.
struct BrowShapeRow: View {
  var selected: BrowShape?
  var onSelect: (BrowShape?) -> Void

  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text("Brow Shape")
          .font(PaletteTypography.section)
        if let selected {
          Text(selected.name)
            .font(PaletteTypography.label)
            .foregroundStyle(.secondary)
        }
      }
      .padding(.horizontal, 20)

      ScrollView(.horizontal) {
        HStack(spacing: 10) {
          BrowShapeTile(shape: nil, isSelected: selected == nil) { onSelect(nil) }
          ForEach(BrowShape.presets) { shape in
            BrowShapeTile(shape: shape, isSelected: selected?.id == shape.id) { onSelect(shape) }
          }
        }
        .padding(.horizontal, 20)
      }
      .scrollIndicators(.hidden)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

private struct BrowShapeTile: View {
  var shape: BrowShape?
  var isSelected: Bool
  var action: () -> Void

  @Environment(\.swatchReflection) private var reflection

  var body: some View {
    Button(action: action) {
      VStack(spacing: 8) {
        ZStack {
          RoundedRectangle(cornerRadius: 14)
            .fill(Color(white: 0.95))

          if let shape {
            BrowOutline(shape: shape)
              .fill(Color(red: 0.24, green: 0.17, blue: 0.14))
              .blur(radius: shape.softness > 1 ? 0.8 : 0)
              .padding(.horizontal, 9)
          } else {
            Text("—")
              .font(.title2)
              .foregroundStyle(.secondary)
          }
        }
        .frame(width: 66, height: 66)
        .overlay {
          RoundedRectangle(cornerRadius: 14)
            .strokeBorder(isSelected ? .black : Color(white: 0.8), lineWidth: isSelected ? 2 : 1)
        }

        Text(shape?.name ?? "None")
          .font(PaletteTypography.label)
          .lineLimit(1)
      }
      .frame(width: 90, height: 104)
      .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .swatchReflectionEffect(reflection)
    .accessibilityLabel("Brow shape, \(shape?.name ?? "None")")
    .accessibilityValue(isSelected ? "Selected" : "Not selected")
  }
}

/// A `BrowShape` drawn across the available width, head on the left.
private struct BrowOutline: Shape {
  var shape: BrowShape

  func path(in rect: CGRect) -> Path {
    // Leave room on the right for the shape's own tail extension.
    let head = CGPoint(x: rect.minX, y: rect.midY + rect.height * 0.12)
    let tail = CGPoint(x: rect.maxX - rect.width * 0.14, y: rect.midY + rect.height * 0.12)
    let points = shape.outline(head: head, tail: tail, up: CGVector(dx: 0, dy: -1))
    var path = Path()
    guard let first = points.first else { return path }
    path.move(to: first)
    points.dropFirst().forEach { path.addLine(to: $0) }
    path.closeSubpath()
    return path
  }
}
