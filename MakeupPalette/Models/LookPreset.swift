/// A curated full-face look applied in one tap. The data lives in
/// `MakeupCatalog.presets`.
struct LookPreset: Identifiable, Equatable {
  struct Step: Equatable {
    var optionID: String
    /// Overrides the product's default strength when set.
    var intensity: Float?
  }

  let id: String
  let name: String
  let tagline: String
  let steps: [Step]
  /// Gated behind the premium subscription. See `PremiumStore`.
  let isPremium: Bool

  /// The preset's products, in palette order.
  var options: [MakeupOption] {
    let found = steps.compactMap { MakeupCatalog.option(id: $0.optionID) }
    return MakeupCategory.allCases.compactMap { category in
      found.first { $0.category == category }
    }
  }

  /// The preset as a look. The master opacity is the user's own setting, so
  /// the caller passes the current one through.
  func look(opacity: Float) -> MakeupLook {
    var look = MakeupLook(opacity: opacity)
    for step in steps {
      guard let option = MakeupCatalog.option(id: step.optionID) else { continue }
      look.effects[option.category] = option
      if let intensity = step.intensity {
        look.intensities[option.category] = intensity
      }
    }
    return look
  }
}
