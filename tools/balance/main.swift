import Foundation

struct InputError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

func run(_ config: Experiment) throws {
    guard TimeZone.autoupdatingCurrent.secondsFromGMT() == 0 else { throw InputError("Run with TZ=UTC.") }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "yyyy-MM-dd"
    guard config.days > 0, config.trialsPerStart > 0, config.engineScale > 0, config.boostBonusScale > 0,
          !config.startDates.isEmpty, !config.profiles.isEmpty, !config.boostIntervals.isEmpty,
          !config.brickIntervals.isEmpty else { throw InputError("Supply positive scales, days and trial count, and nonempty comparison lists.") }
    for profile in config.profiles {
        guard !profile.name.isEmpty, profile.name.rangeOfCharacter(from: CharacterSet(charactersIn: ",\"\r\n")) == nil,
              !profile.hours.isEmpty, Set(profile.hours).count == profile.hours.count,
              profile.jitterMinutes >= 0, (0...1).contains(profile.missChance),
              profile.hours.allSatisfy({ (0..<24).contains($0) && profile.jitterMinutes <= $0 * 60
                  && profile.jitterMinutes < (24 - $0) * 60 }) else {
            throw InputError("Invalid profile '\(profile.name)'. Use distinct local hours, same-day jitter and missChance in 0...1.")
        }
    }
    guard Set(config.profiles.map(\.name)).count == config.profiles.count else { throw InputError("Give each profile a distinct name.") }
    for upgrade in ShipUpgrade.allCases where config.purchaseOrder.filter({ $0 == upgrade }).count > upgrade.maxLevel {
        throw InputError("Purchase order exceeds the level cap for \(upgrade.rawValue).")
    }

    print("profile,boost,brick,start,trial,visits,idle,offers,no_fit,loaded,delivered,boosts,gross,purchases,docks,first_crossing_h")
    for (index, dateText) in config.startDates.enumerated() {
        guard let start = formatter.date(from: dateText), formatter.string(from: start) == dateText else {
            throw InputError("Invalid start date '\(dateText)'. Expected YYYY-MM-DD.")
        }
        let startDay = OrbitCatalog.day(containing: start)
        let skies = (0...config.days).map { Sky(day: startDay + $0) }
        let cutoff = start.addingTimeInterval(Double(config.days) * 86400)
        for trial in 0..<config.trialsPerStart {
            var streams = SeededRandom(state: config.seed &+ (UInt64(index) << 32) &+ UInt64(trial))
            let attendanceSeed = streams.next()
            let offerSeed = streams.next()
            for profile in config.profiles {
                let visits = profile.visits(start: start, days: config.days, seed: attendanceSeed)
                for boost in config.boostIntervals {
                    for brick in config.brickIntervals {
                        var campaign = Campaign(config: config, boost: boost, brick: brick)
                        var offers = SeededRandom(state: offerSeed)
                        for now in visits {
                            let sky = skies[OrbitCatalog.day(containing: now) - startDay]
                            campaign.visit(at: now, sky: sky, seed: offers.next())
                        }
                        // Offline flight completes at its ETA. Sales require an attended session.
                        campaign.arrive(by: cutoff, sky: skies[config.days])
                        let o = campaign.outcome
                        let counts = [trial, o.visits, o.idle, o.offers, o.noFit, o.loaded, o.delivered, o.boosts,
                                      o.gross, o.purchases, campaign.game.visited.count].map(String.init)
                        let crossing = o.firstCrossingHours.map { String($0) } ?? ""
                        print(([profile.name, boost.label, brick.label, dateText] + counts + [crossing]).joined(separator: ","))
                    }
                }
            }
        }
    }
}

do {
    let data = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]))
    try run(JSONDecoder().decode(Experiment.self, from: data))
} catch {
    FileHandle.standardError.write(Data("Simulation failed: \(error)\n".utf8))
    exit(1)
}
