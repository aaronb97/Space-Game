import Foundation

struct Flight: Codable {
  static let boostCooldown: TimeInterval = 8 * 3_600

  static let lightSpeed = 299_792.458 * 3_600  // km per hour

  // Player time sets the deadline. For a straight coast, universe duration is
  // hypot(player duration, distance / c). The target moves during that interval.
  struct Coast: Codable {
    let startedAt: Date
    let origin: SpacePoint
    let leadAtArrival: TimeInterval
    let physicalSpeed: Double

    init(
      from origin: SpacePoint, to body: OrbitCatalog.Destination, at start: Date,
      universeDate: Date, arrivesAt: Date
    ) {
      self.origin = origin
      startedAt = start
      let duration = arrivesAt.timeIntervalSince(start)
      var lead = 0.0
      var distance = 0.0
      // Orbital speeds are far below c, so iterating the arrival date converges rapidly.
      for _ in 0..<12 {
        let arrival = universeDate.addingTimeInterval(duration + lead)
        let center = OrbitCatalog.positions(at: arrival)[body.name]!
        distance = abs((center - origin).length - body.radius)
        let lightSeconds = distance / (Flight.lightSpeed / 3_600)
        // Rationalized subtraction retains even subsecond leads on slow flights.
        var next = lightSeconds * (lightSeconds / (hypot(duration, lightSeconds) + duration))
        // At extreme boosts, Date can round a massive ship's arrival onto the light cone.
        let lightArrival = universeDate.addingTimeInterval(lightSeconds)
        if universeDate.addingTimeInterval(duration + next) <= lightArrival {
          let afterLight = Date(
            timeIntervalSinceReferenceDate:
              lightArrival.timeIntervalSinceReferenceDate.nextUp)
          next = afterLight.timeIntervalSince(universeDate) - duration
        }

        let converged = universeDate.addingTimeInterval(duration + next) == arrival
        lead = next
        if converged { break }
      }

      leadAtArrival = lead
      physicalSpeed = min(Flight.lightSpeed.nextDown, distance / (duration + lead) * 3_600)
    }

    func fraction(at date: Date, arrivingAt arrival: Date) -> Double {
      min(1, max(0, date.timeIntervalSince(startedAt) / arrival.timeIntervalSince(startedAt)))
    }
  }

  var coast: Coast?
  let destination: String
  var origin: SpacePoint
  let departure: String?
  var departureCenter: SpacePoint?
  var startedAt: Date
  var arrivesAt: Date
  var progressAtStart = 0.0
  // Drive speed in km per ship hour, stored under the original save key.
  var speed: Double
  let departureSystem: String
  private(set) var carriedBoostCooldownStart: Date?

  var boostCooldownStart: Date { carriedBoostCooldownStart ?? startedAt }

  var physicalSpeed: Double { coast?.physicalSpeed ?? speed / hypot(1, speed / Self.lightSpeed) }

  var boostAvailableAt: Date { boostCooldownStart.addingTimeInterval(Self.boostCooldown) }

  private func routeFraction(at date: Date) -> Double {
    let duration = arrivesAt.timeIntervalSince(startedAt)
    guard duration > 0 else { return 1 }
    let fraction = min(1, max(0, date.timeIntervalSince(startedAt) / duration))
    return progressAtStart + (1 - progressAtStart) * fraction
  }

  func mapLocation(at date: Date, centers: [String: SpacePoint]) -> (
    position: SpacePoint, heading: SpacePoint
  )? {
    guard let center = centers[destination], let body = OrbitCatalog.byName[destination] else {
      return nil
    }

    let progress = routeFraction(at: date)
    var anchor = origin
    if let departure, let departureCenter, let departureCenterNow = centers[departure] {
      anchor = departureCenterNow + (origin - departureCenter)
    }

    let approach = center - anchor
    let distance = approach.length
    let heading = distance > 0 ? approach / distance : SpacePoint(0, -1, 0)
    let surface = center - heading * body.radius
    return (anchor + (surface - anchor) * progress, heading)
  }

  mutating func boost(
    at date: Date, multiplier: Double, universeDate: Date,
    keepCooldown: Bool = false
  ) {
    let body = OrbitCatalog.byName[destination]!
    let centers = OrbitCatalog.positions(at: universeDate)
    let position = mapLocation(at: date, centers: centers)!.position
    progressAtStart = routeFraction(at: date)
    let remaining = arrivesAt.timeIntervalSince(date)
    carriedBoostCooldownStart = keepCooldown ? boostCooldownStart : nil
    startedAt = date
    arrivesAt = max(
      date.addingTimeInterval(remaining / multiplier),
      Date(timeIntervalSinceReferenceDate: date.timeIntervalSinceReferenceDate.nextUp))
    speed *= multiplier
    coast = Coast(
      from: position, to: body, at: date, universeDate: universeDate, arrivesAt: arrivesAt)
  }

}

enum ShipUpgrade: String, CaseIterable, Codable {
  case cargo, radar, engine, directionalSpeedBonus, speedBoost, rerolls, flotationDevice

  private var prices: [Int] {
    switch self {
    case .cargo: return [10, 25, 40, 65, 100]
    case .radar: return [10, 25, 40, 65, 100, 145, 200, 265]
    case .engine: return [10, 20, 35, 50, 70, 95, 120, 150, 185, 225]
    case .directionalSpeedBonus: return [25, 50, 100]
    case .speedBoost: return [125, 200, 300, 400]
    case .rerolls: return [15, 30, 50, 75, 105]
    case .flotationDevice: return [100]
    }
  }

  var maxLevel: Int { prices.count }

  func price(at level: Int) -> Int? {
    let prices = self.prices
    return prices.indices.contains(level) ? prices[level] : nil
  }
}

enum Radar {
  static let ranges = [
    500_000, 1.3 * AU, 2.3 * AU, 5.8 * AU, 10.5 * AU, 20.5 * AU, 40 * AU, 60 * AU, 110 * AU,
  ]

  static func reachable(
    level: Int, from point: SpacePoint, system: String,
    centers: [String: SpacePoint]
  ) -> Set<String> {
    let distances = OrbitCatalog.destinations.compactMap {
      body -> (OrbitCatalog.Destination, Double)? in
      guard let center = centers[body.name] else { return nil }
      return (body, body.surfaceDistance(from: point, center: center))
    }
    var range = ranges[level]
    if level == 1,
      let nearest = distances.filter({
        $0.0.type == "Rocky Planet" && $0.0.name != system
      }).map({ $0.1 }).min(), nearest > range
    {
      range = nearest * 1.05
    }
    return Set(distances.filter { $0.0.type == "Star" || $0.1 <= range }.map { $0.0.name })
  }

  static let unidentifiedLabel = "???"
  private static func canBeUnidentified(_ body: OrbitCatalog.Destination) -> Bool {
    body.hasOrbitTrail && body.type != "Moon"
  }

  static func closestMapContact(
    reachable: Set<String>, from point: SpacePoint, centers: [String: SpacePoint]
  ) -> (name: String, unidentifiedOpacity: Double?)? {
    let closest = OrbitCatalog.destinations.lazy.compactMap {
      body -> (name: String, distance: Double, identified: Bool)? in
      let identified = reachable.contains(body.name)
      guard identified || canBeUnidentified(body), let center = centers[body.name]
      else { return nil }
      return (body.name, body.surfaceDistance(from: point, center: center), identified)
    }.min { ($0.distance, $0.name) < ($1.distance, $1.name) }

    return closest.map { ($0.name, $0.identified ? nil : 0.5) }
  }

  static func sceneContacts(
    level: Int, reachable: Set<String>, from point: SpacePoint, centers: [String: SpacePoint]
  ) -> (identified: Set<String>, unidentified: [String: Double]) {
    let nextLevel = level + 1
    guard ranges.indices.contains(nextLevel) else { return (reachable, [:]) }

    let range = ranges[level]
    let outerRange = ranges[nextLevel]
    let minimumOpacity = 0.05
    var identified = reachable
    var unidentified: [String: Double] = [:]
    for body in OrbitCatalog.destinations where canBeUnidentified(body) {
      guard let center = centers[body.name] else { continue }

      let distance = body.surfaceDistance(from: point, center: center)
      guard distance > range else { continue }

      // The level-one course fallback can reach past the scene's base range.
      identified.remove(body.name)
      guard distance <= outerRange else { continue }

      let remaining = (outerRange - distance) / (outerRange - range)
      unidentified[body.name] = minimumOpacity + (1 - minimumOpacity) * remaining
    }

    return (identified, unidentified)
  }

}

struct DailyCargoOffer: Codable {
  let day: Int
  private(set) var id = UUID()
  private(set) var destination: String
  private(set) var payout: Int
  private var rerollsUsed = 0
  private var claimed = false
  private var skipped: Bool?
  private var offeredTypes: Set<String>
  private var rejectedOffersWereUnplaceable: Bool?
  private var fitAwareFinalDraw: Bool?

  var isResolved: Bool { claimed || skipped == true }

  func rerollsRemaining(allowance: Int) -> Int { max(0, allowance - rerollsUsed) }

  func unseenCandidates(in candidates: [BrickDefinition]) -> [BrickDefinition] {
    candidates.filter { !offeredTypes.contains($0.destination) }
  }

  func isCollectible(at date: Date) -> Bool {
    BrickCatalog.byDestination[destination]?.isCollectible(at: date) == true
  }

  init(day: Int, destination: String, payout: Int) {
    self.day = day
    self.destination = destination
    self.payout = payout
    offeredTypes = [destination]
  }

  mutating func reroll<R: RandomNumberGenerator>(
    candidates: [BrickDefinition], bay: CargoBay, allowance: Int,
    payoutFor: (BrickDefinition) -> Int,
    random: inout R
  ) -> Bool {
    let remaining = rerollsRemaining(allowance: allowance)
    guard !isResolved, remaining > 0, let current = BrickCatalog.byDestination[destination] else {
      return false
    }
    let isFinal = remaining == 1 && rerollsUsed > 0
    let currentIsUnplaceable = !bay.canFit(current)
    if isFinal, fitAwareFinalDraw == nil {
      fitAwareFinalDraw =
        rejectedOffersWereUnplaceable == true && currentIsUnplaceable && Bool.random(using: &random)
    }
    let alternatives = unseenCandidates(in: candidates)
    let pool =
      isFinal && fitAwareFinalDraw == true ? alternatives.filter { bay.canFit($0) } : alternatives
    guard let next = BrickCatalog.draw(from: pool, random: &random) else { return false }
    rejectedOffersWereUnplaceable = (rejectedOffersWereUnplaceable ?? true) && currentIsUnplaceable
    replace(with: next.destination, payout: payoutFor(next))
    rerollsUsed += 1
    return true
  }

  mutating func replace(with destination: String, payout: Int) {
    fitAwareFinalDraw = nil
    self.destination = destination
    self.payout = payout
    id = UUID()
    offeredTypes.insert(destination)
  }

  mutating func markClaimed() { claimed = true }
  mutating func markSkipped() { skipped = true }
}

struct GameProgress: Codable {
  enum CargoLoadResult {
    case loaded(UUID)
    case exploded(destroyedCount: Int)
  }

  struct CoursePreview {
    let speed: Double
    let duration: TimeInterval
    let speedPenalty: Double?
    let speedBonus: Double
  }

  #if DEBUG
    private static let saveKey = "spaceGame.brickDelivery.dev.v2"
  #else
    private static let saveKey = "spaceGame.brickDelivery.v2"
  #endif

  private(set) var dockedAt = OrbitCatalog.startingDestination
  private(set) var dockDirection = SpacePoint(0, 1, 0)
  private(set) var visited: Set<String> = [OrbitCatalog.startingDestination]
  private(set) var flight: Flight?
  private(set) var balance = 0
  private(set) var cargo: [CargoBrick] = []
  private var upgrades: [ShipUpgrade: Int] = [:]
  private var deliveries: [String: Int] = [:]
  private var bankedClockLead: TimeInterval?
  private var latestCargoDay: Int?
  private var boostUsedThrough: Int?
  private var dailyOffer: DailyCargoOffer?

  #if DEBUG
    private var debugClockOffset: TimeInterval?

    mutating func addDebugMoney() {
      balance += Self.debugMoneyAmount
    }

    static let debugMoneyAmount = 1_000

    mutating func advanceDebugDay(from realDate: Date) {
      let now = gameDate(at: realDate)
      guard let tomorrow = Calendar.autoupdatingCurrent.date(byAdding: .day, value: 1, to: now)
      else { return }
      debugClockOffset = tomorrow.timeIntervalSince(realDate)
    }

    mutating func advanceDebugHour() {
      debugClockOffset = (debugClockOffset ?? 0) + 3_600
    }

    mutating func doubleDebugSpeed(at date: Date) -> Bool {
      guard let flight, flight.startedAt <= date, date < flight.arrivesAt else { return false }
      applyBoost(at: date, multiplier: 2, keepCooldown: true)
      return true
    }

    mutating func warp(
      to destination: OrbitCatalog.Destination, from position: SpacePoint,
      centers: [String: SpacePoint], at date: Date
    ) -> Bool {
      guard flight != nil || dockedAt != destination.name, canLand(on: destination),
        let center = centers[destination.name]
      else { return false }

      land(at: destination.name, approachFrom: position - center, date: date)
      return true
    }
  #endif

  func gameDate(at realDate: Date = Date()) -> Date {
    #if DEBUG
      return realDate.addingTimeInterval(debugClockOffset ?? 0)
    #else
      return realDate
    #endif
  }

  func universeLead(at date: Date) -> TimeInterval {
    var lead = bankedClockLead ?? 0
    if let flight, let coast = flight.coast {
      lead += coast.leadAtArrival * coast.fraction(at: date, arrivingAt: flight.arrivesAt)
    }
    return lead
  }

  func universeDate(at playerDate: Date) -> Date {
    playerDate.addingTimeInterval(universeLead(at: playerDate))
  }

  var departureSystem: String {
    flight?.departureSystem ?? OrbitCatalog.byName[dockedAt]?.system ?? dockedAt
  }

  func level(_ upgrade: ShipUpgrade) -> Int { upgrades[upgrade, default: 0] }
  static func engineSpeed(level: Int) -> Double { 50_000 * pow(1.5, Double(level)) }
  static func directionalBonusMultiplier(level: Int) -> Double { Double(level + 1) }
  static func baseBoostMultiplier(level: Int) -> Double { 2 + 0.25 * Double(level) }
  var departureSpeed: Double { Self.engineSpeed(level: level(.engine)) }
  var bay: CargoBay { CargoBay(level: level(.cargo), bricks: cargo) }
  var isCargoLoadingBlocked: Bool { cargo.contains { $0.definition.rule == .blocksLoading } }

  func canLand(on destination: OrbitCatalog.Destination) -> Bool {
    destination.isLandable || (destination.isGiantPlanet && level(.flotationDevice) > 0)
  }

  func previewCourse(
    to destination: String, from position: SpacePoint, centers: [String: SpacePoint],
    orbitalMotion: [String: SpacePoint], engineScale: Double = 1
  ) -> CoursePreview? {
    guard let body = OrbitCatalog.byName[destination], canLand(on: body),
      let center = centers[destination],
      destination != flight?.destination, flight != nil || destination != dockedAt
    else { return nil }

    let baseSpeed = departureSpeed * engineScale
    let newDirection = center - position
    let system = departureSystem
    var speed = baseSpeed
    var speedBonus = 0.0
    if let flight {
      if let oldCenter = centers[flight.destination],
        let turn = (oldCenter - position).angle(to: newDirection)
      {
        speed = max(baseSpeed, flight.speed * (1 - turn / .pi))
      }
    } else if body.system != system, let angle = orbitalMotion[system]?.angle(to: newDirection) {
      let bonus = max(0, 1 - angle / (.pi / 2))
      speedBonus = bonus * Self.directionalBonusMultiplier(level: level(.directionalSpeedBonus))
      speed = baseSpeed * (1 + speedBonus)
    }

    let distance = body.surfaceDistance(from: position, center: center)
    let duration = max(1, distance / speed * 3_600)
    let speedPenalty = flight.map { max(0, 1 - speed / $0.speed) }
    return CoursePreview(
      speed: speed, duration: duration, speedPenalty: speedPenalty, speedBonus: speedBonus)
  }

  @discardableResult
  mutating func setCourse(
    to destination: String, from position: SpacePoint, centers: [String: SpacePoint],
    orbitalMotion: [String: SpacePoint], at date: Date, engineScale: Double = 1
  ) -> Bool {
    guard
      let course = previewCourse(
        to: destination, from: position, centers: centers,
        orbitalMotion: orbitalMotion, engineScale: engineScale)
    else { return false }

    let departure = flight == nil ? dockedAt : nil
    let system = departureSystem
    let lead = universeLead(at: date)
    let arrival = date.addingTimeInterval(course.duration)
    let coast = Flight.Coast(
      from: position, to: OrbitCatalog.byName[destination]!,
      at: date, universeDate: date.addingTimeInterval(lead), arrivesAt: arrival)
    bankedClockLead = lead
    flight = Flight(
      coast: coast,
      destination: destination, origin: position, departure: departure,
      departureCenter: departure.flatMap { centers[$0] }, startedAt: date,
      arrivesAt: arrival,
      speed: course.speed, departureSystem: system,
      carriedBoostCooldownStart: flight?.boostCooldownStart)
    markBoostDay(OrbitCatalog.day(containing: date))
    return true
  }

  @discardableResult
  mutating func advance(to date: Date) -> Bool {
    guard let flight, date >= flight.arrivesAt else { return false }

    let centers = OrbitCatalog.positions(at: universeDate(at: flight.arrivesAt))
    guard let location = flight.mapLocation(at: flight.arrivesAt, centers: centers) else {
      return false
    }

    land(at: flight.destination, approachFrom: location.heading * -1, date: flight.arrivesAt)
    return true
  }

  private mutating func land(
    at destination: String, approachFrom difference: SpacePoint, date: Date
  ) {
    let magnitude = difference.length
    dockDirection = magnitude > 0 ? difference / magnitude : SpacePoint(0, 1, 0)
    dockedAt = destination
    visited.insert(dockedAt)
    bankedClockLead = universeLead(at: date)
    flight = nil
    markBoostDay(OrbitCatalog.day(containing: date))
  }

  // The balance simulator passes nil to compare the historical calendar-day rule.
  func canBoost(
    at date: Date, in timeZone: TimeZone = .autoupdatingCurrent,
    cooldown: TimeInterval? = Flight.boostCooldown
  ) -> Bool {
    guard let flight, flight.startedAt <= date, date < flight.arrivesAt else {
      return false
    }

    if let cooldown {
      return date.timeIntervalSince(flight.boostCooldownStart) >= cooldown
    }
    return OrbitCatalog.day(containing: date, in: timeZone) > (boostUsedThrough ?? Int.min)
  }

  func nextBoostReminder(after realDate: Date, calendar: Calendar = .autoupdatingCurrent) -> Date? {
    guard let flight else { return nil }
    // The debug clock can advance game time. Quiet hours use the device clock.
    let clockOffset = realDate.timeIntervalSince(gameDate(at: realDate))
    let ready = flight.boostAvailableAt.addingTimeInterval(clockOffset)
    let arrival = flight.arrivesAt.addingTimeInterval(clockOffset)
    let hour = calendar.component(.hour, from: ready)
    let reminder: Date
    if hour >= 22 || hour < 8 {
      let morning = DateComponents(hour: 8, minute: 0, second: 0)
      guard
        let nextMorning = calendar.nextDate(
          after: ready, matching: morning, matchingPolicy: .nextTime)
      else { return nil }
      reminder = nextMorning
    } else {
      reminder = ready
    }
    guard realDate < reminder, reminder < arrival else { return nil }
    return reminder
  }

  mutating func claimBoost(
    at date: Date, cooldown: TimeInterval? = Flight.boostCooldown, bonusScale: Double = 1
  ) -> Double? {
    guard canBoost(at: date, cooldown: cooldown) else { return nil }
    let bonus = boostBonus(scale: bonusScale)
    applyBoost(at: date, multiplier: 1 + bonus)
    markBoostDay(OrbitCatalog.day(containing: date))
    return bonus
  }

  private mutating func applyBoost(at date: Date, multiplier: Double, keepCooldown: Bool = false) {
    let lead = universeLead(at: date)
    flight?.boost(
      at: date, multiplier: multiplier, universeDate: date.addingTimeInterval(lead),
      keepCooldown: keepCooldown)
    bankedClockLead = lead
  }

  func boostBonus(scale: Double = 1) -> Double {
    let sednaCount = cargo.lazy.filter { $0.definition.rule == .reducesBoost }.count
    let mercuryCount = cargo.lazy.filter { $0.definition.rule == .increasesBoost }.count
    let baseBonus = (Self.baseBoostMultiplier(level: level(.speedBoost)) - 1) * scale
    return baseBonus * pow(0.5, Double(sednaCount)) + 0.25 * Double(mercuryCount)
  }

  private mutating func markBoostDay(_ day: Int) {
    boostUsedThrough = max(day, boostUsedThrough ?? day)
  }

  func offer(on day: Int) -> DailyCargoOffer? {
    guard dailyOffer?.day == day, latestCargoDay == day else { return nil }
    return dailyOffer
  }

  // The app uses local calendar days. A caller comparing other cadences can supply
  // its current offer period while collection windows and spoilage still use real dates.
  func canCollect(at date: Date, period: Int? = nil) -> Bool {
    let day = period ?? OrbitCatalog.day(containing: date)
    guard let flight, flight.startedAt <= date, date < flight.arrivesAt,
      day >= (latestCargoDay ?? day), !isCargoLoadingBlocked
    else { return false }
    return offer(on: day)?.isResolved != true
  }

  func availableCargoOffer(at date: Date, period: Int? = nil) -> DailyCargoOffer? {
    let day = period ?? OrbitCatalog.day(containing: date)
    guard canCollect(at: date, period: day), let offer = offer(on: day),
      offer.isCollectible(at: date)
    else { return nil }
    return offer
  }

  @discardableResult
  mutating func observeCargoDay(_ day: Int) -> Bool {
    guard day > (latestCargoDay ?? Int.min) else { return false }
    latestCargoDay = day
    dailyOffer = nil
    return true
  }

  @discardableResult
  mutating func expireCargo(at date: Date) -> Bool {
    let previousCount = cargo.count
    cargo.removeAll { $0.isExpired(at: date) }
    return cargo.count != previousCount
  }

  private func eligibleBricks(in reachable: Set<String>, at date: Date) -> [BrickDefinition] {
    let emptyBay = CargoBay(level: level(.cargo))
    return BrickCatalog.bricks.filter {
      guard reachable.contains($0.destination), let body = OrbitCatalog.byName[$0.destination]
      else { return false }
      return canLand(on: body) && $0.isCollectible(at: date) && emptyBay.canFitInEmptyBay($0)
    }
  }

  @discardableResult
  mutating func drawOffer<R: RandomNumberGenerator>(
    at date: Date, period: Int? = nil, reachable: Set<String>,
    from position: SpacePoint, centers: [String: SpacePoint],
    engineScale: Double = 1, random: inout R
  ) -> Bool {
    expireCargo(at: date)
    let day = period ?? OrbitCatalog.day(containing: date)
    guard canCollect(at: date, period: day) else { return false }
    let previousOffer = offer(on: day)
    guard previousOffer?.isCollectible(at: date) != true else { return false }
    observeCargoDay(day)
    let minimumDistance = departureSpeed * engineScale * 0.5
    let initialDestinations = reachable.filter { name in
      guard let body = OrbitCatalog.byName[name], let center = centers[name] else { return false }
      return body.surfaceDistance(from: position, center: center) > minimumDistance
    }
    let candidates = eligibleBricks(in: initialDestinations, at: date)
    let unseen = previousOffer?.unseenCandidates(in: candidates) ?? candidates
    guard let brick = BrickCatalog.draw(from: unseen, random: &random) else { return false }
    let payout = quotedPayout(for: brick)
    if var replacement = previousOffer {
      replacement.replace(with: brick.destination, payout: payout)
      dailyOffer = replacement
    } else {
      dailyOffer = DailyCargoOffer(day: day, destination: brick.destination, payout: payout)
    }
    return true
  }

  @discardableResult
  mutating func rerollOffer<R: RandomNumberGenerator>(
    id: UUID, at date: Date, period: Int? = nil, reachable: Set<String>,
    random: inout R
  ) -> Bool {
    expireCargo(at: date)
    guard var offer = availableCargoOffer(at: date, period: period), offer.id == id else {
      return false
    }
    let replaced = offer.reroll(
      candidates: eligibleBricks(in: reachable, at: date), bay: bay, allowance: level(.rerolls),
      payoutFor: quotedPayout(for:), random: &random)
    dailyOffer = offer
    return replaced
  }

  mutating func skipOffer(id: UUID, at date: Date, period: Int? = nil) -> Bool {
    guard let offer = offer(on: period ?? OrbitCatalog.day(containing: date)), offer.id == id,
      !offer.isResolved,
      offer.rerollsRemaining(allowance: level(.rerolls)) == 0
    else { return false }
    dailyOffer?.markSkipped()
    return true
  }

  mutating func loadBrick<R: RandomNumberGenerator>(
    offerID: UUID, rotation: Int, anchor: CargoCell,
    at date: Date, period: Int? = nil, random: inout R
  ) -> CargoLoadResult? {
    expireCargo(at: date)
    guard let offer = availableCargoOffer(at: date, period: period),
      offer.id == offerID, let definition = BrickCatalog.byDestination[offer.destination],
      let body = OrbitCatalog.byName[offer.destination], canLand(on: body)
    else { return nil }
    let currentBay = bay
    guard currentBay.permits(definition, rotation: rotation, at: anchor) else { return nil }
    let expiresAt = definition.shelfLife.map { date.addingTimeInterval($0) }
    let brick = CargoBrick(
      destination: offer.destination, payout: offer.payout, expiresAt: expiresAt,
      anchor: anchor, rotation: rotation)
    dailyOffer?.markClaimed()
    if definition.rule == .explosive, Int.random(in: 0..<4, using: &random) == 0 {
      let destroyed = Set(
        brick.occupiedCells.flatMap { cell in
          CargoCell.edgeOffsets.compactMap { currentBay.occupancy[cell + $0]?.id }
        })
      cargo.removeAll { destroyed.contains($0.id) }
      return .exploded(destroyedCount: destroyed.count)
    }
    cargo.append(brick)
    return .loaded(brick.id)
  }

  mutating func moveBrick(id: UUID, rotation: Int, anchor: CargoCell, at date: Date) -> Bool {
    expireCargo(at: date)
    guard let index = cargo.firstIndex(where: { $0.id == id }),
      cargo[index].definition.canMoveAfterPlacement,
      CargoBay(level: level(.cargo), bricks: cargo, excluding: id)
        .permits(cargo[index].definition, rotation: rotation, at: anchor)
    else { return false }
    cargo[index].anchor = anchor
    cargo[index].rotation = rotation
    return true
  }

  @discardableResult
  mutating func discardBrick(id: UUID, at date: Date) -> Bool {
    expireCargo(at: date)
    guard let index = cargo.firstIndex(where: { $0.id == id }) else { return false }
    cargo.remove(at: index)
    return true
  }

  private func quotedPayout(for brick: BrickDefinition) -> Int {
    let heldPayouts = Set(cargo.lazy.filter { $0.destination == brick.destination }.map(\.payout))
    var tier = deliveries[brick.destination, default: 0]
    var payout = brick.reward(after: tier)
    while payout > brick.minimumReward && heldPayouts.contains(payout) {
      tier += 1
      payout = brick.reward(after: tier)
    }
    return payout
  }

  func canDeliver(_ brick: CargoBrick, at date: Date) -> Bool {
    flight == nil && brick.destination == dockedAt && !brick.isExpired(at: date)
  }

  mutating func deliverBrick(id: UUID, at date: Date) -> Int? {
    expireCargo(at: date)
    guard let index = cargo.firstIndex(where: { $0.id == id && canDeliver($0, at: date) }) else {
      return nil
    }
    let brick = cargo.remove(at: index)
    balance += brick.payout
    deliveries[brick.destination, default: 0] += 1
    return brick.payout
  }

  mutating func purchase(_ upgrade: ShipUpgrade, expectedLevel: Int) -> Bool {
    guard level(upgrade) == expectedLevel, let cost = upgrade.price(at: expectedLevel),
      balance >= cost
    else { return false }
    balance -= cost
    upgrades[upgrade] = expectedLevel + 1
    return true
  }

  func save(in defaults: UserDefaults = .standard) {
    if let data = try? JSONEncoder().encode(self) {
      defaults.set(data, forKey: Self.saveKey)
    }
  }

  static func load(from defaults: UserDefaults = .standard, at realDate: Date = Date()) -> Self {
    guard let data = defaults.data(forKey: saveKey),
      var progress = try? JSONDecoder().decode(Self.self, from: data)
    else { return Self() }
    if var flight = progress.flight, flight.coast == nil {
      let now = max(flight.startedAt, progress.gameDate(at: realDate))
      if now >= flight.arrivesAt {
        progress.advance(to: now)
      } else if let body = OrbitCatalog.byName[flight.destination],
        let location = flight.mapLocation(at: now, centers: OrbitCatalog.positions(at: now))
      {
        flight.coast = Flight.Coast(
          from: location.position, to: body, at: now,
          universeDate: now, arrivesAt: flight.arrivesAt)
        progress.flight = flight
      }
      progress.save(in: defaults)
    }
    // Straight-coast saves reset the timer on boost without storing a route fraction.
    // Use that leg's saved start as its anchor when restoring one of those flights.
    if var flight = progress.flight, let coast = flight.coast,
      flight.progressAtStart == 0, coast.startedAt == flight.startedAt,
      coast.origin.vector != flight.origin.vector
    {
      flight.origin = coast.origin
      flight.departureCenter = nil
      progress.flight = flight
      progress.save(in: defaults)
    }

    return progress
  }
}
