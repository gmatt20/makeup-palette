enum MakeupCatalog {
  // Roughly one third of each color group is premium, to exercise the paywall.
  // Skin shades (foundation, concealer) are never premium: everyone should be
  // able to find their own shade for free.

  // MARK: Lips

  static let lipOptions: [MakeupOption] = [
    swatch(.lips, "lips.classicRed", "Classic Red", 0xC41E3A),
    swatch(.lips, "lips.nudeBeige", "Nude Beige", 0xC8A08A),
    swatch(.lips, "lips.rosyPink", "Rosy Pink", 0xD46A7E),
    swatch(.lips, "lips.berry", "Berry", 0x8E2A4F),
    swatch(.lips, "lips.coral", "Coral", 0xF26B5B),
    swatch(.lips, "lips.mauve", "Mauve", 0xA8757F),
    swatch(.lips, "lips.wine", "Wine", 0x5E1A2E, premium: true),
    swatch(.lips, "lips.peach", "Peach", 0xF4A68A, premium: true),
    swatch(.lips, "lips.hotPink", "Hot Pink", 0xE0457B, premium: true),
    swatch(.lips, "lips.brickBrown", "Brick Brown", 0x9C4A3A, premium: true)
  ]

  static let lipLinerOptions: [MakeupOption] = [
    swatch(.lipLiner, "lipLiner.rosewood", "Rosewood", 0x9E4A52),
    swatch(.lipLiner, "lipLiner.nude", "Nude", 0xB07A68),
    swatch(.lipLiner, "lipLiner.red", "True Red", 0xA01228),
    swatch(.lipLiner, "lipLiner.berry", "Berry", 0x6E1F3D),
    swatch(.lipLiner, "lipLiner.mocha", "Mocha", 0x7A4A3C, premium: true),
    swatch(.lipLiner, "lipLiner.plum", "Plum", 0x5A2240, premium: true)
  ]

  // MARK: Cheeks

  static let blushOptions: [MakeupOption] = [
    swatch(.blush, "blush.softPink", "Soft Pink", 0xF4A7B0),
    swatch(.blush, "blush.peach", "Peach", 0xF6A889),
    swatch(.blush, "blush.coral", "Coral", 0xE8837A),
    swatch(.blush, "blush.rose", "Rose", 0xD3727F),
    swatch(.blush, "blush.berry", "Berry", 0xB04A64, premium: true),
    swatch(.blush, "blush.terracotta", "Terracotta", 0xC6705A, premium: true)
  ]

  static let bronzerOptions: [MakeupOption] = [
    swatch(.bronzer, "bronzer.sunKissed", "Sun Kissed", 0xC08A5C),
    swatch(.bronzer, "bronzer.golden", "Golden", 0xB57B45),
    swatch(.bronzer, "bronzer.terracotta", "Terracotta", 0xA8623F),
    swatch(.bronzer, "bronzer.deepBronze", "Deep Bronze", 0x8A5232, premium: true)
  ]

  static let contourOptions: [MakeupOption] = [
    swatch(.contour, "contour.softTaupe", "Soft Taupe", 0x9A7F6E),
    swatch(.contour, "contour.coolBrown", "Cool Brown", 0x7D6253),
    swatch(.contour, "contour.warmSculpt", "Warm Sculpt", 0x8B6247),
    swatch(.contour, "contour.deepSculpt", "Deep Sculpt", 0x5E4536, premium: true)
  ]

  static let highlightOptions: [MakeupOption] = [
    swatch(.highlight, "highlight.champagne", "Champagne", 0xF7E3C4),
    swatch(.highlight, "highlight.pearl", "Pearl", 0xF8F0EA),
    swatch(.highlight, "highlight.roseGold", "Rose Gold", 0xF3C6B8),
    swatch(.highlight, "highlight.goldenHour", "Golden Hour", 0xF2D08A, premium: true),
    swatch(.highlight, "highlight.icy", "Icy", 0xE4EEF8, premium: true)
  ]

  // MARK: Eyes

  static let eyeshadowOptions: [MakeupOption] = [
    swatch(.eyeshadow, "eyeshadow.champagne", "Champagne", 0xE6CFB0),
    swatch(.eyeshadow, "eyeshadow.softTaupe", "Soft Taupe", 0xA68C7B),
    swatch(.eyeshadow, "eyeshadow.bronze", "Bronze", 0x9A6A3F),
    swatch(.eyeshadow, "eyeshadow.rose", "Rose", 0xC98A90),
    swatch(.eyeshadow, "eyeshadow.mauve", "Mauve", 0x8F6878),
    swatch(.eyeshadow, "eyeshadow.smoky", "Smoky", 0x4A4347),
    swatch(.eyeshadow, "eyeshadow.plum", "Plum", 0x6A3A5C, premium: true),
    swatch(.eyeshadow, "eyeshadow.emerald", "Emerald", 0x2F6B55, premium: true),
    swatch(.eyeshadow, "eyeshadow.navy", "Navy", 0x2B3A67, premium: true),
    swatch(.eyeshadow, "eyeshadow.copper", "Copper", 0xB8643A, premium: true)
  ]

  static let eyelinerOptions: [MakeupOption] = [
    swatch(.eyeliner, "eyeliner.black", "Black", 0x141214),
    swatch(.eyeliner, "eyeliner.brown", "Brown", 0x4A3024),
    swatch(.eyeliner, "eyeliner.charcoal", "Charcoal", 0x3C3C42),
    swatch(.eyeliner, "eyeliner.navy", "Navy", 0x1E2A52, premium: true),
    swatch(.eyeliner, "eyeliner.plum", "Plum", 0x4B2142, premium: true)
  ]

  static let mascaraOptions: [MakeupOption] = [
    swatch(.mascara, "mascara.black", "Black", 0x0E0D0F),
    swatch(.mascara, "mascara.brown", "Brown", 0x3A261D),
    swatch(.mascara, "mascara.burgundy", "Burgundy", 0x4A1826, premium: true)
  ]

  static let browOptions: [MakeupOption] = [
    swatch(.brow, "brow.taupe", "Taupe", 0x8B776B),
    swatch(.brow, "brow.softBrown", "Soft Brown", 0x6D4F3E),
    swatch(.brow, "brow.chestnut", "Chestnut", 0x794634),
    swatch(.brow, "brow.espresso", "Espresso", 0x352A28, premium: true)
  ]

  // MARK: Skin

  static let foundationOptions: [MakeupOption] = [
    swatch(.foundation, "foundation.porcelain", "Porcelain", 0xF3DCCB),
    swatch(.foundation, "foundation.ivory", "Ivory", 0xEACDB5),
    swatch(.foundation, "foundation.sand", "Sand", 0xDDB896),
    swatch(.foundation, "foundation.beige", "Beige", 0xCFA27E),
    swatch(.foundation, "foundation.honey", "Honey", 0xBD8A62),
    swatch(.foundation, "foundation.caramel", "Caramel", 0xA06F4A),
    swatch(.foundation, "foundation.chestnut", "Chestnut", 0x7C5033),
    swatch(.foundation, "foundation.espresso", "Espresso", 0x553522)
  ]

  static let concealerOptions: [MakeupOption] = [
    swatch(.concealer, "concealer.fair", "Fair", 0xF5E0D0),
    swatch(.concealer, "concealer.light", "Light", 0xEBCFB8),
    swatch(.concealer, "concealer.medium", "Medium", 0xD6AE8C),
    swatch(.concealer, "concealer.tan", "Tan", 0xB98A64),
    swatch(.concealer, "concealer.deep", "Deep", 0x86583A)
  ]

  static func options(for category: MakeupCategory) -> [MakeupOption] {
    switch category {
    case .lips: lipOptions
    case .lipLiner: lipLinerOptions
    case .blush: blushOptions
    case .bronzer: bronzerOptions
    case .contour: contourOptions
    case .highlight: highlightOptions
    case .eyeshadow: eyeshadowOptions
    case .eyeliner: eyelinerOptions
    case .mascara: mascaraOptions
    case .brow: browOptions
    case .foundation: foundationOptions
    case .concealer: concealerOptions
    }
  }

  private static let optionsByID: [String: MakeupOption] = Dictionary(
    uniqueKeysWithValues: MakeupCategory.allCases
      .flatMap { options(for: $0) }
      .map { ($0.id, $0) }
  )

  /// The catalog option with this id, in its original (un-recolored) shade.
  static func option(id: String) -> MakeupOption? {
    optionsByID[id]
  }

  /// The option in `category` whose shade is nearest to `color`, weighting
  /// lightness most — that is what the eye notices first in a skin match.
  static func closestOption(to color: MakeupColor, in category: MakeupCategory) -> MakeupOption? {
    func distance(_ a: MakeupColor, _ b: MakeupColor) -> Float {
      func luma(_ c: MakeupColor) -> Float { 0.2126 * c.red + 0.7152 * c.green + 0.0722 * c.blue }
      let dl = luma(a) - luma(b)
      let dr = (a.red - b.red) - dl
      let dg = (a.green - b.green) - dl
      let db = (a.blue - b.blue) - dl
      return 3 * dl * dl + dr * dr + dg * dg + db * db
    }
    return options(for: category).min { distance($0.tint, color) < distance($1.tint, color) }
  }

  // MARK: Similar real products

  // Hand-picked, well-known products in the same shade family as a swatch.
  // Approximate by nature — always presented as "similar to". Only swatches
  // with an obvious real-world counterpart are listed.
  private static let similarProducts: [String: RealProduct] = [
    "lips.classicRed": RealProduct(brand: "MAC", name: "Ruby Woo Lipstick"),
    "lips.nudeBeige": RealProduct(brand: "MAC", name: "Velvet Teddy Lipstick"),
    "lips.rosyPink": RealProduct(brand: "Charlotte Tilbury", name: "Pillow Talk Lipstick"),
    "lips.berry": RealProduct(brand: "Clinique", name: "Black Honey Almost Lipstick"),
    "lips.wine": RealProduct(brand: "MAC", name: "Diva Lipstick"),
    "lips.brickBrown": RealProduct(brand: "MAC", name: "Chili Lipstick"),
    "lipLiner.rosewood": RealProduct(brand: "MAC", name: "Whirl Lip Pencil"),
    "lipLiner.nude": RealProduct(brand: "MAC", name: "Spice Lip Pencil"),
    "lipLiner.red": RealProduct(brand: "MAC", name: "Cherry Lip Pencil"),
    "blush.softPink": RealProduct(brand: "Rare Beauty", name: "Soft Pinch Liquid Blush Happy"),
    "blush.peach": RealProduct(brand: "NARS", name: "Orgasm Blush"),
    "blush.rose": RealProduct(brand: "Rare Beauty", name: "Soft Pinch Liquid Blush Hope"),
    "bronzer.sunKissed": RealProduct(brand: "Benefit", name: "Hoola Matte Bronzer"),
    "bronzer.golden": RealProduct(brand: "NARS", name: "Laguna Bronzing Powder"),
    "highlight.champagne": RealProduct(brand: "Becca", name: "Champagne Pop Highlighter"),
    "highlight.goldenHour": RealProduct(brand: "Fenty Beauty", name: "Killawatt Highlighter Trophy Wife"),
    "eyeliner.black": RealProduct(brand: "Stila", name: "Stay All Day Liquid Eye Liner Intense Black"),
    "mascara.black": RealProduct(brand: "Maybelline", name: "Great Lash Mascara Very Black"),
    "brow.taupe": RealProduct(brand: "Anastasia Beverly Hills", name: "Brow Wiz Taupe"),
    "brow.softBrown": RealProduct(brand: "Anastasia Beverly Hills", name: "Brow Wiz Soft Brown")
  ]

  /// A real product in the same shade family as `option`, if one is listed.
  /// Nil for a recolored swatch — the user's own color has no counterpart.
  static func similarProduct(to option: MakeupOption) -> RealProduct? {
    guard option.tint == self.option(id: option.id)?.tint else { return nil }
    return similarProducts[option.id]
  }

  // MARK: Preset looks

  // Free presets use only free shades, so applying one never hands out a
  // premium shade.
  static let presets: [LookPreset] = [
    LookPreset(
      id: "preset.naturalDay",
      name: "Natural Day",
      tagline: "Fresh and barely there",
      steps: [
        step("blush.softPink", 0.6),
        step("lips.nudeBeige", 0.8),
        step("brow.taupe", 0.8),
        step("mascara.brown"),
        step("highlight.champagne", 0.5)
      ],
      isPremium: false
    ),
    LookPreset(
      id: "preset.softGlam",
      name: "Soft Glam",
      tagline: "Rosy, polished, camera-ready",
      steps: [
        step("eyeshadow.rose", 0.7),
        step("eyeliner.brown"),
        step("mascara.black"),
        step("blush.rose", 0.7),
        step("contour.softTaupe", 0.4),
        step("highlight.roseGold"),
        step("lips.rosyPink"),
        step("brow.softBrown")
      ],
      isPremium: false
    ),
    LookPreset(
      id: "preset.classicRed",
      name: "Classic Red",
      tagline: "A bold lip, everything else quiet",
      steps: [
        step("lips.classicRed"),
        step("lipLiner.red"),
        step("eyeliner.black"),
        step("mascara.black"),
        step("blush.softPink", 0.5),
        step("brow.softBrown")
      ],
      isPremium: false
    ),
    LookPreset(
      id: "preset.sunKissed",
      name: "Sun Kissed",
      tagline: "Warm bronze and coral",
      steps: [
        step("bronzer.sunKissed"),
        step("blush.peach"),
        step("lips.coral"),
        step("highlight.champagne"),
        step("eyeshadow.bronze", 0.6),
        step("mascara.brown")
      ],
      isPremium: false
    ),
    LookPreset(
      id: "preset.smokyEvening",
      name: "Smoky Evening",
      tagline: "Deep eyes and a wine lip",
      steps: [
        step("eyeshadow.smoky"),
        step("eyeliner.black"),
        step("mascara.black"),
        step("contour.coolBrown"),
        step("blush.berry", 0.5),
        step("lips.wine"),
        step("brow.espresso")
      ],
      isPremium: true
    ),
    LookPreset(
      id: "preset.berryCrush",
      name: "Berry Crush",
      tagline: "Plum eyes, berry everything",
      steps: [
        step("lips.berry"),
        step("lipLiner.berry"),
        step("eyeshadow.plum"),
        step("blush.berry"),
        step("mascara.burgundy"),
        step("highlight.pearl")
      ],
      isPremium: true
    )
  ]

  private static func step(_ optionID: String, _ intensity: Float? = nil) -> LookPreset.Step {
    LookPreset.Step(optionID: optionID, intensity: intensity)
  }

  /// Builds a solid-color swatch whose preview tile and applied tint share one
  /// color. Pass `premium: true` to gate it behind the subscription.
  private static func swatch(
    _ category: MakeupCategory,
    _ id: String,
    _ name: String,
    _ rgb: UInt32,
    premium: Bool = false
  ) -> MakeupOption {
    let color = MakeupColor(rgb: rgb)
    return MakeupOption(
      id: id,
      category: category,
      name: name,
      swatch: .color(color),
      tint: color,
      isPremium: premium
    )
  }
}
