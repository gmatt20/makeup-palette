/// A light shining on the whole face, as a multiplier per sRGB channel. 1 leaves the texture
/// alone; above 1 brightens. Unequal channels warm or cool the light.
public struct LightGain: Equatable, Sendable {
    public var red: Double
    public var green: Double
    public var blue: Double

    public init(red: Double, green: Double, blue: Double) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    public static let neutral = LightGain(red: 1, green: 1, blue: 1)
}

/// Shared texture-compositing math for normalized sRGB channels and grayscale masks.
public enum MakeupBlend {
    /// Inputs must be in 0...1. Luminance always comes from the original skin texture.
    /// Artistic tint preserves detail; physically accurate finishes need a material shader.
    public static func channel(accumulated: Double, color: Double,
                               originalLuminance: Double, mask: Double, intensity: Double,
                               finish: Finish = .satin) -> Double {
        let alpha = intensity * mask * 0.8
        // Matte flattens the skin's own shading under the product; the others keep it.
        let shade = finish == .matte
            ? 0.66 + 0.30 * originalLuminance
            : 0.45 + 0.55 * originalLuminance
        return accumulated * (1 - alpha) + color * shade * alpha
    }

    /// White light added on top of a tinted texel, 0...1, for finishes that shine.
    /// `sparkle` is a stable per-texel random value in 0...1 (used by shimmer only).
    public static func shine(finish: Finish, originalLuminance: Double, mask: Double,
                             intensity: Double, sparkle: Double) -> Double {
        let strength = intensity * mask
        switch finish {
        case .matte, .satin:
            return 0
        case .gloss:
            // Only the texels that were already catching light get a wet-looking highlight.
            let lit = max(0, originalLuminance - 0.55) / 0.45
            return lit * lit * 0.55 * strength
        case .shimmer:
            let lit = max(0, originalLuminance - 0.5) / 0.5
            let fleck = sparkle > 0.965 ? 0.55 : 0
            return (lit * 0.18 + fleck) * strength
        }
    }
}
