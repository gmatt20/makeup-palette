import CoreGraphics

/// A brow shape described by a few numbers rather than an image, so it fits
/// any face: the renderer supplies where the brow starts and ends, and the
/// shape draws itself between those points.
///
/// Independent of brow color: `MakeupLook.effects[.brow]` supplies the tint,
/// this supplies the outline that tint fills. Like real brow pencil, a shape
/// can only add to the natural brow — it cannot remove hair.
struct BrowShape: Identifiable, Equatable {
  let id: String
  let name: String
  /// How far the peak lifts above the straight line from head to tail, as a
  /// fraction of the brow's length.
  var arch: CGFloat
  /// Where along the brow the peak sits, 0 (head) ... 1 (tail).
  var peak: CGFloat
  /// Thickness at the head, as a fraction of the brow's length.
  var thickness: CGFloat
  /// Extra length added past the natural tail, as a fraction of the length.
  var tail: CGFloat
  /// A dip before the rise, for an S-shaped brow. 0 = none.
  var sCurve: CGFloat = 0
  /// How soft the edge is drawn. 1 = crisp pencil, higher = feathered.
  var softness: CGFloat = 1

  static let presets: [BrowShape] = [
    BrowShape(id: "brow.natural", name: "Natural", arch: 0.10, peak: 0.62, thickness: 0.17, tail: 0),
    BrowShape(id: "brow.softArch", name: "Soft Arch", arch: 0.15, peak: 0.62, thickness: 0.17, tail: 0.05),
    BrowShape(id: "brow.highArch", name: "High Arch", arch: 0.22, peak: 0.66, thickness: 0.16, tail: 0.08),
    BrowShape(id: "brow.straight", name: "Straight", arch: 0.04, peak: 0.60, thickness: 0.18, tail: 0.05),
    BrowShape(id: "brow.rounded", name: "Rounded", arch: 0.15, peak: 0.50, thickness: 0.18, tail: 0.02),
    BrowShape(id: "brow.sShape", name: "S-Shape", arch: 0.17, peak: 0.66, thickness: 0.16, tail: 0.08, sCurve: 0.05),
    BrowShape(id: "brow.bold", name: "Bold", arch: 0.12, peak: 0.62, thickness: 0.24, tail: 0.05),
    BrowShape(id: "brow.feathered", name: "Feathered", arch: 0.11, peak: 0.62, thickness: 0.20, tail: 0, softness: 2.2)
  ]

  static func preset(id: String) -> BrowShape? {
    presets.first { $0.id == id }
  }

  /// The closed outline of this shape between a brow's `head` (the end nearest
  /// the nose) and `tail` (the outer end). `up` points from the eye toward the
  /// forehead; only its direction matters. Works in any coordinate space, so
  /// the palette icon and the photo renderer share it.
  func outline(head: CGPoint, tail tailPoint: CGPoint, up: CGVector) -> [CGPoint] {
    let dx = tailPoint.x - head.x
    let dy = tailPoint.y - head.y
    let length = (dx * dx + dy * dy).squareRoot()
    guard length > 0 else { return [] }
    let along = CGVector(dx: dx / length, dy: dy / length)
    // The perpendicular that points the same way as `up`.
    var normal = CGVector(dx: -along.dy, dy: along.dx)
    if normal.dx * up.dx + normal.dy * up.dy < 0 {
      normal = CGVector(dx: -normal.dx, dy: -normal.dy)
    }
    // A longer tail also drops a little, the way a drawn-out tail does.
    let extra = tail * length
    let end = CGPoint(
      x: tailPoint.x + along.dx * extra - normal.dx * extra * 0.35,
      y: tailPoint.y + along.dy * extra - normal.dy * extra * 0.35
    )

    let steps = 28
    var upper: [CGPoint] = []
    var lower: [CGPoint] = []
    for step in 0...steps {
      let t = CGFloat(step) / CGFloat(steps)
      let rise: CGFloat = t <= peak
        ? pow(sin(.pi / 2 * t / max(peak, 0.01)), 1.2)
        : pow(cos(.pi / 2 * (t - peak) / max(1 - peak, 0.01)), 0.9)
      let lift = (arch * rise - sCurve * sin(2 * .pi * t) * (1 - t)) * length
      // Full at the head (slightly rounded off), tapering to a point.
      let headRound = t < 0.08 ? 0.6 + 0.4 * (t / 0.08).squareRoot() : 1
      let half = thickness * length * (1 - 0.8 * pow(t, 1.6)) * headRound / 2
      let center = CGPoint(
        x: head.x + (end.x - head.x) * t + normal.dx * lift,
        y: head.y + (end.y - head.y) * t + normal.dy * lift
      )
      upper.append(CGPoint(x: center.x + normal.dx * half, y: center.y + normal.dy * half))
      lower.append(CGPoint(x: center.x - normal.dx * half, y: center.y - normal.dy * half))
    }
    return upper + lower.reversed()
  }
}
