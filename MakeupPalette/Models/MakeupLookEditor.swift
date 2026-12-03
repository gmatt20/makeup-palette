import Foundation

/// The editing state behind a bridge: the current look plus undo/redo history.
///
/// A pure value with no renderer or UI knowledge, so every bridge (mock, 3D
/// face, a future live camera) edits a look the same way. Each mutation
/// returns whether the look actually changed, so the owner only re-renders
/// and saves when it did.
struct MakeupLookEditor: Equatable {
  /// Oldest steps are dropped beyond this many.
  static let historyLimit = 50
  /// Continuous edits of the same control (a slider or color-wheel drag)
  /// within this window collapse into a single undo step.
  static let coalesceWindow: TimeInterval = 1

  private(set) var look: MakeupLook
  private var undoStack: [MakeupLook] = []
  private var redoStack: [MakeupLook] = []
  private var lastKey: String?
  private var lastChange = Date.distantPast

  init(look: MakeupLook = .none) {
    self.look = look
  }

  var canUndo: Bool { !undoStack.isEmpty }
  var canRedo: Bool { !redoStack.isEmpty }

  /// Applies `option` to `category`, or clears it when nil. Re-coloring the
  /// option that is already applied (the color editor streaming) coalesces.
  @discardableResult
  mutating func select(
    _ option: MakeupOption?,
    for category: MakeupCategory,
    at now: Date = Date()
  ) -> Bool {
    if let option, option.category != category { return false }
    let isRecolor = option != nil && option?.id == look.effects[category]?.id
    let key = isRecolor ? "recolor.\(category.rawValue)" : nil
    return mutate(key: key, at: now) { $0.effects[category] = option }
  }

  @discardableResult
  mutating func setIntensity(
    _ value: Float,
    for category: MakeupCategory,
    at now: Date = Date()
  ) -> Bool {
    guard value.isFinite else { return false }
    return mutate(key: "intensity.\(category.rawValue)", at: now) {
      $0.intensities[category] = min(max(value, 0), 1)
    }
  }

  @discardableResult
  mutating func setOpacity(_ value: Float, at now: Date = Date()) -> Bool {
    guard value.isFinite else { return false }
    return mutate(key: "opacity", at: now) { $0.opacity = min(max(value, 0), 1) }
  }

  @discardableResult
  mutating func setFinish(_ finish: MakeupFinish, for category: MakeupCategory) -> Bool {
    guard category.finishes.contains(finish) else { return false }
    return mutate(key: nil, at: Date()) { $0.finishes[category] = finish }
  }

  @discardableResult
  mutating func setBrowShape(_ shape: BrowShape?) -> Bool {
    mutate(key: nil, at: Date()) { $0.browShape = shape }
  }

  @discardableResult
  mutating func setTouchUps(_ touchUps: TouchUps, at now: Date = Date()) -> Bool {
    var clamped = touchUps
    clamped.skinSmoothing = clamped.skinSmoothing.isFinite ? min(max(clamped.skinSmoothing, 0), 1) : 0
    clamped.teethWhitening = clamped.teethWhitening.isFinite ? min(max(clamped.teethWhitening, 0), 1) : 0
    return mutate(key: "touchUps", at: now) { $0.touchUps = clamped }
  }

  /// Swaps in a whole look (a preset or a saved look) as one undo step.
  @discardableResult
  mutating func replace(with newLook: MakeupLook) -> Bool {
    mutate(key: nil, at: Date()) { $0 = newLook }
  }

  /// Removes every product, finish, brow shape and touch-up. The master opacity is a viewing
  /// preference rather than makeup, so it survives a reset.
  @discardableResult
  mutating func reset() -> Bool {
    mutate(key: nil, at: Date()) {
      $0 = MakeupLook(opacity: $0.opacity)
    }
  }

  @discardableResult
  mutating func undo() -> Bool {
    guard let previous = undoStack.popLast() else { return false }
    redoStack.append(look)
    look = previous
    lastKey = nil
    return true
  }

  @discardableResult
  mutating func redo() -> Bool {
    guard let next = redoStack.popLast() else { return false }
    undoStack.append(look)
    look = next
    lastKey = nil
    return true
  }

  private mutating func mutate(
    key: String?,
    at now: Date,
    _ change: (inout MakeupLook) -> Void
  ) -> Bool {
    var next = look
    change(&next)
    guard next != look else { return false }

    let coalesces = key != nil
      && key == lastKey
      && now.timeIntervalSince(lastChange) < Self.coalesceWindow
    if !coalesces {
      undoStack.append(look)
      if undoStack.count > Self.historyLimit {
        undoStack.removeFirst(undoStack.count - Self.historyLimit)
      }
    }
    redoStack.removeAll()
    look = next
    lastKey = key
    lastChange = now
    return true
  }
}
