import CoreGraphics
import simd

struct MapCamera {
  // The close-up map shows one kilometer per point.
  static let rocketSizeKilometers = CGSize(width: 20, height: 40)
  static let kilometersPerPoint = 1.0
  private var orientation = simd_quatd(angle: 0, axis: SIMD3(0, 0, 1))

  // Zoom is kilometers per scene point. Depth is kept for sprite ordering.
  var projection: MapProjection {
    MapProjection(zoom: Self.kilometersPerPoint, rotation: simd_double3x3(orientation))
  }

  mutating func roll(by angle: Double) {
    let rotation = simd_quatd(angle: angle, axis: SIMD3(0, 0, 1))
    orientation = simd_normalize(rotation * orientation)
  }
}

struct MapProjection {
  let zoom: Double
  let rotation: simd_double3x3

  func project(_ offset: SpacePoint) -> SIMD3<Double> {
    (rotation * offset.vector) / zoom
  }

  func direction(_ vector: SpacePoint) -> SIMD3<Double> {
    rotation * vector.vector
  }
}
