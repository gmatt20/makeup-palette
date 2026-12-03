/// An immutable snapshot of the look the fake-camera (FC) face should render.
///
/// This is the single surface the makeup palette (MP) writes and the FC reads.
/// Any renderer — the 3D stand-in today, a live camera later — can replace
/// another by consuming this value alone.
struct MakeupLook: Equatable {
  /// The applied option per product; absent products are bare.
  var effects: [MakeupCategory: MakeupOption]
  /// Per-product strength, 0...1. A product the user has not adjusted falls
  /// back to `MakeupCategory.defaultIntensity`. Kept even while a product is
  /// off, so switching shade keeps the strength the user chose.
  var intensities: [MakeupCategory: Float]
  /// The finish chosen per product. Absent = `.satin`. Only meaningful for
  /// categories whose `finishes` is non-empty.
  var finishes: [MakeupCategory: MakeupFinish]
  /// The brow shape, if any — the outline that the brow tint in
  /// `effects[.brow]` fills. Without a brow tint it draws nothing.
  var browShape: BrowShape?
  /// Retouching (skin smoothing, teeth whitening). Not makeup.
  var touchUps: TouchUps
  /// Master strength applied on top of every product's own intensity, 0...1.
  /// The FC dims the rendered makeup by this amount — never the palette.
  var opacity: Float

  init(
    effects: [MakeupCategory: MakeupOption] = [:],
    intensities: [MakeupCategory: Float] = [:],
    finishes: [MakeupCategory: MakeupFinish] = [:],
    browShape: BrowShape? = nil,
    touchUps: TouchUps = .none,
    opacity: Float = 1
  ) {
    self.effects = effects
    self.intensities = intensities
    self.finishes = finishes
    self.browShape = browShape
    self.touchUps = touchUps
    self.opacity = opacity
  }

  static let none = MakeupLook()

  /// True when nothing is applied: no products and no touch-ups. A brow
  /// shape alone draws nothing, so it doesn't count.
  var isEmpty: Bool { effects.isEmpty && touchUps.isEmpty }

  func option(for category: MakeupCategory) -> MakeupOption? {
    effects[category]
  }

  /// The product's own strength, before the master opacity.
  func intensity(for category: MakeupCategory) -> Float {
    intensities[category] ?? category.defaultIntensity
  }

  /// The product's finish, defaulting to satin.
  func finish(for category: MakeupCategory) -> MakeupFinish {
    finishes[category] ?? .satin
  }

  /// What a renderer should draw: the product's intensity scaled by the
  /// master opacity, clamped to 0...1.
  func strength(for category: MakeupCategory) -> Float {
    min(max(intensity(for: category) * opacity, 0), 1)
  }

  /// Active products in palette order, for stable presentation.
  var activeOptions: [MakeupOption] {
    MakeupCategory.allCases.compactMap { effects[$0] }
  }
}
