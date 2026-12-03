import Foundation

/// A real, widely sold product whose shade is in the same family as one of
/// the catalog's swatches — a place to start shopping, not a color match.
///
/// These are hand-picked by name only. Screen color is not product color, so
/// the UI always words this as "similar to" and never as an exact match.
struct RealProduct: Equatable {
  let brand: String
  let name: String

  var displayName: String { "\(brand) \(name)" }

  /// A web search for the product. A search link rather than a store link, so
  /// it can't go stale and favors no retailer.
  var searchURL: URL? {
    var components = URLComponents(string: "https://www.google.com/search")
    components?.queryItems = [URLQueryItem(name: "q", value: displayName)]
    return components?.url
  }
}
