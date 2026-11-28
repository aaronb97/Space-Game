import Foundation

struct BrickDefinition {
    enum Rule {
        case none, fixed, floor, noSameType, sameTypeOnly, lockedAfterPlacement, perishable
        case explosive, rare, blocksLoading, reducesBoost, increasesBoost
        case surroundedByMoons
    }

    enum CollectionWindow {
        case morning, weekend

        var note: String {
            switch self {
            case .morning: return "Collect only from 6:00 a.m. to noon, local time."
            case .weekend: return "Collect only on Saturday and Sunday, local time."
            }
        }

        func includes(_ date: Date, in timeZone: TimeZone = .autoupdatingCurrent) -> Bool {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            switch self {
            case .morning:
                return (6..<12).contains(calendar.component(.hour, from: date))
            case .weekend:
                let weekday = calendar.component(.weekday, from: date)
                return weekday == 7 || weekday == 1
            }
        }
    }

    let destination: String
    let baseReward: Int
    let rule: Rule
    let rotations: [CargoShape]
    let color: Int
    let collectionWindow: CollectionWindow?
    let incompatibleNeighbor: String?

    var name: String { destination == "The Moon" ? "Moon Brick" : "\(destination) Brick" }
    var canMoveAfterPlacement: Bool { rule != .lockedAfterPlacement }
    var shelfLife: TimeInterval? { rule == .perishable ? 72 * 3_600 : nil }
    var drawWeight: Int { rule == .rare ? 1 : 10 }

    init(_ destination: String, _ baseReward: Int, _ mask: [String], _ rule: Rule = .none,
         color: Int? = nil, collectionWindow: CollectionWindow? = nil, incompatibleNeighbor: String? = nil) {
        self.destination = destination
        self.baseReward = baseReward
        self.rule = rule
        self.color = color ?? OrbitCatalog.byName[destination]!.color
        self.collectionWindow = collectionWindow
        self.incompatibleNeighbor = incompatibleNeighbor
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
        case .fixed:
            if let incompatibleNeighbor { return "Fixed orientation. Cannot touch \(incompatibleNeighbor), even at a corner." }
            return "Fixed orientation"
        case .floor: return "Must touch the floor"
        case .noSameType: return "Keep edges away from another of this type"
        case .sameTypeOnly: return "Edges may touch only bricks of this type"
        case .lockedAfterPlacement: return "Cannot be moved once placed"
        case .perishable: return "Expires 72 hours after placement"
        case .explosive: return "25% chance to explode on placement and destroy bricks touching an edge"
        case .rare: return "One-tenth the usual offer weight"
        case .blocksLoading: return "Blocks new brick placement while aboard"
        case .reducesBoost: return "Each Sedna brick aboard halves the speed added by a boost"
        case .increasesBoost: return "Each Mercury brick aboard adds 0.25× to the boost multiplier"
        case .surroundedByMoons: return "Every outside edge must touch \(destination) moon bricks"
        }
    }

    func acceptsSupportingMoon(_ brick: BrickDefinition) -> Bool {
        guard rule == .surroundedByMoons, let body = OrbitCatalog.byName[brick.destination] else { return false }
        return body.type == "Moon" && body.system == destination
    }

    var minimumReward: Int { (baseReward + 1) / 2 }

    func isCollectible(at date: Date) -> Bool { collectionWindow?.includes(date) ?? true }

    func reward(after deliveries: Int) -> Int {
        max(minimumReward, Int(Double(baseReward) * pow(0.85, Double(deliveries))))
    }
}

enum BrickCatalog {
    static let bricks = [
        BrickDefinition("Earth", 5, ["XXX", "XXX"], .fixed),
        BrickDefinition("The Moon", 10, ["X", "X"]),
        BrickDefinition("Mercury", 15, ["XX", "XX", "XX", "XX"], .increasesBoost),
        BrickDefinition("Venus", 14, ["XX.", "XX.", "XXX"], collectionWindow: .morning),
        BrickDefinition("Mars", 19, [".XXX", "XXXX", ".XXX"], .floor),
        BrickDefinition("Phobos", 18, ["XX"], .fixed, color: 0x787878, incompatibleNeighbor: "Deimos"),
        BrickDefinition("Deimos", 18, ["X", "X", "X"], .fixed, color: 0x969696, incompatibleNeighbor: "Phobos"),
        BrickDefinition("Ceres", 26, ["X.X", "XXX", ".X."], collectionWindow: .weekend),

        // Jupiter's moons range from peach to reddish brown.
        BrickDefinition("Jupiter", 110, ["XXXX", "XXXX", "XXXX", "XXXX"], .surroundedByMoons),
        BrickDefinition("Io", 28, ["XX", "XX", "X."], color: 0xe9ac6e),
        BrickDefinition("Europa", 29, ["XX", "XX"], color: 0xf6ddbc),
        BrickDefinition("Ganymede", 31, ["XXX", "XXX", "XX."], color: 0xc69269),
        BrickDefinition("Callisto", 30, ["XXX", "XXX"], color: 0x9b7051),

        // Saturn's moons use cream, sand, and gold.
        BrickDefinition("Saturn", 130, ["XXXX", "X..X", "X..X", "XXXX"], .surroundedByMoons),
        BrickDefinition("Mimas", 40, ["X"], color: 0xe7dfb7),
        BrickDefinition("Enceladus", 41, ["X", "X", "X"], color: 0xf4edcf),
        BrickDefinition("Tethys", 42, ["X.X", "XXX"], color: 0xcfc18d),
        BrickDefinition("Dione", 42, ["XX.", "XXX", ".XX"], color: 0xb6a671),
        BrickDefinition("Rhea", 43, ["XXXX", "XXXX"], color: 0xd8c078),
        BrickDefinition("Titan", 45, ["XXXX", "XXXX", "XXX."], color: 0xc39e50),
        BrickDefinition("Iapetus", 42, ["XXXX"], color: 0x8a784b),

        // Uranus's moons use cyan shades, and Neptune's Triton is blue.
        BrickDefinition("Uranus", 150, ["XXXX", "XXXX", "XXXX", "XXXX"], .surroundedByMoons),
        BrickDefinition("Miranda", 56, ["XX.", "XXX", ".XX"], color: 0x7cc9d3),
        BrickDefinition("Ariel", 57, ["XXX", "XXX"], color: 0xb0e7eb),
        BrickDefinition("Umbriel", 57, ["X..X", "XXXX"], color: 0x478791),
        BrickDefinition("Titania", 61, ["XXXX", "XXXX"], color: 0x52b3c7),
        BrickDefinition("Oberon", 60, ["XXXX", "X.XX", "X..."], color: 0x5d9dab),
        BrickDefinition("Neptune", 170, ["XXXX", "XXXX", "XXXX", "XXXX"], .surroundedByMoons),
        BrickDefinition("Triton", 80, ["XXXXX", "X....", "X....", "X....", "X...."], color: 0x7d9be5),
        BrickDefinition("Pluto", 90, ["..XXX", "..X..", "XXX.."], .lockedAfterPlacement),
        BrickDefinition("Charon", 90, ["X..", "XXX"], .perishable, color: 0xc0947c),
        BrickDefinition("Haumea", 110, [".XX", "XX."], .explosive),
        BrickDefinition("Makemake", 125, ["XXX", ".X.", "XXX"], .rare),
        BrickDefinition("Eris", 145, ["XXX", "X.X", "XXX"], .blocksLoading),
        BrickDefinition("Sedna", 160, ["XX", "X."], .reducesBoost, color: 0xc35c54),
    ]
    static let byDestination = Dictionary(uniqueKeysWithValues: bricks.map { ($0.destination, $0) })
    static let verticalPhobos = CargoShape(cells: [CargoCell(x: 0, y: 0), CargoCell(x: 0, y: 1)])

    static func draw<R: RandomNumberGenerator>(from candidates: [BrickDefinition], random: inout R) -> BrickDefinition? {
        let totalWeight = candidates.reduce(0) { $0 + $1.drawWeight }
        guard totalWeight > 0 else { return nil }
        var ticket = Int.random(in: 0..<totalWeight, using: &random)
        for brick in candidates {
            if ticket < brick.drawWeight { return brick }
            ticket -= brick.drawWeight
        }
        return nil
    }
}
