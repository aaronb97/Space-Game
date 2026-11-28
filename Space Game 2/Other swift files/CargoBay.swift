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

    var occupiedCells: [CargoCell] {
        let shape = definition.rotations[rotation]
        return shape.offsetsFromAnchor.map { anchor + $0 }
    }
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
        if brick.rule == .leftWall && !cells.contains(where: { $0.x == 0 }) { return false }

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
        for rotation in brick.rotations.indices {
            for y in 0..<height {
                for x in 0..<width where permits(brick, rotation: rotation, at: CargoCell(x: x, y: y)) {
                    return true
                }
            }
        }
        return false
    }

    private func contains(_ cell: CargoCell) -> Bool {
        (0..<width).contains(cell.x) && (0..<height).contains(cell.y)
    }
}
