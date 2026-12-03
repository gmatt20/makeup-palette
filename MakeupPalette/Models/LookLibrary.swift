import Foundation
import Observation

/// A look the user named and kept.
struct SavedLook: Identifiable, Codable, Equatable {
  var id = UUID()
  var name: String
  var stored: StoredLook
  var createdAt = Date()

  var look: MakeupLook { stored.look }
}

/// The user's saved looks, newest first, persisted between launches.
///
/// Palette-side data only: applying one goes through
/// `MakeupEffectBridge.applyLook`, like any other edit.
@MainActor
@Observable
final class LookLibrary {
  private(set) var saved: [SavedLook]

  @ObservationIgnored private let defaults: UserDefaults
  private static let key = "makeup.savedLooks.v1"

  init(defaults: UserDefaults = .standard) {
    self.defaults = defaults
    if let data = defaults.data(forKey: Self.key),
       let looks = try? JSONDecoder().decode([SavedLook].self, from: data) {
      saved = looks
    } else {
      saved = []
    }
  }

  /// Saves `look` under `name`; a blank name becomes "Look N".
  func save(_ look: MakeupLook, named name: String) {
    let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
    let finalName = trimmed.isEmpty ? "Look \(saved.count + 1)" : trimmed
    saved.insert(SavedLook(name: finalName, stored: StoredLook(look)), at: 0)
    persist()
  }

  func delete(_ look: SavedLook) {
    saved.removeAll { $0.id == look.id }
    persist()
  }

  private func persist() {
    guard let data = try? JSONEncoder().encode(saved) else { return }
    defaults.set(data, forKey: Self.key)
  }
}
