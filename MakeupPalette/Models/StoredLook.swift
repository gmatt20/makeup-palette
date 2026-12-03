import Foundation

/// The on-disk form of a `MakeupLook`: option ids plus the exact colors, so a
/// custom recolor survives and a look still loads if the catalog later changes
/// a shade. Options that no longer exist in the catalog are dropped on load.
struct StoredLook: Codable, Equatable {
  struct Effect: Codable, Equatable {
    var optionID: String
    var color: MakeupColor
  }

  var effects: [String: Effect]
  var intensities: [String: Float]
  var opacity: Float
  // Optional so looks saved before these existed still decode.
  var finishes: [String: MakeupFinish]?
  var browShapeID: String?
  var touchUps: TouchUps?

  init(_ look: MakeupLook) {
    effects = Dictionary(uniqueKeysWithValues: look.effects.map { category, option in
      (category.rawValue, Effect(optionID: option.id, color: option.tint))
    })
    intensities = Dictionary(uniqueKeysWithValues: look.intensities.map { ($0.key.rawValue, $0.value) })
    opacity = look.opacity
    finishes = Dictionary(uniqueKeysWithValues: look.finishes.map { ($0.key.rawValue, $0.value) })
    browShapeID = look.browShape?.id
    touchUps = look.touchUps
  }

  /// Rebuilds the look against the current catalog.
  var look: MakeupLook {
    var restored = MakeupLook(opacity: opacity.isFinite ? min(max(opacity, 0), 1) : 1)
    for (name, effect) in effects {
      guard let category = MakeupCategory(rawValue: name),
            let option = MakeupCatalog.option(id: effect.optionID),
            option.category == category
      else { continue }
      restored.effects[category] = option.recolored(to: effect.color)
    }
    for (name, value) in intensities {
      guard let category = MakeupCategory(rawValue: name), value.isFinite else { continue }
      restored.intensities[category] = min(max(value, 0), 1)
    }
    for (name, finish) in finishes ?? [:] {
      guard let category = MakeupCategory(rawValue: name), category.finishes.contains(finish)
      else { continue }
      restored.finishes[category] = finish
    }
    restored.browShape = browShapeID.flatMap(BrowShape.preset(id:))
    restored.touchUps = touchUps ?? .none
    return restored
  }
}

/// Saves and restores the look being edited, so the palette and the renderer
/// start a launch from the same state.
struct LookPersistence {
  private static let lookKey = "makeup.currentLook.v1"
  /// Pre-`StoredLook` builds persisted only the master opacity under this key.
  private static let legacyOpacityKey = "makeup.globalOpacity"

  var defaults: UserDefaults = .standard

  func load() -> MakeupLook {
    if let data = defaults.data(forKey: Self.lookKey),
       let stored = try? JSONDecoder().decode(StoredLook.self, from: data) {
      return stored.look
    }
    guard defaults.object(forKey: Self.legacyOpacityKey) != nil else { return .none }
    let opacity = defaults.float(forKey: Self.legacyOpacityKey)
    return MakeupLook(opacity: opacity.isFinite ? min(max(opacity, 0), 1) : 1)
  }

  func save(_ look: MakeupLook) {
    guard let data = try? JSONEncoder().encode(StoredLook(look)) else { return }
    defaults.set(data, forKey: Self.lookKey)
  }
}
