/// One makeup product the user can apply. Declaration order is the order rows
/// appear inside their group and the order effects are listed.
///
/// A category is renderer-agnostic: the face adapter decides which regions of
/// its own model a category paints (see `MakeupCategory.coreTreatments`).
enum MakeupCategory: String, CaseIterable, Identifiable, Codable {
  case lips
  case lipLiner
  case blush
  case bronzer
  case contour
  case highlight
  case eyeshadow
  case eyeliner
  case mascara
  case brow
  case foundation
  case concealer

  var id: Self { self }

  var title: String {
    switch self {
    case .lips: "Lipstick"
    case .lipLiner: "Lip Liner"
    case .blush: "Blush"
    case .bronzer: "Bronzer"
    case .contour: "Contour"
    case .highlight: "Highlight"
    case .eyeshadow: "Eyeshadow"
    case .eyeliner: "Eyeliner"
    case .mascara: "Mascara"
    case .brow: "Brows"
    case .foundation: "Foundation"
    case .concealer: "Concealer"
    }
  }

  var group: MakeupGroup {
    switch self {
    case .lips, .lipLiner: .lips
    case .blush, .bronzer, .contour, .highlight: .cheeks
    case .eyeshadow, .eyeliner, .mascara, .brow: .eyes
    case .foundation, .concealer: .skin
    }
  }

  /// The finishes this product comes in; empty when finish doesn't apply.
  var finishes: [MakeupFinish] {
    switch self {
    case .lips: [.matte, .satin, .gloss, .shimmer]
    case .eyeshadow: [.matte, .satin, .shimmer]
    case .highlight: [.satin, .shimmer]
    default: []
    }
  }

  /// Strength a product starts at until the user moves its intensity slider.
  /// Full-coverage products start sheer so one tap never repaints the face.
  var defaultIntensity: Float {
    switch self {
    case .lips, .blush, .brow, .eyeliner: 1
    case .lipLiner, .eyeshadow: 0.8
    case .highlight, .mascara: 0.7
    case .bronzer, .contour: 0.6
    case .concealer: 0.5
    case .foundation: 0.4
    }
  }
}

/// A palette tab: the part of the face a set of categories belongs to.
/// Declaration order is tab order.
enum MakeupGroup: String, CaseIterable, Identifiable {
  case lips
  case cheeks
  case eyes
  case skin

  var id: Self { self }

  var title: String {
    switch self {
    case .lips: "Lips"
    case .cheeks: "Cheeks"
    case .eyes: "Eyes"
    case .skin: "Skin"
    }
  }

  var categories: [MakeupCategory] {
    MakeupCategory.allCases.filter { $0.group == self }
  }
}
