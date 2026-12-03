import SwiftUI

/// A captured look ready to share: the rendered face plus the look it shows.
struct SharedLook: Identifiable {
  let id = UUID()
  let image: UIImage
  let look: MakeupLook

  /// "Lipstick: Classic Red (similar to MAC Ruby Woo Lipstick)" lines — where
  /// to start shopping to recreate the look.
  var productLines: [String] {
    look.activeOptions.map { option in
      let line = "\(option.category.title): \(option.name)"
      guard let product = MakeupCatalog.similarProduct(to: option) else { return line }
      return "\(line) (similar to \(product.displayName))"
    }
  }
}

/// Preview of a captured look with its product list and a share button.
struct ShareLookSheet: View {
  var shared: SharedLook

  @Environment(\.dismiss) private var dismiss

  private var image: Image { Image(uiImage: shared.image) }

  private var message: String {
    (["My Glammie look"] + shared.productLines).joined(separator: "\n")
  }

  var body: some View {
    NavigationStack {
      ScrollView {
        VStack(alignment: .leading, spacing: 20) {
          image
            .resizable()
            .scaledToFit()
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .frame(maxWidth: .infinity, maxHeight: 360)
            .accessibilityLabel("Your look")

          VStack(alignment: .leading, spacing: 10) {
            Text("What's in this look")
              .font(PaletteTypography.section)

            ForEach(shared.look.activeOptions) { option in
              HStack(alignment: .top, spacing: 10) {
                Circle()
                  .fill(Color(makeupColor: option.tint))
                  .frame(width: 18, height: 18)
                  .overlay { Circle().strokeBorder(Color(white: 0.85), lineWidth: 1) }
                VStack(alignment: .leading, spacing: 2) {
                  HStack(spacing: 6) {
                    Text(option.category.title)
                      .foregroundStyle(.secondary)
                    Text(option.name)
                  }
                  if let product = MakeupCatalog.similarProduct(to: option) {
                    Text("Similar to \(product.displayName)")
                      .foregroundStyle(PaletteStyle.accent)
                  }
                }
                .font(PaletteTypography.label)
                Spacer(minLength: 0)
              }
              .accessibilityElement(children: .combine)
            }

            Text("Similar products are a starting point. Screen colors are not exact shade matches.")
              .font(.custom("HelveticaNeue", size: 12, relativeTo: .caption))
              .foregroundStyle(.secondary)
              .fixedSize(horizontal: false, vertical: true)
          }

          ShareLink(
            item: image,
            message: Text(message),
            preview: SharePreview("My Glammie look", image: image)
          ) {
            Label("Share", systemImage: "square.and.arrow.up")
              .font(.custom("HelveticaNeue-Bold", size: 18, relativeTo: .headline))
              .frame(maxWidth: .infinity)
              .padding(.vertical, 14)
              .background(PaletteStyle.accent, in: RoundedRectangle(cornerRadius: 16))
              .foregroundStyle(.white)
          }
          .buttonStyle(.plain)
        }
        .padding(24)
      }
      .background(.white)
      .navigationTitle("Share Look")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .confirmationAction) {
          Button("Done") { dismiss() }
        }
      }
    }
    .foregroundStyle(.black)
    .environment(\.colorScheme, .light)
  }
}
