import CoreGraphics
import simd

struct MapCamera {
    static let defaultZoom = 1.0
    static let overviewZoom = 1.5
    private static let maximumZoom = 9.85e14

    private(set) var zoom = defaultZoom
    private var orientation = simd_quatd(angle: 0, axis: SIMD3(0, 0, 1))

    var isZoomedOut: Bool { zoom > Self.overviewZoom }

    // Zoom is kilometers per scene point. Depth is kept for sprite ordering.
    var projection: MapProjection {
        MapProjection(zoom: zoom, rotation: simd_double3x3(orientation))
    }

    mutating func pinch(by scale: Double) {
        zoom = min(Self.maximumZoom, max(Self.defaultZoom, zoom / scale))
    }

    mutating func drag(by delta: CGPoint) {
        let axis = SIMD3<Double>(delta.y, delta.x, 0)
        let distance = simd_length(axis)
        guard distance > 0 else { return }
        let rotation = simd_quatd(angle: distance * .pi / 400, axis: axis / distance)
        orientation = simd_normalize(rotation * orientation)
    }

    mutating func roll(by angle: Double) {
        let rotation = simd_quatd(angle: angle, axis: SIMD3(0, 0, 1))
        orientation = simd_normalize(rotation * orientation)
    }

    func returningToDefault(progress: Double) -> Self {
        let initial = Self()
        guard progress < 1 else { return initial }
        let eased = progress * progress * (3 - 2 * progress)
        var result = self
        result.zoom = exp(log(zoom) + (log(initial.zoom) - log(zoom)) * eased)
        result.orientation = simd_slerp(orientation, initial.orientation, eased)
        return result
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
