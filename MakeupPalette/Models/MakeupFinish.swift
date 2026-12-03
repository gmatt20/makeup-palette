/// How a product catches the light. Renderers that can't draw finishes ignore
/// this; see `RendererCapabilities.finishes`.
enum MakeupFinish: String, CaseIterable, Identifiable, Codable {
  case matte
  case satin
  case gloss
  case shimmer

  var id: Self { self }

  var title: String {
    switch self {
    case .matte: "Matte"
    case .satin: "Satin"
    case .gloss: "Gloss"
    case .shimmer: "Shimmer"
    }
  }
}

/// Retouching that is not makeup: it changes the face itself rather than
/// adding a product. Off by default so a try-on stays honest about what makeup
/// alone does. Only photo renderers can apply it.
struct TouchUps: Equatable, Codable {
  /// Skin smoothing strength, 0...1.
  var skinSmoothing: Float = 0
  /// Teeth whitening strength, 0...1.
  var teethWhitening: Float = 0

  static let none = TouchUps()

  var isEmpty: Bool { skinSmoothing <= 0 && teethWhitening <= 0 }
}
