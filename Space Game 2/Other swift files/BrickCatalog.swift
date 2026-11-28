import Foundation

struct BrickDefinition {
    enum Rule {
        case none, fixed, floor, leftWall, noSameType, sameTypeOnly
    }

    let destination: String
    let baseReward: Int
    let rule: Rule
    let rotations: [CargoShape]

    var name: String { destination == "The Moon" ? "Moon Brick" : "\(destination) Brick" }

    init(_ destination: String, _ baseReward: Int, _ mask: [String], _ rule: Rule = .none) {
        self.destination = destination
        self.baseReward = baseReward
        self.rule = rule
        let cells = mask.reversed().enumerated().flatMap { y, row in
            row.enumerated().compactMap { x, character in
                character == "X" ? CargoCell(x: x, y: y) : nil
            }
        }
        var shape = CargoShape(cells: Set(cells))
        var shapes = [shape]
        if rule != .fixed {
            for _ in 1..<4 {
                shape = CargoShape(cells: Set(shape.cells.map { CargoCell(x: shape.height - 1 - $0.y, y: $0.x) }))
                if !shapes.contains(where: { $0.cells == shape.cells }) { shapes.append(shape) }
            }
        }
        rotations = shapes
    }

    var ruleDescription: String? {
        switch rule {
        case .none: return nil
        case .fixed: return "Fixed orientation"
        case .floor: return "Must touch the floor"
        case .leftWall: return "Must touch the left wall"
        case .noSameType: return "Keep edges away from another of this type"
        case .sameTypeOnly: return "Edges may touch only bricks of this type"
        }
    }

    func reward(after deliveries: Int) -> Int {
        let minimum = (baseReward + 1) / 2
        if deliveries == 0 { return baseReward + minimum }
        return max(minimum, Int(Double(baseReward) * pow(0.85, Double(deliveries))))
    }
}

enum BrickCatalog {
    static let bricks = [
        BrickDefinition("Earth", 10, ["XXXX", "XXXX"], .fixed),
        BrickDefinition("The Moon", 12, ["X", "X"]),
        BrickDefinition("Mercury", 20, ["XX", "XX", "XX", "XX"], .leftWall),
        BrickDefinition("Venus", 18, ["XX.", "XX.", "XXX"]),
        BrickDefinition("Mars", 30, ["XXXXX", "XXXXX", ".XXX."], .floor),
        BrickDefinition("Phobos", 26, ["XX"]),
        BrickDefinition("Deimos", 26, ["X", "X", "X"], .fixed),
        BrickDefinition("Io", 50, ["XX", "XX", "X."], .noSameType),
        BrickDefinition("Europa", 52, ["XX", "XX"], .sameTypeOnly),
        BrickDefinition("Ganymede", 56, ["XXXX", "XXXX", "XX..", "XX.."]),
        BrickDefinition("Callisto", 54, ["XXX", "XXX"], .leftWall),
        BrickDefinition("Mimas", 76, ["X"]),
        BrickDefinition("Enceladus", 78, ["X", "X", "X"], .leftWall),
        BrickDefinition("Tethys", 80, ["X.X", "XXX"]),
        BrickDefinition("Dione", 80, ["XX.", "XXX", ".XX"], .noSameType),
        BrickDefinition("Rhea", 82, ["XXXX", "XXXX"], .sameTypeOnly),
        BrickDefinition("Titan", 86, ["XXXXX", "XXXXX", "XXXXX", "XXXX."], .floor),
        BrickDefinition("Iapetus", 80, ["XXXX"], .fixed),
        BrickDefinition("Miranda", 112, ["XX.", "XXX", ".XX"], .leftWall),
        BrickDefinition("Ariel", 114, ["XXX", "XXX"], .noSameType),
        BrickDefinition("Umbriel", 114, ["X..X", "XXXX", "XXXX"], .sameTypeOnly),
        BrickDefinition("Titania", 122, ["XXXXX", "XXXXX", "XXXXX"], .floor),
        BrickDefinition("Oberon", 120, ["XXXXX", "XX.XX", "XX..."]),
        BrickDefinition("Triton", 165, ["XXXXX", "XXXXX", "X....", "X...."], .floor),
    ]
    static let byDestination = Dictionary(uniqueKeysWithValues: bricks.map { ($0.destination, $0) })
}
