import Foundation

@main
struct Checks {
  static func main() throws {
    try checkFlightPositions()
    try checkRelativisticFlights()
    checkLocalFlightPositions()
    checkOrbitTrails()
    checkClosestMapContact()
    checkRadarSceneContacts()
    try checkDeliveryWindows()
    // 23:59 UTC. Calendar and rolling rules disagree one minute later.
    let launch = Date(timeIntervalSince1970: 86_400 * 20_000 + 86_340)
    let midnight = launch.addingTimeInterval(60)
    let sky = Sky(at: launch)
    var daily = GameProgress()
    let point = sky.position(of: daily, at: launch)
    precondition(
      daily.setCourse(
        to: "Mars", from: point, centers: sky.centers, orbitalMotion: sky.motion, at: launch))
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
    precondition(
      abs(
        rolling.flight!.arrivesAt.timeIntervalSince(ready) - originalETA.timeIntervalSince(ready)
          / 2) < 0.001)
    precondition(rolling.claimBoost(at: ready) == nil)
    let secondBoost = ready.addingTimeInterval(Flight.boostCooldown)
    precondition(rolling.claimBoost(at: secondBoost) == 1)
    precondition(rolling.claimBoost(at: rolling.flight!.arrivesAt) == nil)
    let nextBoost = secondBoost.addingTimeInterval(Flight.boostCooldown)
    let reroute = nextBoost.addingTimeInterval(-3600)
    let turnSky = Sky(at: rolling.universeDate(at: reroute))
    precondition(
      rolling.setCourse(
        to: "Mercury", from: turnSky.position(of: rolling, at: reroute),
        centers: turnSky.centers, orbitalMotion: turnSky.motion, at: reroute))
    precondition(rolling.flight?.boostAvailableAt == nextBoost)
    precondition(!rolling.canBoost(at: reroute))
    let savedReroute = try JSONEncoder().encode(rolling)
    rolling = try JSONDecoder().decode(GameProgress.self, from: savedReroute)
    precondition(rolling.flight?.boostAvailableAt == nextBoost)
    precondition(rolling.canBoost(at: nextBoost))

    let readyReroute = nextBoost.addingTimeInterval(3600)
    let laterSky = Sky(at: rolling.universeDate(at: readyReroute))
    precondition(rolling.canBoost(at: readyReroute))
    precondition(
      rolling.setCourse(
        to: "Venus", from: laterSky.position(of: rolling, at: readyReroute),
        centers: laterSky.centers, orbitalMotion: laterSky.motion, at: readyReroute))
    precondition(rolling.claimBoost(at: readyReroute) == 1)
    precondition(
      rolling.flight?.boostAvailableAt == readyReroute.addingTimeInterval(Flight.boostCooldown))
    checkBoostReminders()

    var clock = FreightClock(.hours(12))
    let period = clock.period(at: launch)
    var cargoGame = GameProgress()
    let reachable: Set<String> = ["Earth", "The Moon"]
    var random = SeededRandom(state: 1)
    precondition(!cargoGame.canCollect(at: launch, period: period))
    precondition(
      cargoGame.setCourse(
        to: "The Moon", from: point, centers: sky.centers, orbitalMotion: sky.motion, at: launch))
    var calendarGame = cargoGame
    precondition(
      calendarGame.drawOffer(
        at: launch, reachable: reachable, from: point, centers: sky.centers, random: &random))
    let dailyOffer = calendarGame.availableCargoOffer(at: launch)!
    precondition(calendarGame.skipOffer(id: dailyOffer.id, at: launch))
    precondition(!calendarGame.canCollect(at: launch))
    precondition(calendarGame.canCollect(at: midnight))
    precondition(!calendarGame.canCollect(at: calendarGame.flight!.arrivesAt))
    precondition(
      cargoGame.drawOffer(
        at: launch, period: period, reachable: reachable, from: point, centers: sky.centers,
        random: &random))
    let offer = cargoGame.availableCargoOffer(at: launch, period: period)!
    precondition(offer.destination == "The Moon" && offer.payout == 10)
    let placement = cargoGame.bay.firstPlacement(
      of: BrickCatalog.byDestination[offer.destination]!)!
    guard
      case .loaded(let brickID)? = cargoGame.loadBrick(
        offerID: offer.id, rotation: placement.rotation,
        anchor: placement.anchor, at: launch, period: period,
        random: &random)
    else {
      preconditionFailure("Expected the Moon brick to load successfully")
    }
    precondition(cargoGame.cargo.last?.id == brickID)
    clock.startWindow(at: launch)
    precondition(!cargoGame.canCollect(at: midnight, period: clock.period(at: midnight)))
    let landed = cargoGame.flight!.arrivesAt
    precondition(cargoGame.advance(to: landed))
    precondition(cargoGame.deliverBrick(id: brickID, at: landed) == 10)
    precondition(cargoGame.purchase(.radar, expectedLevel: 0) && cargoGame.balance == 0)
    let dock = sky.position(of: cargoGame, at: landed)
    precondition(
      cargoGame.setCourse(
        to: "Earth", from: dock, centers: sky.centers, orbitalMotion: sky.motion, at: landed))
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
    print(
      "Passed orbit, relativistic flight, clock, radar, save compatibility, boost, cargo and progression checks."
    )
  }

  static func checkDeliveryWindows() throws {
    let calendar = Calendar(identifier: .gregorian)
    func local(_ day: Int, _ hour: Int) -> Date {
      calendar.date(from: DateComponents(year: 2026, month: 1, day: day, hour: hour))!
    }

    let launch = local(2, 13)  // Friday afternoon, outside both delivery windows.
    let windows = [
      (destination: "Venus", opens: local(3, 6), closes: local(3, 12)),
      (destination: "Ceres", opens: local(3, 0), closes: local(5, 0)),
    ]
    let save = """
      {"dockedAt":"Earth","dockDirection":[0,1,0],"visited":["Earth"],"balance":15,
       "cargo":[],"upgrades":[],"deliveries":{}}
      """
    var startingGame = try JSONDecoder().decode(GameProgress.self, from: Data(save.utf8))
    precondition(startingGame.purchase(.rerolls, expectedLevel: 0))

    var random = SeededRandom(state: 1)
    for (destination, opens, closes) in windows {
      let definition = BrickCatalog.byDestination[destination]!
      var game = startingGame
      let distance = OrbitCatalog.byName[destination]!.radius + game.departureSpeed
      let centers = [
        destination: SpacePoint(distance, 0, 0), "The Moon": SpacePoint(0, distance, 0),
      ]
      precondition(
        game.setCourse(
          to: destination, from: .zero, centers: centers, orbitalMotion: [:], at: launch))

      var rerollGame = game
      precondition(
        game.drawOffer(
          at: launch, reachable: [destination], from: .zero, centers: centers, random: &random),
        "Expected a direct offer for \(destination) outside its delivery window")
      let offer = game.availableCargoOffer(at: launch)!
      precondition(offer.destination == destination)
      precondition(
        !game.drawOffer(
          at: launch, reachable: ["The Moon"], from: .zero, centers: centers, random: &random))
      precondition(game.availableCargoOffer(at: launch)?.id == offer.id)

      precondition(
        rerollGame.drawOffer(
          at: launch, reachable: ["The Moon"], from: .zero, centers: centers, random: &random))
      let firstOffer = rerollGame.availableCargoOffer(at: launch)!
      precondition(
        rerollGame.rerollOffer(
          id: firstOffer.id, at: launch, reachable: [destination], random: &random))
      precondition(rerollGame.availableCargoOffer(at: launch)?.destination == destination)

      let placement = game.bay.firstPlacement(of: definition)!
      guard
        case .loaded(let id)? = game.loadBrick(
          offerID: offer.id, rotation: placement.rotation, anchor: placement.anchor,
          at: launch, random: &random)
      else {
        preconditionFailure("Expected to load \(destination) outside its delivery window")
      }

      precondition(game.advance(to: game.flight!.arrivesAt))
      precondition(game.deliverBrick(id: id, at: opens.addingTimeInterval(-1)) == nil)
      precondition(game.balance == 0 && game.cargo.first?.id == id)
      precondition(game.deliverableCargoIDs(at: closes.addingTimeInterval(-1)) == [id])
      precondition(game.deliverableCargoIDs(at: closes).isEmpty)
      precondition(game.deliverBrick(id: id, at: opens) == offer.payout)
      precondition(game.balance == offer.payout && game.cargo.isEmpty)
    }
  }

  static func checkOrbitTrails() {
    let date = Date(timeIntervalSince1970: 20_000 * 86_400)
    let centers = OrbitCatalog.positions(at: date)
    let trails = OrbitCatalog.trails(at: date, centers: centers, contacts: Set(centers.keys))
    let fractions = OrbitCatalog.Trail.sampleFractions
    precondition(fractions.first == 0 && fractions.last == 1 && fractions.count <= 97)
    precondition(zip(fractions, fractions.dropFirst()).allSatisfy { $1 > $0 })
    for trail in trails {
      precondition(trail.points.count == fractions.count)
      precondition(trail.points[0].vector == centers[trail.destination.name]!.vector)
      precondition((trail.points[1] - trail.points[0]).length < 4 * trail.destination.radius)
    }

    // Compare the polyline to Miranda's actual orbit from a camera one radius from its center.
    let trail = trails.first { $0.destination.name == "Miranda" }!
    let head = trail.points[0]
    let eye = head + SpacePoint(0, 0, trail.destination.radius)
    let quarterOrbit = 1.4135 * 86_400 / 4
    func reference(at fraction: Double) -> SpacePoint {
      let past = OrbitCatalog.positions(at: date.addingTimeInterval(-fraction * quarterOrbit))
      return centers["Uranus"]! + (past["Miranda"]! - past["Uranus"]!)
    }

    precondition((trail.points.last! - reference(at: 1)).length < 0.001)
    let oldMidpoint = (head + reference(at: 1.0 / 64)) / 2
    let oldError = (oldMidpoint - eye).angle(to: reference(at: 0.5 / 64) - eye)!
    for index in 1..<fractions.count where fractions[index - 1] < 1.0 / 64 {
      let midpoint = (trail.points[index - 1] + trail.points[index]) / 2
      let actual = reference(at: (fractions[index - 1] + fractions[index]) / 2)
      precondition((midpoint - eye).angle(to: actual - eye)! < oldError / 5)
    }
  }

  static func checkClosestMapContact() {
    let localCenters = [
      "Earth": SpacePoint(8_000, 0, 0),
      "The Moon": SpacePoint(-4_000, 0, 0),
    ]
    let local = Radar.closestMapContact(
      reachable: ["Earth", "The Moon"], from: .zero, centers: localCenters)
    precondition(local?.name == "Earth" && local?.unidentifiedOpacity == nil)
    let docked = Radar.closestMapContact(
      reachable: ["Earth", "The Moon"], from: SpacePoint(-4_000 + 1_737.4, 0, 0),
      centers: localCenters)
    precondition(docked?.name == "The Moon" && docked?.unidentifiedOpacity == nil)

    let distantCenters = [
      "Phobos": SpacePoint(AU, 0, 0),
      "Mars": SpacePoint(2 * AU, 0, 0),
      "Pluto": SpacePoint(3 * AU, 0, 0),
      "The Sun": SpacePoint(4 * AU, 0, 0),
    ]
    let distant = Radar.closestMapContact(
      reachable: ["The Sun"], from: .zero, centers: distantCenters)
    precondition(distant?.name == "Mars" && distant?.unidentifiedOpacity == 0.5)
    precondition(
      Radar.closestMapContact(reachable: [], from: .zero, centers: [:]) == nil)
  }

  static func checkRadarSceneContacts() {
    let ship = SpacePoint(1_000, 0, 0)
    let range = Radar.ranges[0]
    let nextRange = Radar.ranges[1]
    let span = nextRange - range
    let surfaceDistances: [String: Double] = [
      "Earth": range, "Mercury": range + 1, "Venus": range + 0.2 * span,
      "Mars": range + 0.5 * span, "Pluto": range + 0.98 * span, "Jupiter": nextRange,
      "Ceres": nextRange + 1, "Phobos": range + 0.5 * span, "The Sun": 2 * nextRange,
    ]
    let centers = Dictionary(
      uniqueKeysWithValues: surfaceDistances.map { name, distance in
        (name, ship + SpacePoint(distance + OrbitCatalog.byName[name]!.radius, 0, 0))
      })
    let reachable = Radar.reachable(level: 0, from: ship, system: "Earth", centers: centers)
    let contacts = Radar.sceneContacts(level: 0, reachable: reachable, from: ship, centers: centers)
    precondition(contacts.identified == ["Earth", "The Sun"])
    let expected: [String: Double] = [
      "Mercury": 1 - 0.95 / span, "Venus": 0.81, "Mars": 0.525, "Pluto": 0.069, "Jupiter": 0.05,
    ]
    precondition(Set(contacts.unidentified.keys) == Set(expected.keys))
    for (name, opacity) in expected {
      precondition(abs(contacts.unidentified[name]! - opacity) < 1e-9)
    }

    for (distance, withinNextRange) in [(2 * AU, true), (2.5 * AU, false)] {
      let centers = ["Mars": SpacePoint(distance, 0, 0)]
      let reachable = Radar.reachable(level: 1, from: .zero, system: "Earth", centers: centers)
      precondition(reachable.contains("Mars"))
      let contacts = Radar.sceneContacts(
        level: 1, reachable: reachable, from: .zero, centers: centers)
      precondition(contacts.identified.isEmpty)
      precondition((contacts.unidentified["Mars"] != nil) == withinNextRange)
    }

    let maxLevel = ShipUpgrade.radar.maxLevel
    let distantCenters = [
      "Earth": SpacePoint.zero, "Sedna": SpacePoint(Radar.ranges[maxLevel] + AU, 0, 0),
    ]
    let maxReachable = Radar.reachable(
      level: maxLevel, from: .zero, system: "Earth", centers: distantCenters)
    let maxContacts = Radar.sceneContacts(
      level: maxLevel, reachable: maxReachable, from: .zero, centers: distantCenters)
    precondition(maxContacts.identified == ["Earth"] && maxContacts.unidentified.isEmpty)
  }

  static func checkFlightPositions() throws {
    let midnight = Date(timeIntervalSince1970: 20_000 * 86_400)
    let frame = 1.0 / 60
    let before = OrbitCatalog.positions(at: midnight.addingTimeInterval(-frame))
    let after = OrbitCatalog.positions(at: midnight)
    for name in ["Earth", "The Moon", "Phobos"] {
      let step = (after[name]! - before[name]!).length
      precondition((1...50).contains(step / frame), "Expected orbital motion within one frame")
    }

    // A daily-map save with two-coordinate points and a flight already underway.
    let save = """
      {"dockedAt":"Earth","dockDirection":[0,1],"visited":["Earth"],"balance":42,
       "cargo":[],"upgrades":[],"deliveries":{},
       "flight":{"destination":"Mars","origin":[100,20],"departure":"Earth",
                 "departureCenter":[0,20],"startedAt":0,"arrivesAt":1000,"progressAtStart":0,
                 "speed":50000,"departureSystem":"Earth"}}
      """
    var game = try JSONDecoder().decode(GameProgress.self, from: Data(save.utf8))
    let flight = game.flight!
    let start = Date(timeIntervalSinceReferenceDate: 0)
    let quarter = start.addingTimeInterval(250)
    let radius = OrbitCatalog.byName["Mars"]!.radius
    var centers = ["Earth": SpacePoint(0, 20, 0), "Mars": SpacePoint(1100 + radius, 20, 0)]
    func position(_ seconds: Double) -> SpacePoint {
      flight.mapLocation(at: start.addingTimeInterval(seconds), centers: centers)!.position
    }

    precondition(game.balance == 42 && flight.arrivesAt == start.addingTimeInterval(1000))
    precondition(position(0).vector == flight.origin.vector)
    centers["Earth"] = SpacePoint(80, 20, 0)
    precondition(position(0).vector.x == 180)
    precondition(position(250).vector.x == 410)
    precondition(position(500).vector.x == 640)
    precondition(position(750).vector.x == 870)
    centers["Mars"] = SpacePoint(1180 + radius, 20, 0)
    precondition(position(250).vector.x == 430)
    precondition(position(1000).vector.x == 1180)

    let defaults = UserDefaults(suiteName: "spaceGame.tests.\(UUID())")!
    #if DEBUG
      let key = "spaceGame.brickDelivery.dev.v2"
    #else
      let key = "spaceGame.brickDelivery.v2"
    #endif
    defer { defaults.removeObject(forKey: key) }
    defaults.set(Data(save.utf8), forKey: key)
    let migrated = GameProgress.load(from: defaults, at: quarter)
    let realCenters = OrbitCatalog.positions(at: quarter)
    let oldPose = flight.mapLocation(at: quarter, centers: realCenters)!
    precondition(
      migrated.flight!.mapLocation(at: quarter, centers: realCenters)!.position.vector
        == oldPose.position.vector)
    precondition(migrated.flight!.arrivesAt == flight.arrivesAt)
    precondition(migrated.flight!.boostAvailableAt == flight.boostAvailableAt)
    precondition(migrated.universeLead(at: quarter) == 0)
    let later = quarter.addingTimeInterval(100)
    let reloaded = GameProgress.load(from: defaults, at: later)
    precondition(reloaded.universeLead(at: later) == migrated.universeLead(at: later))
    precondition(reloaded.universeLead(at: later) > 0)

    // The previous straight-coast build saved the boost position and reset its timer.
    let boostedSave = save.replacingOccurrences(
      of: #""destination":"Mars""#,
      with:
        #""coast":{"origin":[450,30,0],"startedAt":0,"physicalSpeed":100000,"leadAtArrival":2},"destination":"Mars""#
    )
    defaults.set(Data(boostedSave.utf8), forKey: key)
    let restoredBoost = GameProgress.load(from: defaults, at: quarter)
    let restoredLeg = restoredBoost.flight!
    precondition(restoredLeg.origin.vector == SpacePoint(450, 30, 0).vector)
    precondition(restoredLeg.departureCenter == nil && restoredLeg.arrivesAt == flight.arrivesAt)
    precondition(restoredBoost.universeLead(at: quarter) == 0.5)

    centers["Mercury"] = SpacePoint(100_000, 50_000, 25)
    let turn = position(250)
    precondition(
      game.setCourse(to: "Mercury", from: turn, centers: centers, orbitalMotion: [:], at: quarter))
    let rerouted = game.flight!
    precondition(
      rerouted.mapLocation(at: quarter, centers: centers)!.position.vector == turn.vector)
    let during = quarter.addingTimeInterval(rerouted.arrivesAt.timeIntervalSince(quarter) / 4)
    let inSpace = rerouted.mapLocation(at: during, centers: centers)!.position
    centers["Earth"] = .zero
    let restored = try JSONDecoder().decode(GameProgress.self, from: JSONEncoder().encode(game))
    precondition(
      restored.flight!.mapLocation(at: during, centers: centers)!.position.vector == inSpace.vector)
    precondition(restored.flight!.arrivesAt == rerouted.arrivesAt)

    let arrival = rerouted.arrivesAt
    let sky = Sky(at: game.universeDate(at: arrival))
    let landingPoint = sky.position(of: game, at: arrival)
    var offline = game
    precondition(!game.advance(to: arrival.addingTimeInterval(-1)))
    precondition(game.advance(to: arrival))
    precondition((sky.position(of: game, at: arrival) - landingPoint).length < 0.001)
    precondition(offline.advance(to: arrival.addingTimeInterval(86_400)))
    precondition(offline.dockDirection.vector == game.dockDirection.vector)
    precondition(offline.dockedAt == "Mercury" && offline.balance == 42)
  }

  static func checkLocalFlightPositions() {
    let start = Date(timeIntervalSince1970: 20_000 * 86_400)
    let startSky = Sky(at: start)
    for (departure, destination) in [
      ("The Moon", "Earth"), ("Deimos", "Mars"), ("Phobos", "Deimos"),
    ] {
      var game = GameProgress()
      precondition(
        game.setCourse(
          to: departure, from: startSky.position(of: game, at: start), centers: startSky.centers,
          orbitalMotion: startSky.motion, at: start))
      let launch = game.flight!.arrivesAt
      precondition(game.advance(to: launch))

      let launchSky = Sky(at: game.universeDate(at: launch))
      let origin = launchSky.position(of: game, at: launch)
      precondition(
        game.setCourse(
          to: destination, from: origin, centers: launchSky.centers,
          orbitalMotion: launchSky.motion, at: launch))
      let flight = game.flight!
      let duration = flight.arrivesAt.timeIntervalSince(launch)
      let arrival = flight.arrivesAt
      let arrivalSky = Sky(at: game.universeDate(at: arrival))
      let touchdown = arrivalSky.position(of: game, at: arrival)
      let surfaceDistance = (touchdown - arrivalSky.centers[destination]!).length
      precondition(abs(surfaceDistance - OrbitCatalog.byName[destination]!.radius) < 0.001)
      for sample in [0.0, 0.25, 0.5, 0.75, 0.99] {
        let date = launch.addingTimeInterval(duration * sample)
        let sky = Sky(at: game.universeDate(at: date))
        let launchOffset = origin - launchSky.centers[departure]!
        let anchor = sky.centers[departure]! + launchOffset
        let toBody = sky.centers[destination]! - anchor
        let radius = OrbitCatalog.byName[destination]!.radius
        let surface = sky.centers[destination]! - toBody / toBody.length * radius
        let expected = anchor + (surface - anchor) * sample
        let pose = flight.mapLocation(at: date, centers: sky.centers)!
        precondition((pose.position - expected).length < 0.001)
        let error = pose.heading.angle(to: sky.centers[destination]! - pose.position)!
        precondition(
          error < 1e-8,
          "\(departure) to \(destination): heading off by \(error * 180 / .pi) degrees")
      }

      precondition(game.advance(to: arrival))
      precondition((arrivalSky.position(of: game, at: arrival) - touchdown).length < 0.001)
    }
  }

  static func checkRelativisticFlights() throws {
    precondition(solarSystemLeadText(0.999999) == nil)
    precondition(solarSystemLeadText(1) == "Solar system is 1s ahead")
    precondition(solarSystemLeadText(1.99) == "Solar system is 1s ahead")
    precondition(FormattedMeasurement.speed(Flight.lightSpeed * 0.6).text == "60.0% of light speed")
    precondition(
      FormattedMeasurement.speed(Flight.lightSpeed.nextDown).text == ">99.99% of light speed")

    let start = Date(timeIntervalSince1970: 20_000 * 86_400)
    let sun = OrbitCatalog.byName["The Sun"]!
    let origin = SpacePoint(Flight.lightSpeed * 0.75 + sun.radius, 0, 0)
    for (seconds, speed, lead) in [
      (3600.0, 0.6, 900.0), (1800.0, 1.5 / hypot(1, 1.5), 1800 * (hypot(1, 1.5) - 1)),
    ] {
      let coast = Flight.Coast(
        from: origin, to: sun, at: start, universeDate: start,
        arrivesAt: start.addingTimeInterval(seconds))
      precondition(abs(coast.physicalSpeed / Flight.lightSpeed - speed) < 1e-12)
      precondition(abs(coast.leadAtArrival - lead) < 1e-8)
    }

    // Even a year of light travel compressed into one player second stays subluminal.
    let lightYear = Flight.lightSpeed * 24 * 365.25
    let fast = Flight.Coast(
      from: SpacePoint(lightYear + sun.radius, 0, 0), to: sun,
      at: start, universeDate: start, arrivesAt: start.addingTimeInterval(0.01))
    let coordinateDuration = start.addingTimeInterval(0.01 + fast.leadAtArrival).timeIntervalSince(
      start)
    precondition(lightYear / coordinateDuration * 3600 < Flight.lightSpeed)

    var game = GameProgress()
    let sky = Sky(at: start)
    let point = sky.position(of: game, at: start)
    precondition(
      game.setCourse(
        to: "Sedna", from: point, centers: sky.centers, orbitalMotion: [:],
        at: start, engineScale: 0.75 * Flight.lightSpeed / game.departureSpeed))
    let ready = start.addingTimeInterval(Flight.boostCooldown)
    let before = game.flight!
    let lead = game.universeLead(at: ready)
    let boostCenters = OrbitCatalog.positions(at: game.universeDate(at: ready))
    let position = before.mapLocation(at: ready, centers: boostCenters)!.position
    precondition(lead > 1 && !game.canBoost(at: ready.addingTimeInterval(-1)))
    precondition(game.claimBoost(at: ready) == 1)
    precondition(game.universeLead(at: ready) == lead)
    precondition(
      game.flight!.mapLocation(at: ready, centers: boostCenters)!.position.vector == position.vector
    )
    precondition(
      abs(
        game.flight!.arrivesAt.timeIntervalSince(ready) - before.arrivesAt.timeIntervalSince(ready)
          / 2) < 1e-6)
    var repeated = game
    for _ in 0..<36 {
      precondition(repeated.claimBoost(at: ready, cooldown: 0) == 1)
      precondition(repeated.flight!.physicalSpeed < Flight.lightSpeed)
      precondition(repeated.universeLead(at: ready) == lead)
    }
    precondition(repeated.flight!.physicalSpeed > Flight.lightSpeed * 0.9999)
    #if DEBUG
      var debug = game
      let cooldown = debug.flight!.boostAvailableAt
      precondition(debug.doubleDebugSpeed(at: ready))
      precondition(
        debug.flight!.boostAvailableAt == cooldown && debug.universeLead(at: ready) == lead)
    #endif

    let turn = ready.addingTimeInterval(60)
    let turnSky = Sky(at: game.universeDate(at: turn))
    let turnLead = game.universeLead(at: turn)
    let turnPosition = turnSky.position(of: game, at: turn)
    precondition(
      game.setCourse(
        to: "Eris", from: turnPosition, centers: turnSky.centers,
        orbitalMotion: turnSky.motion, at: turn))
    precondition(game.universeLead(at: turn) == turnLead)
    let flight = game.flight!
    let arrival = flight.arrivesAt
    let worldDuration = game.universeDate(at: arrival).timeIntervalSince(
      game.universeDate(at: turn))
    let arrivalCenters = OrbitCatalog.positions(at: game.universeDate(at: arrival))
    let legDistance = OrbitCatalog.byName["Eris"]!.surfaceDistance(
      from: turnPosition, center: arrivalCenters["Eris"]!)
    let kmPerHour = legDistance / worldDuration * 3600
    precondition(kmPerHour < Flight.lightSpeed && abs(kmPerHour - flight.physicalSpeed) < 1)
    let finalLead = game.universeLead(at: arrival)
    let tomorrow = arrival.addingTimeInterval(86400)
    var offline = try JSONDecoder().decode(GameProgress.self, from: JSONEncoder().encode(game))
    precondition(game.advance(to: arrival) && offline.advance(to: tomorrow))
    precondition(game.universeLead(at: tomorrow) == finalLead)
    precondition(offline.universeLead(at: tomorrow) == finalLead && offline.dockedAt == "Eris")
    precondition(!offline.advance(to: tomorrow))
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
      precondition(
        game.setCourse(
          to: "Mars", from: .zero, centers: ["Mars": SpacePoint(distance, 0, 0)],
          orbitalMotion: [:], at: date))
      return game
    }

    var daytime = flight(startingAt: local(2, 13), hours: 30)
    precondition(daytime.nextBoostReminder(after: local(2, 13), calendar: calendar) == local(2, 21))
    let mercuryDistance = OrbitCatalog.byName["Mercury"]!.radius + daytime.departureSpeed * 30
    precondition(
      daytime.setCourse(
        to: "Mercury", from: .zero, centers: ["Mercury": SpacePoint(mercuryDistance, 0, 0)],
        orbitalMotion: [:], at: local(2, 15)))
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
      precondition(
        flight(startingAt: overnight, hours: hours)
          .nextBoostReminder(after: overnight, calendar: calendar) == nil)
    }
    precondition(
      flight(startingAt: overnight, hours: 13)
        .nextBoostReminder(after: overnight, calendar: calendar) == local(3, 8))
    let daylightSaving = local(7, 20, month: 3)
    precondition(
      flight(startingAt: daylightSaving, hours: 20)
        .nextBoostReminder(after: daylightSaving, calendar: calendar) == local(8, 8, month: 3))
  }
}
