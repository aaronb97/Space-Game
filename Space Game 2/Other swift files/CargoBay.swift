import Foundation

struct CargoCell: Hashable, Codable {
    let x: Int
    let y: Int

    static func + (lhs: Self, rhs: Self) -> Self {
        Self(x: lhs.x + rhs.x, y: lhs.y + rhs.y)
    }

    static func - (lhs: Self, rhs: Self) -> Self {
        Self(x: lhs.x - rhs.x, y: lhs.y - rhs.y)
    }

    static let edgeOffsets = [Self(x: 1, y: 0), Self(x: -1, y: 0), Self(x: 0, y: 1), Self(x: 0, y: -1)]
    static let touchOffsets = edgeOffsets + [
        Self(x: 1, y: 1), Self(x: 1, y: -1), Self(x: -1, y: 1), Self(x: -1, y: -1)
    ]
}

struct CargoShape {
    let cells: Set<CargoCell>
    let width: Int
    let height: Int
    let anchorOffset: CargoCell
    let offsetsFromAnchor: [CargoCell]

    init(cells: Set<CargoCell>) {
        self.cells = cells
        width = cells.map(\.x).max()! + 1
        height = cells.map(\.y).max()! + 1
        let anchor = cells.min { ($0.y, $0.x) < ($1.y, $1.x) }!
        anchorOffset = anchor
        offsetsFromAnchor = cells.map { $0 - anchor }
    }
}

struct CargoBrick: Codable {
    var id = UUID()
    let destination: String
    let payout: Int
    let expiresAt: Date?
    var anchor: CargoCell
    var rotation: Int

    var definition: BrickDefinition { BrickCatalog.byDestination[destination]! }

    func isExpired(at date: Date) -> Bool {
        guard let expiresAt else { return false }
        return date >= expiresAt
    }

    var placedShape: CargoShape {
        // Older placements can keep their footprint until they are moved.
        if destination == "Phobos", rotation == 1 { return BrickCatalog.verticalPhobos }
        return definition.rotations[rotation]
    }

    var occupiedCells: [CargoCell] { placedShape.offsetsFromAnchor.map { anchor + $0 } }
}

struct CargoBay {
    let width: Int
    let height: Int
    let occupancy: [CargoCell: CargoBrick]

    init(level: Int, bricks: [CargoBrick] = [], excluding id: UUID? = nil) {
        width = 4 + level
        height = 6 + level
        occupancy = Dictionary(uniqueKeysWithValues: bricks.filter { $0.id != id }.flatMap { brick in
            brick.occupiedCells.map { ($0, brick) }
        })
    }

    func permits(_ brick: BrickDefinition, rotation: Int, at anchor: CargoCell) -> Bool {
        guard brick.rotations.indices.contains(rotation), contains(anchor) else { return false }
        let shape = brick.rotations[rotation]
        let cells = shape.offsetsFromAnchor.map { anchor + $0 }
        guard cells.allSatisfy({ contains($0) && occupancy[$0] == nil }) else { return false }
        if brick.rule == .floor && !cells.contains(where: { $0.y == 0 }) { return false }
        if brick.rule == .surroundedByMoons && !hasMoonSurround(for: brick, shape: shape, at: anchor) { return false }
        if let incompatibleNeighbor = brick.incompatibleNeighbor,
           cells.contains(where: { cell in
               CargoCell.touchOffsets.contains { occupancy[cell + $0]?.destination == incompatibleNeighbor }
           }) { return false }

        for cell in cells {
            for offset in CargoCell.edgeOffsets {
                guard let neighbor = occupancy[cell + offset] else { continue }
                let sameType = brick.destination == neighbor.destination
                if [brick.rule, neighbor.definition.rule].contains(sameType ? .noSameType : .sameTypeOnly) {
                    return false
                }
            }
        }
        return true
    }

    func canFit(_ brick: BrickDefinition) -> Bool {
        firstPlacement(of: brick) != nil
    }

    func firstPlacement(of brick: BrickDefinition) -> (rotation: Int, anchor: CargoCell)? {
        for rotation in brick.rotations.indices {
            for y in 0..<height {
                for x in 0..<width {
                    let anchor = CargoCell(x: x, y: y)
                    if permits(brick, rotation: rotation, at: anchor) { return (rotation, anchor) }
                }
            }
        }
        return nil
    }

    func canFitInEmptyBay(_ brick: BrickDefinition) -> Bool {
        guard brick.rule == .surroundedByMoons else { return canFit(brick) }
        return brick.rotations.contains { $0.width + 2 <= width && $0.height + 2 <= height }
    }

    private func hasMoonSurround(for brick: BrickDefinition, shape: CargoShape, at anchor: CargoCell) -> Bool {
        let origin = anchor - shape.anchorOffset
        let right = origin.x + shape.width
        let top = origin.y + shape.height
        let horizontalEdges = (origin.x..<right).flatMap { x in
            [CargoCell(x: x, y: origin.y - 1), CargoCell(x: x, y: top)]
        }
        let verticalEdges = (origin.y..<top).flatMap { y in
            [CargoCell(x: origin.x - 1, y: y), CargoCell(x: right, y: y)]
        }
        return (horizontalEdges + verticalEdges).allSatisfy { cell in
            guard contains(cell), let moon = occupancy[cell] else { return false }
            return brick.acceptsSupportingMoon(moon.definition)
        }
    }

    private func contains(_ cell: CargoCell) -> Bool {
        (0..<width).contains(cell.x) && (0..<height).contains(cell.y)
    }
}
