import Foundation

struct Flight: Codable {
    static let boostInterval: TimeInterval = 12 * 60 * 60

    let destination: String
    let origin: SpacePoint
    let departure: String?
    let departureCenter: SpacePoint?
    var startedAt: Date
    var arrivesAt: Date
    var progressAtStart = 0.0
    var speed: Double
    var nextBoost: Date

    func fraction(at date: Date) -> Double {
        let duration = arrivesAt.timeIntervalSince(startedAt)
        guard duration > 0 else { return 1 }
        let fraction = min(1, max(0, date.timeIntervalSince(startedAt) / duration))
        return progressAtStart + (1 - progressAtStart) * fraction
    }

    func origin(relativeTo centers: [String: SpacePoint]) -> SpacePoint {
        guard let departure, let departureCenter, let currentCenter = centers[departure] else { return origin }
        return origin + (currentCenter - departureCenter)
    }

    mutating func boost(at date: Date) {
        progressAtStart = fraction(at: date)
        let remaining = arrivesAt.timeIntervalSince(date)
        startedAt = date
        arrivesAt = date.addingTimeInterval(remaining / 2)
        speed *= 2
        nextBoost = date.addingTimeInterval(Self.boostInterval)
    }
}

struct GameProgress: Codable {
    enum Event: Equatable {
        case boost
        case arrival(newFlag: String?)
    }

    private static let saveKey = "spaceGame.progress.v1"

    private(set) var dockedAt = OrbitCatalog.startingDestination
    private(set) var dockDirection = SpacePoint(0, 1)
    private(set) var visited: Set<String> = [OrbitCatalog.startingDestination]
    private(set) var flags: [String: Date] = [:]
    private(set) var flight: Flight?

    mutating func setCourse(to destination: String, from position: SpacePoint, centers: [String: SpacePoint],
                            surfaceDistance: Double, speed: Double, at date: Date) {
        let departure = flight == nil ? dockedAt : nil
        flight = Flight(destination: destination, origin: position, departure: departure,
                        departureCenter: departure.flatMap { centers[$0] }, startedAt: date,
                        arrivesAt: date.addingTimeInterval(max(1, surfaceDistance / speed * 3_600)),
                        speed: speed, nextBoost: date.addingTimeInterval(Flight.boostInterval))
    }

    mutating func advance(to date: Date, centers: [String: SpacePoint]) -> Event? {
        guard var flight, let center = centers[flight.destination] else { return nil }
        if date >= flight.arrivesAt {
            let difference = flight.origin(relativeTo: centers) - center
            let magnitude = hypot(difference.x, difference.y)
            dockDirection = magnitude > 0 ? difference / magnitude : SpacePoint(0, 1)
            dockedAt = flight.destination
            visited.insert(dockedAt)
            self.flight = nil

            guard flags[dockedAt] == nil else { return .arrival(newFlag: nil) }
            flags[dockedAt] = flight.arrivesAt
            return .arrival(newFlag: dockedAt)
        }
        if date >= flight.nextBoost {
            flight.boost(at: date)
            self.flight = flight
            return .boost
        }
        return nil
    }

    func save(in defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.saveKey)
        }
    }

    static func load(from defaults: UserDefaults = .standard) -> Self {
        if let data = defaults.data(forKey: saveKey),
           let progress = try? JSONDecoder().decode(Self.self, from: data),
           isDestination(progress.dockedAt),
           progress.flight.map({ isDestination($0.destination) }) ?? true {
            return progress
        }

        // Import on-device saves from the earlier offline build, including flights and unranked flags.
        var progress = Self()
        if let visited = defaults.dictionary(forKey: "offline.traveledTo") as? [String: Bool] {
            progress.visited.formUnion(visited.filter { $0.value }.map { canonicalName($0.key) }.filter(isDestination))
        }
        if let flags = defaults.dictionary(forKey: "offline.flags") as? [String: [String: Any]] {
            for (label, record) in flags {
                let flagName = label.components(separatedBy: " Flag").first ?? label
                guard !flagName.isEmpty else { continue }
                let name = canonicalName(flagName)
                let date = Date(timeIntervalSince1970: (record["timestamp"] as? Double ?? 0) / 1_000)
                if isDestination(name) {
                    progress.flags[name] = min(date, progress.flags[name] ?? date)
                }
            }
        }
        if let record = defaults.dictionary(forKey: "offline.position") {
            if let name = record["currentPlanet"] as? String, isDestination(canonicalName(name)) {
                progress.dockedAt = canonicalName(name)
                progress.visited.insert(progress.dockedAt)
            }
            if let name = record["travelingTo"] as? String, isDestination(canonicalName(name)),
               let x = record["positionX"] as? Double, let y = record["positionY"] as? Double,
               let speed = record["velocity"] as? Double, speed.isFinite, speed > 0,
               let timestamp = record["timestamp"] as? Double, let arrival = record["willLandOnPlanetTime"] as? Double,
               timestamp.isFinite, arrival.isFinite, arrival < Double(Int.max), x.isFinite, y.isFinite {
                let start = Date(timeIntervalSince1970: timestamp / 1_000)
                let arrivalDate = Date(timeIntervalSince1970: arrival / 1_000)
                let boost = (record["nextSpeedBoostTime"] as? Double).flatMap { value in
                    value.isFinite && value < Double(Int.max) ? Date(timeIntervalSince1970: value / 1_000) : nil
                }
                progress.flight = Flight(destination: canonicalName(name), origin: SpacePoint(x / 100, y / 100),
                                         departure: nil, departureCenter: nil, startedAt: start,
                                         arrivesAt: arrivalDate, speed: speed,
                                         nextBoost: boost ?? start.addingTimeInterval(Flight.boostInterval))
            }
        }
        return progress
    }

    private static func canonicalName(_ name: String) -> String {
        switch name {
        case "2007", "2007 OR10": return "Gonggong"
        case "Gkúnhòmdímà", "Gǃkúnllʼhòmdímà": return "Gǃkúnǁʼhòmdímà"
        default: return name
        }
    }

    private static func isDestination(_ name: String) -> Bool {
        OrbitCatalog.destinations.contains { $0.name == name }
    }
}
