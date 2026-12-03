import CoreGraphics
import Vision

/// Where the parts of one face sit in a photo, in pixel coordinates with the
/// origin at the top left. Everything the photo renderer paints is placed from
/// these points, so no per-face artwork is needed.
struct FaceGeometry {
  /// Jawline from one temple, around the chin, to the other temple.
  var contour: [CGPoint]
  var eyebrows: [[CGPoint]]
  var eyes: [[CGPoint]]
  var outerLips: [CGPoint]
  var innerLips: [CGPoint]
  /// Down the bridge of the nose.
  var noseCrest: [CGPoint]

  /// Distance between the two ends of the jawline: the unit every size and
  /// blur is expressed in, so results scale with the face in the photo.
  var faceWidth: CGFloat {
    guard let first = contour.first, let last = contour.last else { return 0 }
    return first.distance(to: last)
  }

  var chin: CGPoint { contour.isEmpty ? .zero : contour[contour.count / 2] }
  var eyeCenters: [CGPoint] { eyes.map(\.centroid) }
  var center: CGPoint { (eyeCenters + [outerLips.centroid]).centroid }

  /// Unit vector from the chin toward the forehead. Follows a tilted head.
  var up: CGVector {
    let brows = eyebrows.map(\.centroid).centroid
    return CGVector(from: chin, to: brows).normalized
  }

  /// Unit vector pointing away from the face's midline on the side `point` is on.
  func outward(from point: CGPoint) -> CGVector {
    let right = CGVector(dx: -up.dy, dy: up.dx)
    let side = CGVector(from: center, to: point)
    return side.dx * right.dx + side.dy * right.dy >= 0
      ? right
      : CGVector(dx: -right.dx, dy: -right.dy)
  }
}

enum FaceAnalysisError: LocalizedError {
  case noFace
  case incomplete

  var errorDescription: String? {
    switch self {
    case .noFace:
      "We couldn't find a face in that photo. Try one where your face is clear and facing the camera."
    case .incomplete:
      "We couldn't make out your whole face in that photo. Try one with brighter, even light."
    }
  }
}

/// Finds the largest face in a photo with Apple's Vision framework. Runs on
/// device; the photo never leaves it.
enum PhotoFaceAnalyzer {
  static func analyze(_ image: CGImage) throws -> FaceGeometry {
    let request = VNDetectFaceLandmarksRequest()
    #if targetEnvironment(simulator)
    // The simulator has no neural engine or GPU compute for Vision.
    request.usesCPUOnly = true
    #endif
    try VNImageRequestHandler(cgImage: image, options: [:]).perform([request])

    let faces = request.results ?? []
    guard let face = faces.max(by: { $0.boundingBox.width < $1.boundingBox.width }) else {
      throw FaceAnalysisError.noFace
    }
    let size = CGSize(width: image.width, height: image.height)
    // Vision's origin is bottom-left; flip to the top-left origin used here.
    func points(_ region: VNFaceLandmarkRegion2D?) -> [CGPoint] {
      (region?.pointsInImage(imageSize: size) ?? []).map {
        CGPoint(x: $0.x, y: size.height - $0.y)
      }
    }
    // The face box, flipped to the top-left origin as well.
    let box = CGRect(
      x: face.boundingBox.minX * size.width,
      y: (1 - face.boundingBox.maxY) * size.height,
      width: face.boundingBox.width * size.width,
      height: face.boundingBox.height * size.height
    )
    guard box.width > 40 else { throw FaceAnalysisError.noFace }
    guard let landmarks = face.landmarks else { return .estimated(in: box) }

    let geometry = FaceGeometry(
      contour: points(landmarks.faceContour),
      eyebrows: [points(landmarks.leftEyebrow), points(landmarks.rightEyebrow)],
      eyes: [points(landmarks.leftEye), points(landmarks.rightEye)],
      outerLips: points(landmarks.outerLips),
      innerLips: points(landmarks.innerLips),
      noseCrest: points(landmarks.noseCrest)
    )
    // Vision's face box is dependable everywhere, but its landmark model is
    // not: in the iOS Simulator it returns a tiny, scrambled cluster of points.
    // When the landmarks don't span the box they came from, place the features
    // from the box instead. Rougher, but always a face-shaped result.
    return geometry.isPlausible(in: box) ? geometry : .estimated(in: box)
  }
}

extension FaceGeometry {
  /// Whether these landmarks could belong to the face in `box`: complete,
  /// about as wide as the box, and arranged brows-over-eyes-over-lips.
  func isPlausible(in box: CGRect) -> Bool {
    guard contour.count >= 5,
          outerLips.count >= 4,
          eyes.count == 2, eyes.allSatisfy({ $0.count >= 4 }),
          eyebrows.count == 2, eyebrows.allSatisfy({ $0.count >= 3 })
    else { return false }
    let reach = box.insetBy(dx: -box.width * 0.25, dy: -box.height * 0.25)
    let lips = outerLips.centroid
    let eyeLine = eyeCenters.centroid
    return faceWidth > box.width * 0.6
      && reach.contains(lips)
      && reach.contains(eyeLine)
      && eyeCenters[0].distance(to: eyeCenters[1]) > box.width * 0.25
      && eyeLine.distance(to: lips) > box.height * 0.2
  }

  /// A face laid out from typical proportions inside Vision's face box (which
  /// runs from mid-forehead to chin, ear to ear). Assumes an upright face
  /// looking at the camera.
  static func estimated(in box: CGRect) -> FaceGeometry {
    func point(_ fx: CGFloat, _ fy: CGFloat) -> CGPoint {
      CGPoint(x: box.minX + fx * box.width, y: box.minY + fy * box.height)
    }
    /// Mirrors a list of points drawn for the left half of the face.
    func mirrored(_ points: [CGPoint]) -> [CGPoint] {
      points.map { CGPoint(x: box.minX + box.maxX - $0.x, y: $0.y) }
    }

    let leftJaw = [point(0.02, 0.27), point(0.04, 0.45), point(0.10, 0.62),
                   point(0.20, 0.78), point(0.34, 0.90)]
    let contour = leftJaw + [point(0.5, 0.95)] + mirrored(leftJaw).reversed()

    // Clockwise from the outer corner.
    let leftEye = [point(0.185, 0.272), point(0.235, 0.245), point(0.300, 0.243),
                   point(0.355, 0.272), point(0.300, 0.292), point(0.235, 0.292)]
    // Upper edge tail-to-head, then lower edge head-to-tail.
    let leftBrow = [point(0.145, 0.172), point(0.230, 0.135), point(0.330, 0.140), point(0.420, 0.160),
                    point(0.420, 0.195), point(0.330, 0.172), point(0.230, 0.165)]

    let outerLips = [point(0.35, 0.700), point(0.42, 0.668), point(0.47, 0.655), point(0.50, 0.665),
                     point(0.53, 0.655), point(0.58, 0.668), point(0.65, 0.700),
                     point(0.58, 0.745), point(0.50, 0.765), point(0.42, 0.745)]
    let innerLips = [point(0.39, 0.700), point(0.50, 0.697), point(0.61, 0.700), point(0.50, 0.706)]

    return FaceGeometry(
      contour: contour,
      eyebrows: [leftBrow, mirrored(leftBrow)],
      eyes: [leftEye, mirrored(leftEye)],
      outerLips: outerLips,
      innerLips: innerLips,
      noseCrest: [point(0.5, 0.27), point(0.5, 0.39), point(0.5, 0.50)]
    )
  }
}

// MARK: - Small geometry helpers

extension CGPoint {
  func distance(to other: CGPoint) -> CGFloat {
    hypot(other.x - x, other.y - y)
  }

  func moved(_ vector: CGVector, by amount: CGFloat) -> CGPoint {
    CGPoint(x: x + vector.dx * amount, y: y + vector.dy * amount)
  }

  func mixed(with other: CGPoint, _ t: CGFloat) -> CGPoint {
    CGPoint(x: x + (other.x - x) * t, y: y + (other.y - y) * t)
  }
}

extension CGVector {
  init(from start: CGPoint, to end: CGPoint) {
    self.init(dx: end.x - start.x, dy: end.y - start.y)
  }

  var length: CGFloat { hypot(dx, dy) }

  var normalized: CGVector {
    let length = length
    return length > 0 ? CGVector(dx: dx / length, dy: dy / length) : CGVector(dx: 0, dy: -1)
  }

  var reversed: CGVector { CGVector(dx: -dx, dy: -dy) }

  func dot(_ other: CGVector) -> CGFloat { dx * other.dx + dy * other.dy }
}

extension Array where Element == CGPoint {
  var centroid: CGPoint {
    guard !isEmpty else { return .zero }
    let sum = reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
    return CGPoint(x: sum.x / CGFloat(count), y: sum.y / CGFloat(count))
  }
}
