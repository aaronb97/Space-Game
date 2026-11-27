import SpriteKit

final class OrbitTrailLayer: SKNode {
    private struct Segment {
        let start: CGPoint
        let end: CGPoint
        let startDistance: CGFloat
        let endDistance: CGFloat
    }

    private let overscan: CGFloat = 96
    private let maximumFadeSteps = 16
    private var anchor: SpacePoint?
    private var trails: [OrbitCatalog.Trail] = []
    private var nodes: [SKShapeNode] = []

    func setTrails(_ trails: [OrbitCatalog.Trail]) {
        self.trails = trails
        invalidateProjection()
    }

    func invalidateProjection() {
        anchor = nil
    }

    func render(using projection: MapProjection, around ship: SpacePoint, in viewport: CGRect) {
        if let anchor {
            let offset = projection.project(anchor - ship)
            if max(abs(offset.x), abs(offset.y)) < overscan / 2 {
                // Translation alone can reuse the clipped paths while the ship is moving.
                position = CGPoint(x: offset.x, y: offset.y)
                return
            }
        }

        anchor = ship
        position = .zero
        let clipRect = viewport.insetBy(dx: -overscan, dy: -overscan)
        var visibleCount = 0
        for trail in trails {
            let extent = trail.extent / projection.zoom
            let head = projection.project(trail.points[0] - ship)
            let headPoint = CGPoint(x: head.x, y: head.y)
            guard extent >= 6, clipRect.insetBy(dx: -extent, dy: -extent).contains(headPoint) else { continue }

            var segments: [Segment] = []
            var previous = headPoint
            var fullLength: CGFloat = 0
            for sample in trail.points.dropFirst() {
                let projected = projection.project(sample - ship)
                let point = CGPoint(x: projected.x, y: projected.y)
                let length = hypot(point.x - previous.x, point.y - previous.y)
                if let (start, end, fractions) = Self.clipSegment(from: previous, to: point, in: clipRect) {
                    segments.append(Segment(start: start, end: end,
                                            startDistance: fullLength + length * fractions.lowerBound,
                                            endDistance: fullLength + length * fractions.upperBound))
                }
                fullLength += length
                previous = point
            }
            guard !segments.isEmpty else { continue }
            appendStrokes(for: segments, fullLength: fullLength, color: SKColor(trail.destination.color),
                          startingAt: &visibleCount)
        }
        for node in nodes.dropFirst(visibleCount) { node.isHidden = true }
    }

    private func appendStrokes(for segments: [Segment], fullLength: CGFloat, color: SKColor,
                               startingAt nextNode: inout Int) {
        // Short trails need fewer bands to draw the same visible fade.
        let fadeSteps = Int(min(CGFloat(maximumFadeSteps), max(4, ceil(fullLength / 4))))
        let step = fullLength / CGFloat(fadeSteps)
        var paths: [(band: Int, path: CGMutablePath)] = []
        var previousEnd: CGPoint?

        // Keep opacity tied to the whole orbit arc even when clipping hides its head.
        for segment in segments {
            let length = segment.endDistance - segment.startDistance
            guard length > 0 else { continue }
            let first = Int((segment.startDistance / step).rounded())
            let last = min(fadeSteps - 1, Int((segment.endDistance / step).rounded()))
            guard first <= last else { continue }
            for band in first...last {
                let lower = max(segment.startDistance, (CGFloat(band) - 0.5) * step)
                let upper = min(segment.endDistance, (CGFloat(band) + 0.5) * step)
                guard upper > lower else { continue }

                let start = point(on: segment, at: (lower - segment.startDistance) / length)
                let end = point(on: segment, at: (upper - segment.startDistance) / length)
                if paths.last?.band != band {
                    paths.append((band, CGMutablePath()))
                    previousEnd = nil
                }
                let path = paths[paths.count - 1].path
                if previousEnd != start { path.move(to: start) }
                path.addLine(to: end)
                previousEnd = end
            }
        }

        // Regular SpriteKit strokes provide the fade without a custom shader.
        for (band, path) in paths {
            let node = strokeNode(at: nextNode)
            node.strokeColor = color
            node.alpha = 1 - CGFloat(band) / CGFloat(fadeSteps)
            node.path = path
            node.isHidden = false
            nextNode += 1
        }
    }

    private func point(on segment: Segment, at fraction: CGFloat) -> CGPoint {
        if fraction == 0 { return segment.start }
        if fraction == 1 { return segment.end }
        return CGPoint(x: segment.start.x + (segment.end.x - segment.start.x) * fraction,
                       y: segment.start.y + (segment.end.y - segment.start.y) * fraction)
    }

    private func strokeNode(at index: Int) -> SKShapeNode {
        if index == nodes.count {
            let node = SKShapeNode()
            node.lineWidth = 1.5
            node.lineJoin = .round
            node.lineCap = .butt
            addChild(node)
            nodes.append(node)
        }
        return nodes[index]
    }

    static func clipSegment(from start: CGPoint, to end: CGPoint, in rect: CGRect)
        -> (CGPoint, CGPoint, ClosedRange<CGFloat>)? {
        // Intersect the segment's parameter interval with each axis of the viewport.
        var enter: CGFloat = 0
        var exit: CGFloat = 1
        func intersectsAxis(_ origin: CGFloat, _ delta: CGFloat, _ lower: CGFloat, _ upper: CGFloat) -> Bool {
            guard delta != 0 else { return origin >= lower && origin <= upper }
            let first = (lower - origin) / delta
            let second = (upper - origin) / delta
            enter = max(enter, min(first, second))
            exit = min(exit, max(first, second))
            return enter <= exit
        }

        let dx = end.x - start.x
        let dy = end.y - start.y
        guard intersectsAxis(start.x, dx, rect.minX, rect.maxX),
              intersectsAxis(start.y, dy, rect.minY, rect.maxY) else { return nil }
        func point(at fraction: CGFloat) -> CGPoint {
            if fraction == 0 { return start }
            if fraction == 1 { return end }
            return CGPoint(x: min(rect.maxX, max(rect.minX, start.x + dx * fraction)),
                           y: min(rect.maxY, max(rect.minY, start.y + dy * fraction)))
        }
        let first = point(at: enter)
        let last = point(at: exit)
        guard first != last else { return nil }
        return (first, last, enter...exit)
    }
}
