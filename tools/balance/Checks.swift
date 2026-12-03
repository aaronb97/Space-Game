import Foundation

@main
struct Checks {
    static func main() {
        // 23:59 UTC. Calendar and rolling rules disagree one minute later.
        let launch = Date(timeIntervalSince1970: 86_400 * 20_000 + 86_340)
        let midnight = launch.addingTimeInterval(60)
        let sky = Sky(day: OrbitCatalog.day(containing: launch))
        var daily = GameProgress()
        let point = sky.position(of: daily, at: launch)
        precondition(daily.setCourse(to: "Mars", from: point, centers: sky.centers, orbitalMotion: sky.motion, at: launch))
        var rolling = daily
        precondition(daily.claimBoost(at: launch, cooldown: nil) == nil)
        precondition(daily.claimBoost(at: midnight, cooldown: nil) == 1)
        precondition(daily.claimBoost(at: midnight, cooldown: nil) == nil)
        precondition(rolling.claimBoost(at: launch) == nil)
        precondition(rolling.claimBoost(at: midnight) == nil)
        let ready = launch.addingTimeInterval(8 * 3600)
        precondition(rolling.claimBoost(at: ready.addingTimeInterval(-1)) == nil)
        let originalETA = rolling.flight!.arrivesAt
        precondition(rolling.claimBoost(at: ready) == 1)
        precondition(abs(rolling.flight!.arrivesAt.timeIntervalSince(ready) - originalETA.timeIntervalSince(ready) / 2) < 0.001)
        precondition(rolling.claimBoost(at: ready) == nil)
        precondition(rolling.claimBoost(at: ready.addingTimeInterval(8 * 3600)) == 1)
        precondition(rolling.claimBoost(at: rolling.flight!.arrivesAt) == nil)
        let reroute = ready.addingTimeInterval(16 * 3600)
        precondition(rolling.canBoost(at: reroute))
        precondition(rolling.setCourse(to: "Mercury", from: sky.position(of: rolling, at: reroute),
                                       centers: sky.centers, orbitalMotion: sky.motion, at: reroute))
        precondition(rolling.flight?.boostAvailableAt == reroute.addingTimeInterval(8 * 3600))
        precondition(!rolling.canBoost(at: reroute))
        checkBoostReminders()

        var clock = FreightClock(.hours(12))
        let period = clock.period(at: launch)
        var cargoGame = GameProgress()
        let reachable: Set<String> = ["Earth", "The Moon"]
        var random = SeededRandom(state: 1)
        precondition(!cargoGame.canCollect(at: launch, period: period))
        precondition(cargoGame.setCourse(to: "The Moon", from: point, centers: sky.centers, orbitalMotion: sky.motion, at: launch))
        var calendarGame = cargoGame
        precondition(calendarGame.drawOffer(at: launch, reachable: reachable, from: point, centers: sky.centers, random: &random))
        let dailyOffer = calendarGame.availableCargoOffer(at: launch)!
        precondition(calendarGame.skipOffer(id: dailyOffer.id, at: launch))
        precondition(!calendarGame.canCollect(at: launch))
        precondition(calendarGame.canCollect(at: midnight))
        precondition(!calendarGame.canCollect(at: calendarGame.flight!.arrivesAt))
        precondition(cargoGame.drawOffer(at: launch, period: period, reachable: reachable, from: point, centers: sky.centers, random: &random))
        let offer = cargoGame.availableCargoOffer(at: launch, period: period)!
        precondition(offer.destination == "The Moon" && offer.payout == 10)
        let placement = cargoGame.bay.firstPlacement(of: BrickCatalog.byDestination[offer.destination]!)!
        guard case .loaded(let brickID)? = cargoGame.loadBrick(offerID: offer.id, rotation: placement.rotation,
                                                               anchor: placement.anchor, at: launch, period: period,
                                                               random: &random) else {
            preconditionFailure("Expected the Moon brick to load successfully")
        }
        precondition(cargoGame.cargo.last?.id == brickID)
        clock.startWindow(at: launch)
        precondition(!cargoGame.canCollect(at: midnight, period: clock.period(at: midnight)))
        let landed = cargoGame.flight!.arrivesAt
        precondition(cargoGame.advance(to: landed, centers: sky.centers))
        precondition(cargoGame.deliverBrick(id: brickID, at: landed) == 10)
        precondition(cargoGame.purchase(.radar, expectedLevel: 0) && cargoGame.balance == 0)
        let dock = sky.position(of: cargoGame, at: landed)
        precondition(cargoGame.setCourse(to: "Earth", from: dock, centers: sky.centers, orbitalMotion: sky.motion, at: landed))
        precondition(!cargoGame.canCollect(at: landed, period: clock.period(at: landed)))
        precondition(cargoGame.claimBoost(at: landed) == nil)
        let next = launch.addingTimeInterval(12 * 3600)
        precondition(clock.period(at: next.addingTimeInterval(-1)) == period)
        precondition(cargoGame.canCollect(at: next, period: clock.period(at: next)))
        let nextPeriod = clock.period(at: next)
        clock.startWindow(at: next)
        let afterAbsence = next.addingTimeInterval(72 * 3600)
        precondition(clock.period(at: afterAbsence) == nextPeriod + 1)
        precondition(clock.period(at: afterAbsence) == nextPeriod + 1)

        var calendar = FreightClock(.daily)
        precondition(calendar.period(at: midnight) == calendar.period(at: launch) + 1)
        print("Passed rolling cooldown, boost reminder, exact ETA, launch, cargo, payout, purchase and missed-window checks.")
    }

    static func checkBoostReminders() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!

        func local(_ day: Int, _ hour: Int, month: Int = 1) -> Date {
            calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour))!
        }

        func flight(startingAt date: Date, hours: Double) -> GameProgress {
            var game = GameProgress()
            let distance = OrbitCatalog.byName["Mars"]!.radius + game.departureSpeed * hours
            precondition(game.setCourse(to: "Mars", from: .zero, centers: ["Mars": SpacePoint(distance, 0, 0)],
                                        orbitalMotion: [:], at: date))
            return game
        }

        let daytime = flight(startingAt: local(2, 13), hours: 30)
        precondition(daytime.nextBoostReminder(after: local(2, 13), calendar: calendar) == local(2, 21))
        precondition(daytime.nextBoostReminder(after: local(2, 15), calendar: calendar) == local(2, 21))
        precondition(daytime.nextBoostReminder(after: local(2, 21), calendar: calendar) == nil)
        let morning = flight(startingAt: local(2, 0), hours: 30)
        precondition(morning.nextBoostReminder(after: local(2, 0), calendar: calendar) == local(2, 8))

        var late = flight(startingAt: local(2, 14), hours: 30)
        precondition(late.nextBoostReminder(after: local(2, 14), calendar: calendar) == local(3, 8))
        precondition(late.canBoost(at: local(2, 22)))
        precondition(late.nextBoostReminder(after: local(3, 7), calendar: calendar) == local(3, 8))
        precondition(late.claimBoost(at: local(3, 7)) == 1)
        precondition(late.nextBoostReminder(after: local(3, 7), calendar: calendar) == nil)

        let overnight = local(2, 20)
        for hours: Double in [6, 8, 11, 12] {
            precondition(flight(startingAt: overnight, hours: hours)
                .nextBoostReminder(after: overnight, calendar: calendar) == nil)
        }
        precondition(flight(startingAt: overnight, hours: 13)
            .nextBoostReminder(after: overnight, calendar: calendar) == local(3, 8))
        let daylightSaving = local(7, 20, month: 3)
        precondition(flight(startingAt: daylightSaving, hours: 20)
            .nextBoostReminder(after: daylightSaving, calendar: calendar) == local(8, 8, month: 3))
    }
}
