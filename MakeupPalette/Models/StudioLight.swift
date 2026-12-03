/// The makeup-mirror light: a glowing frame around the camera that lights the
/// user's real face, and the same light simulated on the face being shown so
/// they can see how the makeup reads under it.
///
/// A viewing condition, not makeup — so it lives beside `MakeupLook` rather
/// than in it: it isn't undone, saved with a look, or shared.
struct StudioLight: Equatable, Codable {
  enum Tone: String, CaseIterable, Identifiable, Codable {
    case warm
    case neutral
    case cool

    var id: Self { self }

    var title: String {
      switch self {
      case .warm: "Warm"
      case .neutral: "Daylight"
      case .cool: "Cool"
      }
    }

    /// The color of the light itself, for drawing the glowing frame.
    var color: MakeupColor {
      switch self {
      case .warm: MakeupColor(red: 1, green: 0.92, blue: 0.78)
      case .neutral: MakeupColor(red: 1, green: 1, blue: 1)
      case .cool: MakeupColor(red: 0.88, green: 0.94, blue: 1)
      }
    }

    /// How the light shifts the color of what it falls on.
    fileprivate var cast: MakeupColor {
      switch self {
      case .warm: MakeupColor(red: 1.05, green: 1, blue: 0.90)
      case .neutral: MakeupColor(red: 1, green: 1, blue: 1)
      case .cool: MakeupColor(red: 0.93, green: 1, blue: 1.08)
      }
    }
  }

  var isOn = false
  var tone = Tone.neutral
  /// 0...1. Scales the frame's thickness and how much the face is brightened.
  var brightness: Float = 0.7

  static let off = StudioLight()

  /// What a renderer multiplies each color channel of the face by. All ones
  /// when the light is off.
  var gain: MakeupColor {
    guard isOn else { return MakeupColor(red: 1, green: 1, blue: 1) }
    let lift = 1 + 0.22 * min(max(brightness, 0), 1)
    let cast = tone.cast
    return MakeupColor(red: cast.red * lift, green: cast.green * lift, blue: cast.blue * lift)
  }
}
