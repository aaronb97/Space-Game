import Foundation

// SplitMix64. Keep attendance independent of offers and give each visit its own
// offer stream, so extra rerolls in one variant do not reseed later visits.
struct SeededRandom: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9e3779b97f4a7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58476d1ce4e5b9
        z = (z ^ (z >> 27)) &* 0x94d049bb133111eb
        return z ^ (z >> 31)
    }
}

enum Interval: Decodable {
    case daily, hours(Double)

    init(from decoder: Decoder) throws {
        let value = try decoder.singleValueContainer()
        if (try? value.decode(String.self)) == "daily" {
            self = .daily
        } else {
            let hours = try value.decode(Double.self)
            guard hours > 0 else {
                throw DecodingError.dataCorruptedError(in: value, debugDescription: "Intervals must be positive.")
            }
            self = .hours(hours)
        }
    }

    var seconds: Double? {
        if case .hours(let hours) = self { return hours * 3600 }
        return nil
    }

    var label: String {
        guard case .hours(let hours) = self else { return "daily" }
        let number = String(hours)
        return (number.hasSuffix(".0") ? String(number.dropLast(2)) : number) + "h"
    }
}

struct Profile: Decodable {
    let name: String
    let hours: [Int]
    let jitterMinutes: Int
    let missChance: Double

    func visits(start: Date, days: Int, seed: UInt64) -> [Date] {
        var random = SeededRandom(state: seed)
        var visits = [Date]()
        for day in 0..<days {
            for hour in hours {
                let jitter = Int.random(in: -jitterMinutes...jitterMinutes, using: &random)
                if Double.random(in: 0..<1, using: &random) < missChance { continue }
                let minutes = day * 1440 + hour * 60 + jitter
                visits.append(start.addingTimeInterval(Double(minutes * 60)))
            }
        }
        return visits.sorted()
    }
}

enum RoutePolicy: String, Decodable { case explore, shuttle }

struct Experiment: Decodable {
    let boostIntervals, brickIntervals: [Interval]
    let engineScale, boostBonusScale: Double
    let startDates: [String]
    let days, trialsPerStart: Int
    let seed: UInt64
    let profiles: [Profile]
    let routePolicy: RoutePolicy
    let purchaseOrder: [ShipUpgrade]
}

// A pending offer lives for one interval after opening. Loading or skipping
// starts a full new wait. A trip change never grants another brick.
struct FreightClock {
    let interval: Interval
    private var sequence = 0
    private var expires: Date?

    init(_ interval: Interval) { self.interval = interval }

    mutating func period(at now: Date) -> Int {
        guard interval.seconds != nil else { return OrbitCatalog.day(containing: now) }
        if let expires, now >= expires {
            sequence += 1
            self.expires = nil
        }
        return sequence
    }

    mutating func startWindow(at now: Date) {
        expires = interval.seconds.map { now.addingTimeInterval($0) }
    }
}

struct Sky {
    let centers, motion: [String: SpacePoint]

    init(day: Int) {
        centers = OrbitCatalog.positions(on: day)
        motion = OrbitCatalog.orbitalMotion(on: day)
    }

    func position(of game: GameProgress, at now: Date) -> SpacePoint {
        guard let flight = game.flight else {
            let body = OrbitCatalog.byName[game.dockedAt]!
            return centers[body.name]! + game.dockDirection * body.radius
        }
        let origin = flight.origin(relativeTo: centers)
        let body = OrbitCatalog.byName[flight.destination]!
        let approach = centers[body.name]! - origin
        let length = approach.length
        guard length > 0 else { return origin }
        return origin + approach * (max(0, length - body.radius) / length * flight.fraction(at: now))
    }
}

struct Outcome {
    var visits = 0, idle = 0, offers = 0, noFit = 0, loaded = 0, delivered = 0, boosts = 0
    var gross = 0, purchases = 0
    var firstCrossingHours: Double?
}

struct Campaign {
    let config: Experiment
    let boost: Interval
    var freight: FreightClock
    var game = GameProgress()
    var outcome = Outcome()
    private var firstCrossingLaunch: Date?

    init(config: Experiment, boost: Interval, brick: Interval) {
        self.config = config
        self.boost = boost
        freight = FreightClock(brick)
    }

    // Prioritize the largest payable cargo manifest, then an unvisited dock,
    // then the shortest ETA. Stable catalog order breaks exact ties.
    func nextDock(from point: SpacePoint, reachable: Set<String>, sky: Sky) -> String? {
        var payouts = [String: Int]()
        for brick in game.cargo { payouts[brick.destination, default: 0] += brick.payout }
        var best: (name: String, score: (Int, Int, Double))?
        for body in OrbitCatalog.destinations where reachable.contains(body.name) {
            if config.routePolicy == .shuttle && !["Earth", "The Moon"].contains(body.name) { continue }
            guard let course = game.previewCourse(to: body.name, from: point, centers: sky.centers,
                                                  orbitalMotion: sky.motion, engineScale: config.engineScale) else { continue }
            let score = (payouts[body.name, default: 0], game.visited.contains(body.name) ? 0 : 1, -course.duration)
            if best == nil || score > best!.score { best = (body.name, score) }
        }
        return best?.name
    }

    mutating func arrive(by now: Date, sky: Sky) {
        guard let arrival = game.flight?.arrivesAt, game.advance(to: now, centers: sky.centers) else { return }
        if let launch = firstCrossingLaunch {
            outcome.firstCrossingHours = arrival.timeIntervalSince(launch) / 3600
            firstCrossingLaunch = nil
        }
    }

    mutating func unloadAndBuy(at now: Date) {
        for brick in game.cargo {
            if let payout = game.deliverBrick(id: brick.id, at: now) {
                outcome.gross += payout
                outcome.delivered += 1
            }
        }
        while outcome.purchases < config.purchaseOrder.count {
            let upgrade = config.purchaseOrder[outcome.purchases]
            guard game.purchase(upgrade, expectedLevel: game.level(upgrade)) else { break }
            outcome.purchases += 1
        }
    }

    mutating func collect(at now: Date, period: Int, reachable: Set<String>, point: SpacePoint,
                          sky: Sky, random: inout SeededRandom) -> Bool {
        guard game.canCollect(at: now, period: period) else { return false }
        let firstDraw = game.offer(on: period) == nil
        if game.drawOffer(at: now, period: period, reachable: reachable, from: point, centers: sky.centers,
                          engineScale: config.engineScale, random: &random), firstDraw {
            freight.startWindow(at: now)
        }
        guard var offer = game.availableCargoOffer(at: now, period: period) else { return false }
        outcome.offers += 1
        let bay = game.bay
        while true {
            let brick = BrickCatalog.byDestination[offer.destination]!
            if let placement = bay.firstPlacement(of: brick),
               let result = game.loadBrick(offerID: offer.id, rotation: placement.rotation, anchor: placement.anchor,
                                           at: now, period: period, random: &random) {
                if case .loaded = result { outcome.loaded += 1 }
                freight.startWindow(at: now)
                return true
            }
            guard game.rerollOffer(id: offer.id, at: now, period: period, reachable: reachable, random: &random),
                  let next = game.availableCargoOffer(at: now, period: period) else {
                outcome.noFit += 1
                if game.skipOffer(id: offer.id, at: now, period: period) { freight.startWindow(at: now) }
                return false
            }
            offer = next
        }
    }

    mutating func visit(at now: Date, sky: Sky, seed: UInt64) {
        outcome.visits += 1
        let period = freight.period(at: now)
        arrive(by: now, sky: sky)
        game.observeCargoDay(period)
        game.expireCargo(at: now)
        let point = sky.position(of: game, at: now)
        var active = false
        if game.flight == nil {
            let before = (outcome.delivered, outcome.purchases)
            unloadAndBuy(at: now)
            active = before != (outcome.delivered, outcome.purchases)
        }
        let reachable = Radar.reachable(level: game.level(.radar), from: point, system: game.departureSystem,
                                        centers: sky.centers)
        if game.flight == nil, let dock = nextDock(from: point, reachable: reachable, sky: sky) {
            let crossing = OrbitCatalog.byName[dock]!.system != game.departureSystem
            if game.setCourse(to: dock, from: point, centers: sky.centers, orbitalMotion: sky.motion,
                              at: now, engineScale: config.engineScale) {
                if crossing && outcome.firstCrossingHours == nil { firstCrossingLaunch = now }
                active = true
            }
        }
        if game.claimBoost(at: now, cooldown: boost.seconds, bonusScale: config.boostBonusScale) != nil {
            outcome.boosts += 1
            active = true
        }
        var random = SeededRandom(state: seed)
        let claimed = collect(at: now, period: period, reachable: reachable, point: point, sky: sky, random: &random)
        if !claimed && !active { outcome.idle += 1 }
    }
}
