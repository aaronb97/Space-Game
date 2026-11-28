import Foundation

struct BrickDefinition {
    enum Rule {
        case none, fixed, floor, leftWall, noSameType, sameTypeOnly
    }

    let destination: String
    let baseReward: Int
    let rule: Rule
    let rotations: [CargoShape]
    let color: Int

    var name: String { destination == "The Moon" ? "Moon Brick" : "\(destination) Brick" }

    init(_ destination: String, _ baseReward: Int, _ mask: [String], _ rule: Rule = .none, color: Int? = nil) {
        self.destination = destination
        self.baseReward = baseReward
        self.rule = rule
        self.color = color ?? OrbitCatalog.byName[destination]!.color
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
        BrickDefinition("Phobos", 26, ["XX"], color: 0x787878),
        BrickDefinition("Deimos", 26, ["X", "X", "X"], .fixed, color: 0x969696),

        // Jupiter's moons range from peach to reddish brown.
        BrickDefinition("Io", 50, ["XX", "XX", "X."], .noSameType, color: 0xe9ac6e),
        BrickDefinition("Europa", 52, ["XX", "XX"], .sameTypeOnly, color: 0xf6ddbc),
        BrickDefinition("Ganymede", 56, ["XXXX", "XXXX", "XX..", "XX.."], color: 0xc69269),
        BrickDefinition("Callisto", 54, ["XXX", "XXX"], .leftWall, color: 0x9b7051),

        // Saturn's moons use cream, sand, and gold.
        BrickDefinition("Mimas", 76, ["X"], color: 0xe7dfb7),
        BrickDefinition("Enceladus", 78, ["X", "X", "X"], .leftWall, color: 0xf4edcf),
        BrickDefinition("Tethys", 80, ["X.X", "XXX"], color: 0xcfc18d),
        BrickDefinition("Dione", 80, ["XX.", "XXX", ".XX"], .noSameType, color: 0xb6a671),
        BrickDefinition("Rhea", 82, ["XXXX", "XXXX"], .sameTypeOnly, color: 0xd8c078),
        BrickDefinition("Titan", 86, ["XXXXX", "XXXXX", "XXXXX", "XXXX."], .floor, color: 0xc39e50),
        BrickDefinition("Iapetus", 80, ["XXXX"], .fixed, color: 0x8a784b),

        // Uranus's moons use cyan shades, and Neptune's Triton is blue.
        BrickDefinition("Miranda", 112, ["XX.", "XXX", ".XX"], .leftWall, color: 0x7cc9d3),
        BrickDefinition("Ariel", 114, ["XXX", "XXX"], .noSameType, color: 0xb0e7eb),
        BrickDefinition("Umbriel", 114, ["X..X", "XXXX", "XXXX"], .sameTypeOnly, color: 0x478791),
        BrickDefinition("Titania", 122, ["XXXXX", "XXXXX", "XXXXX"], .floor, color: 0x52b3c7),
        BrickDefinition("Oberon", 120, ["XXXXX", "XX.XX", "XX..."], color: 0x5d9dab),
        BrickDefinition("Triton", 165, ["XXXXX", "XXXXX", "X....", "X...."], .floor, color: 0x7d9be5),
    ]
    static let byDestination = Dictionary(uniqueKeysWithValues: bricks.map { ($0.destination, $0) })
}
