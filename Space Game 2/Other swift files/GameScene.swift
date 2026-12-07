import SpriteKit
import UIKit
import UserNotifications

final class GameScene: SKScene, UIGestureRecognizerDelegate {
  enum Panel { case flight, course, cargo, upgrades }

  private let cargoImpact = UIImpactFeedbackGenerator(style: .light)
  private let successFeedback = UINotificationFeedbackGenerator()
  private let notificationCenter = UNUserNotificationCenter.current()
  private let arrivalNotification = "Landed"
  private let legacyArrivalNotification = "Landed.Dev"
  private var mapCamera = MapCamera()
  private var radarView: RadarView?
  private let scenePinch = UIPinchGestureRecognizer()
  // Finger separation relative to the 2D view. Half the span is the fully 3D view.
  private static let radarSpan: CGFloat = 0.5
  private var pinchSpan: CGFloat = 1
  private var startingSpan: CGFloat = 1
  private var radarReturn: (span: CGFloat, start: TimeInterval)?
  private var radarBlend: CGFloat { radarView?.alpha ?? 0 }
  private let trailLayer = OrbitTrailLayer()
  private let rocket = SKSpriteNode(imageNamed: "rocket.png")
  private var hasBlueRocket = false
  private var labels: [PlanetLabel] = []
  private var starfields: [SKSpriteNode] = []
  private var lastRefresh: TimeInterval = 0
  private var lastFrameTime: TimeInterval?
  private var boostTickerStartedAt: TimeInterval?
  private var radarTrailsNeedUpdate = false
  private var centers: [String: SpacePoint] = [:]
  private var orbitalMotion: [String: SpacePoint] = [:]
  private var shipPosition = SpacePoint.zero
  private var shipHeading = SpacePoint(0, 1, 0)
  private(set) var progress = GameProgress.load()
  var gameDate: Date { progress.gameDate() }
  private(set) var reachableBodies: Set<String> = []
  private var unidentifiedBodies: [String: Double] = [:]
  private var orbitalTrails: [OrbitCatalog.Trail] = []

  var currentCargoOffer: DailyCargoOffer? { progress.availableCargoOffer(at: gameDate) }

  private(set) var planetDict: [String: Planet] = [:]
  var currentPlanet: Planet? { progress.flight == nil ? planetDict[progress.dockedAt] : nil }
  var travelingTo: Planet? { progress.flight.flatMap { planetDict[$0.destination] } }

  private var consoleView: ConsoleView!
  private var consoleHeight: NSLayoutConstraint!
  private var consoleBottom: NSLayoutConstraint!
  private let setACourseButton = UIButton(type: .system)
  private let flightTap = UITapGestureRecognizer()
  private let cargoBackgroundTap = UITapGestureRecognizer()
  private let cancelButton = UIButton(type: .system)
  private let goButton = UIButton(type: .system)
  #if DEBUG
    private let warpButton = UIButton(type: .system)
    private var warpTop: NSLayoutConstraint!
  #endif
  private var courseActionButtons: [UIButton] {
    #if DEBUG
      [goButton, warpButton]
    #else
      [goButton]
    #endif
  }
  private var planetSelection: Planet?
  private var panel = Panel.flight

  override func didMove(to view: SKView) {
    backgroundColor = .spaceColor
    anchorPoint = CGPoint(x: 0.5, y: 0.5)
    trailLayer.zPosition = -1
    addChild(trailLayer)

    rocket.size = MapCamera.rocketSizeKilometers
    rocket.zPosition = 101
    addChild(rocket)
    updateRocketAppearance()

    for destination in OrbitCatalog.destinations {
      let planet = Planet(destination: destination)
      planet.isHidden = true
      planetDict[destination.name] = planet
      addChild(planet)

      let label = PlanetLabel(planet: planet)
      label.zPosition = 100
      label.isHidden = true
      labels.append(label)
      addChild(label)
    }
    labels.sort { $0.planet.radius > $1.planet.radius }

    createStarfield()
    setupControls(in: view)
    refresh(at: gameDate, updateStatus: true)
    installRadar(in: view)
    updateRadarCamera(elapsed: 0)
    radarView?.warmUp()
    scheduleFlightNotifications()
  }

  override func didChangeSize(_ oldSize: CGSize) {
    super.didChangeSize(oldSize)
    trailLayer.invalidateProjection()
  }

  private func setupControls(in view: SKView) {
    consoleView = ConsoleView(gameScene: self)
    view.addSubview(consoleView)

    flightTap.addTarget(self, action: #selector(tapFlightPanel))
    flightTap.delegate = self
    consoleView.flightContent.addGestureRecognizer(flightTap)

    cargoBackgroundTap.addTarget(self, action: #selector(tapOutsideCargo))
    cargoBackgroundTap.delegate = self
    cargoBackgroundTap.cancelsTouchesInView = false
    view.addGestureRecognizer(cargoBackgroundTap)

    let safeArea = view.safeAreaLayoutGuide
    consoleHeight = consoleView.heightAnchor.constraint(equalToConstant: 225)
    consoleHeight.priority = .defaultHigh
    consoleBottom = consoleView.bottomAnchor.constraint(
      equalTo: safeArea.bottomAnchor, constant: -25)
    let preferredWidth = consoleView.widthAnchor.constraint(equalToConstant: 344)
    preferredWidth.priority = .defaultHigh

    setACourseButton.setTitle("Set a Course", for: .normal)
    cancelButton.setTitle("Cancel", for: .normal)
    for button in [setACourseButton, cancelButton] + courseActionButtons {
      button.translatesAutoresizingMaskIntoConstraints = false
      button.setTitleColor(.white, for: .normal)
      button.backgroundColor = UIColor.black.withAlphaComponent(0.65)
      button.layer.cornerRadius = 12
      button.layer.borderWidth = 1
      button.layer.borderColor = UIColor.white.cgColor
      button.addTarget(self, action: #selector(buttonPressed), for: .touchUpInside)
      view.addSubview(button)
    }

    let courseTop = setACourseButton.topAnchor.constraint(
      equalTo: safeArea.topAnchor, constant: view.bounds.height / 4)
    courseTop.priority = .defaultHigh
    NSLayoutConstraint.activate([
      consoleView.centerXAnchor.constraint(equalTo: safeArea.centerXAnchor),
      preferredWidth,
      consoleView.widthAnchor.constraint(lessThanOrEqualTo: safeArea.widthAnchor, constant: -16),
      consoleView.topAnchor.constraint(greaterThanOrEqualTo: safeArea.topAnchor, constant: 8),
      consoleHeight,
      consoleBottom,
      courseTop,
      setACourseButton.bottomAnchor.constraint(
        lessThanOrEqualTo: consoleView.topAnchor, constant: -8),
      setACourseButton.centerXAnchor.constraint(equalTo: safeArea.centerXAnchor),
      setACourseButton.widthAnchor.constraint(equalToConstant: 150),
      setACourseButton.heightAnchor.constraint(equalToConstant: 36),
      goButton.topAnchor.constraint(equalTo: consoleView.bottomAnchor, constant: 12),
      goButton.centerXAnchor.constraint(equalTo: safeArea.centerXAnchor),
      goButton.widthAnchor.constraint(equalToConstant: 260),
      goButton.heightAnchor.constraint(equalToConstant: 40),
      cancelButton.bottomAnchor.constraint(equalTo: safeArea.bottomAnchor, constant: -20),
      cancelButton.centerXAnchor.constraint(equalTo: safeArea.centerXAnchor),
      cancelButton.widthAnchor.constraint(equalToConstant: 100),
      cancelButton.heightAnchor.constraint(equalToConstant: 36),
    ])

    #if DEBUG
      warpTop = warpButton.topAnchor.constraint(equalTo: consoleView.bottomAnchor)
      NSLayoutConstraint.activate([
        warpTop,
        warpButton.centerXAnchor.constraint(equalTo: goButton.centerXAnchor),
        warpButton.widthAnchor.constraint(equalTo: goButton.widthAnchor),
        warpButton.heightAnchor.constraint(equalTo: goButton.heightAnchor),
      ])
    #endif

    scenePinch.addTarget(self, action: #selector(pinchScene))
    scenePinch.delegate = self
    view.addGestureRecognizer(scenePinch)

    let rotation = UIRotationGestureRecognizer(target: self, action: #selector(rotate))
    rotation.delegate = self
    view.addGestureRecognizer(rotation)
    showPanel(.flight)
  }

  @objc private func buttonPressed(_ button: UIButton) {
    switch button {
    case setACourseButton:
      let now = gameDate
      let wasFlying = progress.flight != nil
      refresh(at: now, updateStatus: true)
      if wasFlying {
        if progress.canCollect(at: now) { openDailyCargo(at: now) }
      } else {
        showPanel(.course)
      }
    case goButton:
      guard let selected = planetSelection else { return }
      let now = gameDate
      refresh(at: now, updateStatus: true)
      guard panel == .course, planetSelection === selected,
        reachableBodies.contains(selected.destination.name),
        progress.setCourse(
          to: selected.destination.name, from: shipPosition, centers: centers,
          orbitalMotion: orbitalMotion, at: now)
      else { return }
      progress.save()
      showPanel(.flight)
      refresh(at: now, updateStatus: true)
      scheduleFlightNotifications()
      notificationCenter.requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
        guard granted else { return }
        DispatchQueue.main.async { self?.scheduleFlightNotifications() }
      }
    case cancelButton:
      openFlight()
    default:
      #if DEBUG
        if button === warpButton { warpToSelection() }
      #else
        break
      #endif
    }
  }

  func setCourseSelection(_ planet: Planet?, canTravel: Bool = false) {
    planetSelection = planet
    let name = planet?.destination.name
    goButton.setTitle(name.map { "Go to \($0)" }, for: .normal)
    goButton.isHidden = !canTravel
    #if DEBUG
      warpButton.setTitle(name.map { "Warp to \($0)" }, for: .normal)
      warpButton.isHidden = planet == nil || planet === currentPlanet
      warpTop.constant = canTravel ? 60 : 12
    #endif
  }

  @objc private func tapFlightPanel() {
    openCourse()
  }

  func openFlight() {
    guard panel != .flight else { return }
    showPanel(.flight)
  }

  @discardableResult
  func openCourse() -> Bool {
    guard panel == .flight, radarBlend == 0 else { return false }
    refresh(at: gameDate, updateStatus: true)
    showPanel(.course)
    return true
  }

  private func showPanel(_ newPanel: Panel) {
    guard let view else { return }
    if newPanel != .flight, boostTickerStartedAt != nil {
      boostTickerStartedAt = nil
      updateConsole(at: gameDate)
    }
    view.layoutIfNeeded()
    let previous = panel
    panel = newPanel
    setCourseSelection(nil)
    cancelButton.isHidden = panel != .course
    updateCourseControls(at: gameDate)
    consoleView.show(panel)
    switch panel {
    case .flight: break
    case .course: consoleView.reloadDestinations(preserveSelection: false)
    case .cargo: consoleView.cargoView.render(scene: self)
    case .upgrades: updateUpgrades()
    }
    switch panel {
    case .flight:
      consoleHeight.constant = consoleView.clockLeadLabel.isHidden ? 225 : 252
      consoleBottom.constant = -25
    case .course:
      consoleHeight.constant = min(375, view.bounds.height * 0.54)
      consoleBottom.constant = -125
      #if DEBUG
        consoleBottom.constant -= 48  // Reserve the second destination action above Cancel.
      #endif
    case .cargo, .upgrades:
      consoleHeight.constant = min(620, view.bounds.height * 0.77)
      consoleBottom.constant = -25
    }
    guard previous == .flight, panel != .flight else {
      view.layoutIfNeeded()
      return
    }
    UIView.animate(
      withDuration: 0.5, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]
    ) {
      view.layoutIfNeeded()
    }
  }

  private func updateCourseControls(at now: Date) {
    let showingFlight = panel == .flight
    let flying = progress.flight != nil
    setACourseButton.isHidden =
      !showingFlight || (flying && !progress.canCollect(at: now))
    setACourseButton.setTitle(flying ? "Collect Brick" : "Set a Course", for: .normal)
  }

  func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
    if gestureRecognizer === scenePinch { return radarReturn == nil }
    guard radarBlend == 0 else { return false }
    if gestureRecognizer === cargoBackgroundTap {
      return panel == .cargo && consoleView.cargoView.selection != .inventory
    }
    return panel == .flight
  }

  func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch)
    -> Bool
  {
    if gestureRecognizer === scenePinch { return true }
    guard let touchedView = touch.view else { return false }
    if gestureRecognizer === cargoBackgroundTap {
      guard panel == .cargo else { return false }
      let grid = consoleView.cargoView.gridScroll
      var candidate: UIView? = touchedView
      while let view = candidate {
        if view is UIControl || view === grid { return false }
        candidate = view.superview
      }
      return true
    }
    if gestureRecognizer === flightTap {
      var candidate: UIView? = touchedView
      while let view = candidate, view !== consoleView.flightContent {
        if view is UIControl { return false }
        candidate = view.superview
      }
      return true
    }
    if touchedView.isDescendant(of: consoleView) {
      return gestureRecognizer is UIRotationGestureRecognizer
    }
    return !touchedView.isDescendant(of: setACourseButton)
  }

  func gestureRecognizer(
    _ gestureRecognizer: UIGestureRecognizer,
    shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
  ) -> Bool {
    (gestureRecognizer === scenePinch && otherGestureRecognizer is UIRotationGestureRecognizer)
      || (otherGestureRecognizer === scenePinch && gestureRecognizer is UIRotationGestureRecognizer)
  }

  @objc private func rotate(_ gesture: UIRotationGestureRecognizer) {
    guard radarBlend == 0, gesture.state == .began || gesture.state == .changed else { return }
    mapCamera.roll(by: -gesture.rotation)
    gesture.rotation = 0
    trailLayer.invalidateProjection()
  }

  @objc private func pinchScene(_ gesture: UIPinchGestureRecognizer) {
    if gesture.state == .began { startingSpan = pinchSpan }
    switch gesture.state {
    case .began, .changed, .ended:
      setPinchSpan(startingSpan * gesture.scale)
    default:
      break
    }
  }

  private func installRadar(in view: SKView) {
    let radar = RadarView(
      frame: view.bounds,
      onResetZoom: { [weak self] in self?.setPinchSpan(Self.radarSpan) },
      onReturn: { [weak self] in self?.closeRadar() })
    radar.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    radar.alpha = 0
    radar.accessibilityViewIsModal = false
    view.addSubview(radar)
    radarView = radar
    radar.rebuildBodies(contacts: reachableBodies, unidentified: unidentifiedBodies)
  }

  private func setPinchSpan(_ span: CGFloat) {
    guard let radarView else { return }
    pinchSpan = min(1, max(Self.radarSpan / radarView.maximumZoomFactor, span))
    let blend = min(1, (1 - pinchSpan) / (1 - Self.radarSpan))
    guard blend != radarBlend else { return }

    let showingRadar = blend > 0
    if showingRadar != (radarBlend > 0) {
      radarView.resetCamera()
      radarView.isUserInteractionEnabled = showingRadar
      radarView.accessibilityViewIsModal = showingRadar
      let controls: [UIView] = [consoleView, setACourseButton, cancelButton] + courseActionButtons
      for control in controls {
        control.isUserInteractionEnabled = !showingRadar
        control.accessibilityElementsHidden = showingRadar
      }
    }

    if !showingRadar || radarBlend == 0 || radarBlend == 1 {
      updateRadarCamera(elapsed: 0)
    }

    // The opaque 3D image sits above both SpriteKit and the console. One alpha
    // gives each scene exactly half the composite at the midpoint.
    radarView.alpha = blend
    if blend == 1, panel != .flight { showPanel(.flight) }
  }

  private func closeRadar() {
    guard radarReturn == nil, radarBlend > 0 else { return }
    radarView?.isUserInteractionEnabled = false
    radarReturn = (pinchSpan, CACurrentMediaTime())
  }

  private func advanceRadarReturn() {
    guard let radarReturn else { return }
    let t = min(1, (CACurrentMediaTime() - radarReturn.start) / 0.42)
    let progress = t * t * (3 - 2 * t)
    setPinchSpan(pow(radarReturn.span, 1 - progress))
    if t == 1 {
      self.radarReturn = nil
      if panel != .flight { showPanel(.flight) }
    }
  }

  private func updateRadarCamera(elapsed: TimeInterval) {
    guard let radarView else { return }
    if radarTrailsNeedUpdate {
      radarView.setTrails(orbitalTrails)
      radarTrailsNeedUpdate = false
    }

    let boost: Float =
      boostTickerStartedAt.map { start in
        let t = min(1, max(0, (CACurrentMediaTime() - start) / BoostTickerTiming.duration))
        return Float(sin(.pi * t))
      } ?? 0
    radarView.update(
      centers: centers, ship: shipPosition, heading: shipHeading,
      docked: currentPlanet?.destination.name,
      departure: progress.flight?.departure, destination: progress.flight?.destination,
      mapHeading: Float(mapRocketRotation + .pi / 2), blending: pinchSpan > Self.radarSpan,
      blue: hasBlueRocket, boost: boost, elapsed: elapsed,
      zoomFactor: Float(max(1, Self.radarSpan / pinchSpan)),
      pinching: scenePinch.state == .began || scenePinch.state == .changed)
  }

  override func update(_ currentTime: TimeInterval) {
    let elapsed = max(0, currentTime - (lastFrameTime ?? currentTime))
    lastFrameTime = currentTime
    let tickerFinished = advanceBoostTicker()
    let updateStatus = tickerFinished || currentTime - lastRefresh >= 1
    if updateStatus {
      lastRefresh = currentTime
    }
    let now = gameDate
    refresh(at: now, updateStatus: updateStatus, animationDuration: elapsed)
    if panel == .flight, !updateStatus { updateFlightCountdowns(at: now) }
    advanceRadarReturn()
    if radarBlend > 0 { updateRadarCamera(elapsed: elapsed) }
    if radarBlend < 1 { renderMap() }
  }

  func resume() {
    guard consoleView != nil else { return }
    boostTickerStartedAt = nil
    lastFrameTime = nil
    let now = gameDate
    refresh(at: now, updateStatus: true)
    BoostReminder.schedule(for: progress)
  }

  private func refresh(at now: Date, updateStatus: Bool, animationDuration: TimeInterval = 0) {
    let arrived = progress.advance(to: now)
    let universeDate = progress.universeDate(at: now)
    centers = OrbitCatalog.positions(at: universeDate)
    if updateStatus || arrived {
      orbitalMotion = OrbitCatalog.orbitalMotion(at: universeDate)
    }

    let cargoDayChanged =
      updateStatus && progress.observeCargoDay(OrbitCatalog.day(containing: now))
    let cargoExpired = updateStatus && progress.expireCargo(at: now)

    if let flight = progress.flight, let location = flight.mapLocation(at: now, centers: centers) {
      (shipPosition, shipHeading) = location
      if shipHeading.vector != .zero && animationDuration > 0 && radarBlend < 1 {
        moveStarfield(speed: flight.physicalSpeed, elapsed: animationDuration)
      }
    } else if let planet = currentPlanet,
      let center = centers[progress.dockedAt]
    {
      let direction = progress.dockDirection
      shipPosition = center + direction * planet.radius
      shipHeading = direction
    }

    if arrived || cargoDayChanged || cargoExpired { progress.save() }
    if arrived { reportArrival() }
    if updateStatus || arrived {
      let radarChanged = refreshRadar(at: universeDate)
      if panel == .course {
        if radarChanged {
          consoleView.reloadDestinations(preserveSelection: true)
        } else {
          consoleView.refreshSelectedPlanet()
        }
      }
      if panel == .cargo {
        let cargoView = consoleView.cargoView
        let offerChanged = cargoView.displayedOfferID != progress.availableCargoOffer(at: now)?.id
        if radarChanged || arrived || cargoDayChanged || cargoExpired || offerChanged {
          let windowClosed =
            offerChanged && progress.canCollect(at: now)
            && progress.offer(on: OrbitCatalog.day(containing: now))?.isCollectible(at: now)
              == false
          if windowClosed {
            refreshCargo(notice: "The collection window closed. You can collect a new brick.")
          } else {
            refreshCargo(notice: cargoExpired ? "Charon cargo expired." : nil)
          }
        } else {
          cargoView.updateExpiryCountdown(at: now)
        }
      }
      updateCourseControls(at: now)
      updateConsole(at: now)
      updateCargoBadge(at: now)
    }
  }

  private func reportArrival() {
    scheduleFlightNotifications()
    updateRocketAppearance()
    consoleView.setNotification("You have landed on \(progress.dockedAt)")
  }

  private func updateCargoBadge(at now: Date) {
    let count = progress.cargo.lazy.filter { self.progress.canDeliver($0, at: now) }.count
    consoleView.setDeliverableCargoCount(count)
  }

  @discardableResult
  private func refreshRadar(at date: Date) -> Bool {
    let reachable = Radar.reachable(
      level: progress.level(.radar), from: shipPosition, system: progress.departureSystem,
      centers: centers)
    let unidentified = Radar.unidentifiedContacts(
      beyond: reachable, from: shipPosition, centers: centers)
    let changed = reachable != reachableBodies
    if changed || unidentified != unidentifiedBodies {
      reachableBodies = reachable
      unidentifiedBodies = unidentified
      for label in labels {
        let name = label.planet.destination.name
        let opacity = unidentified[name]
        label.text = opacity == nil ? name : Radar.unidentifiedLabel
        label.alpha = CGFloat(opacity ?? 1)
      }

      radarView?.rebuildBodies(contacts: reachable, unidentified: unidentified)
    }

    orbitalTrails = OrbitCatalog.trails(
      at: date, centers: centers, contacts: reachable.union(unidentified.keys))
    trailLayer.setTrails(orbitalTrails, unidentified: unidentified)
    radarTrailsNeedUpdate = true
    return changed
  }

  func distance(to planet: Planet) -> Double {
    guard let center = centers[planet.destination.name] else { return 0 }
    return planet.destination.surfaceDistance(from: shipPosition, center: center)
  }

  func previewCourse(to planet: Planet) -> GameProgress.CoursePreview? {
    progress.previewCourse(
      to: planet.destination.name, from: shipPosition, centers: centers,
      orbitalMotion: orbitalMotion)
  }

  func boostFlight() {
    let now = gameDate
    refresh(at: now, updateStatus: true)
    guard let previous = progress.flight, progress.claimBoost(at: now) != nil else { return }
    successFeedback.notificationOccurred(.success)
    progress.save()
    scheduleFlightNotifications()
    consoleView.setNotification("Boost applied")
    updateConsole(at: now, boostedFrom: previous)
  }

  private func advanceBoostTicker() -> Bool {
    guard let start = boostTickerStartedAt else { return false }
    let elapsed = CACurrentMediaTime() - start
    if elapsed >= BoostTickerTiming.duration || UIAccessibility.isReduceMotionEnabled {
      boostTickerStartedAt = nil
      return true
    }
    let fraction = BoostTickerTiming.progress(at: elapsed)
    consoleView.speedLabel.advance(to: fraction)
    consoleView.timeToDestLabel.advance(to: fraction)
    return false
  }

  private func updateConsole(at now: Date, boostedFrom previous: Flight? = nil) {
    let leadText = solarSystemLeadText(progress.universeLead(at: now))
    consoleView.clockLeadLabel.text = leadText
    consoleView.clockLeadLabel.isHidden = leadText == nil
    if panel == .flight { consoleHeight.constant = leadText == nil ? 225 : 252 }

    if let flight = progress.flight {
      if let previous, !UIAccessibility.isReduceMotionEnabled {
        func eta(_ flight: Flight, at date: Date) -> OdometerReading {
          let seconds = Int(ceil(max(0, flight.arrivesAt.timeIntervalSince(date))))
          return .countdown("Time to \(flight.destination): ", seconds: seconds)
        }
        boostTickerStartedAt = CACurrentMediaTime()
        let end = now.addingTimeInterval(BoostTickerTiming.duration)
        consoleView.speedLabel.display(
          .speed(flight.physicalSpeed), rollingFrom: .speed(previous.physicalSpeed),
          increasing: flight.physicalSpeed >= previous.physicalSpeed)
        consoleView.timeToDestLabel.display(
          eta(flight, at: end), rollingFrom: eta(previous, at: now), increasing: false)
      } else if boostTickerStartedAt == nil {
        consoleView.speedLabel.display(.speed(flight.physicalSpeed))
      }
    } else {
      boostTickerStartedAt = nil
      consoleView.speedLabel.display(.speed(0))
      consoleView.timeToDestLabel.display(OdometerReading("Docked at \(progress.dockedAt)"))
    }
    updateFlightCountdowns(at: now)
  }

  private func updateFlightCountdowns(at now: Date) {
    let canBoost = progress.canBoost(at: now)
    let flight = progress.flight
    let showBoostCountdown = !canBoost && flight.map { $0.boostAvailableAt < $0.arrivesAt } == true
    consoleView.boostButton.isHidden = !canBoost
    consoleView.timeToSpeedBoostLabel.isHidden = !showBoostCountdown
    guard let flight else { return }
    if boostTickerStartedAt == nil {
      consoleView.timeToDestLabel.displayCountdown(
        until: flight.arrivesAt, at: now,
        caption: "Time to \(flight.destination): ")
    }
    if showBoostCountdown {
      consoleView.timeToSpeedBoostLabel.displayCountdown(
        until: flight.boostAvailableAt, at: now,
        caption: "Next boost in ")
    }
  }

  private func updateRocketAppearance() {
    let unlocked = OrbitCatalog.landableDestinations.allSatisfy {
      progress.visited.contains($0.name)
    }
    guard hasBlueRocket != unlocked else { return }
    rocket.texture = SKTexture(imageNamed: unlocked ? "blue rocket" : "rocket.png")
    hasBlueRocket = unlocked
  }

  private func scheduleFlightNotifications() {
    let now = gameDate
    BoostReminder.schedule(for: progress)
    guard let flight = progress.flight, flight.arrivesAt > now else {
      notificationCenter.removePendingNotificationRequests(withIdentifiers: [
        arrivalNotification, legacyArrivalNotification,
      ])
      return
    }

    // Debug and Release share a bundle ID. Clear requests from older Debug builds.
    notificationCenter.removePendingNotificationRequests(withIdentifiers: [
      legacyArrivalNotification
    ])
    // Adding a request with the same identifier replaces the pending arrival.
    notificationCenter.scheduleNotification(
      arrivalNotification, title: "Journey complete!",
      body: "You have landed on \(flight.destination)!",
      after: flight.arrivesAt.timeIntervalSince(now))
  }

  private var mapRocketRotation: CGFloat {
    let heading = mapCamera.projection.direction(shipHeading)
    guard hypot(heading.x, heading.y) > 1e-8 else { return rocket.zRotation }
    return atan2(heading.y, heading.x) - .pi / 2
  }

  private func renderMap() {
    let projection = mapCamera.projection
    let viewport = CGRect(
      x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height)
    trailLayer.render(using: projection, centers: centers, around: shipPosition, in: viewport)

    rocket.zRotation = mapRocketRotation

    var visibleBodies: [(planet: Planet, depth: Double)] = []
    var visibleLabels: [(label: PlanetLabel, bounds: CGRect)] = []
    var unidentifiedLabels: [(label: PlanetLabel, bounds: CGRect)] = []
    for label in labels {
      let planet = label.planet
      let name = planet.destination.name
      let identified = reachableBodies.contains(name)
      guard identified || unidentifiedBodies[name] != nil, let center = centers[name]
      else {
        planet.isHidden = true
        label.isHidden = true
        continue
      }
      let projected = projection.project(center - shipPosition)
      let radius = identified ? max(0.75, planet.radius / projection.zoom) : 0
      let visibleRadius = radius * planet.visibleRadiusMultiplier
      if identified,
        viewport.insetBy(dx: -visibleRadius, dy: -visibleRadius).contains(
          CGPoint(x: projected.x, y: projected.y))
      {
        planet.position = CGPoint(x: projected.x, y: projected.y)
        planet.setScale(radius / planet.radius)
        planet.isHidden = false
        visibleBodies.append((planet, projected.z))
      } else {
        planet.isHidden = true
      }

      let labelPoint = CGPoint(x: projected.x, y: projected.y + radius + 5)
      let bounds = label.localBounds.offsetBy(dx: labelPoint.x, dy: labelPoint.y)
      if viewport.intersects(bounds) {
        label.position = labelPoint
        if identified {
          visibleLabels.append((label, bounds))
        } else {
          unidentifiedLabels.append((label, bounds))
        }
      } else {
        label.isHidden = true
      }
    }

    // A depth rank avoids handing interstellar z values to SpriteKit.
    visibleBodies.sort { $0.depth < $1.depth }
    for (index, entry) in visibleBodies.enumerated() {
      entry.planet.zPosition = CGFloat(index)
    }
    if let target = travelingTo ?? currentPlanet,
      let index = visibleLabels.firstIndex(where: { $0.label.planet === target })
    {
      visibleLabels.insert(visibleLabels.remove(at: index), at: 0)
    }
    visibleLabels.append(contentsOf: unidentifiedLabels.sorted { $0.label.alpha > $1.label.alpha })
    var occupied: [CGRect] = []
    for (label, bounds) in visibleLabels {
      let overlaps = occupied.contains { $0.intersects(bounds) }
      label.isHidden = overlaps
      if !overlaps { occupied.append(bounds) }
    }

    updatePlanetTextures(zoom: projection.zoom)
  }

  private func updatePlanetTextures(zoom: Double) {
    for planet in planetDict.values where planet.destination.type != "Star" {
      if planet.radius / zoom >= 12, !planet.isHidden {
        guard planet.fillTexture == nil else { continue }

        if let mapImage = UIImage(named: planet.destination.name) {
          planet.fillTexture = SKTexture(image: mapImage)
          planet.fillColor = .white
        } else {
          let surface = RadarArtwork.surfaceTexture(for: planet.destination)
          planet.fillTexture = SKTexture(imageNamed: surface.name)
          planet.fillColor = surface.tint
        }
      } else if planet.fillTexture != nil {
        planet.fillTexture = nil
        planet.fillColor = UIColor(planet.destination.color)
      }
    }
  }

  private func createStarfield() {
    let texture = SKTexture(imageNamed: "starfield")
    for column in 0...1 {
      for row in 0...1 {
        let tile = SKSpriteNode(texture: texture, size: CGSize(width: 1_000, height: 2_000))
        tile.position = CGPoint(x: 1_000 * column - 500, y: 2_000 * row - 1_000)
        tile.zPosition = -2
        addChild(tile)
        starfields.append(tile)
      }
    }
  }

  private func moveStarfield(speed: Double, elapsed: TimeInterval) {
    let velocity = mapCamera.projection.direction(shipHeading) * speed
    // The original parallax used velocity in hundredths of a kilometer per hour.
    func displacement(_ component: Double) -> Double {
      copysign(sqrt(abs(component) * 100), component) * elapsed / 600
    }
    let offsetX = displacement(velocity.x)
    let offsetY = displacement(velocity.y)
    for tile in starfields {
      let x = tile.position.x - offsetX
      let y = tile.position.y - offsetY
      tile.position = CGPoint(x: x.remainder(dividingBy: 2_000), y: y.remainder(dividingBy: 4_000))
    }
  }
}

#if DEBUG
  extension GameScene {
    func makeDeveloperMenu() -> UIMenu {
      let amount = GameProgress.debugMoneyAmount.formatted()
      let money = UIAction(title: "Add \(amount) space money") { [weak self] _ in
        guard let self else { return }
        self.progress.addDebugMoney()
        self.progress.save()
        if self.panel == .upgrades { self.updateUpgrades() }
        if self.panel == .cargo { self.refreshCargo() }
        self.consoleView.setNotification("Added \(amount) space money")
      }
      let speed = UIAction(title: "Halve remaining flight time") { [weak self] _ in
        self?.doubleFlightSpeed()
      }
      let hour = UIAction(title: "Advance by one hour") { [weak self] _ in
        self?.advanceDebugClock(byOneDay: false)
      }
      let day = UIAction(title: "Advance one day") { [weak self] _ in
        self?.advanceDebugClock(byOneDay: true)
      }
      let reset = UIAction(title: "Reset game", attributes: .destructive) { [weak self] _ in
        self?.confirmGameReset()
      }
      return UIMenu(title: "Dev Menu", children: [money, speed, hour, day, reset])
    }

    private func doubleFlightSpeed() {
      let now = gameDate
      refresh(at: now, updateStatus: true)
      guard let previous = progress.flight, progress.doubleDebugSpeed(at: now) else {
        if panel == .flight { consoleView.setNotification("Set a course before boosting") }
        return
      }

      progress.save()
      scheduleFlightNotifications()
      if panel == .course { consoleView.refreshSelectedPlanet() }
      if panel == .flight {
        consoleView.setNotification("Boost applied")
        updateConsole(at: now, boostedFrom: previous)
      } else {
        updateConsole(at: now)
      }
    }

    private func advanceDebugClock(byOneDay: Bool) {
      let realDate = Date()
      if byOneDay {
        progress.advanceDebugDay(from: realDate)
      } else {
        progress.advanceDebugHour()
      }

      boostTickerStartedAt = nil
      progress.save()
      refresh(at: progress.gameDate(at: realDate), updateStatus: true)
      scheduleFlightNotifications()
    }

    private func warpToSelection() {
      guard panel == .course, let selected = planetSelection else { return }
      let now = gameDate
      refresh(at: now, updateStatus: true)
      guard planetSelection === selected, reachableBodies.contains(selected.destination.name),
        progress.warp(to: selected.destination, from: shipPosition, centers: centers, at: now)
      else { return }

      progress.save()
      showPanel(.flight)
      refresh(at: now, updateStatus: true)
      reportArrival()
    }

    private func confirmGameReset() {
      guard let controller = view?.window?.rootViewController else { return }
      let alert = UIAlertController(
        title: "Reset game?",
        message: "This clears your saved progress and returns you to Earth.",
        preferredStyle: .alert)
      alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
      alert.addAction(
        UIAlertAction(title: "Reset game", style: .destructive) { [weak self] _ in
          self?.resetGame()
        })
      controller.present(alert, animated: true)
    }

    private func resetGame() {
      progress = GameProgress()
      progress.save()
      mapCamera = MapCamera()
      lastFrameTime = nil
      trailLayer.invalidateProjection()
      for tile in starfields { tile.removeFromParent() }
      starfields.removeAll()
      createStarfield()
      updateRocketAppearance()

      notificationCenter.removeDeliveredNotifications(withIdentifiers: [
        arrivalNotification, legacyArrivalNotification,
      ])
      scheduleFlightNotifications()
      consoleView.setNotification(nil)
      consoleView.cargoView.selection = .inventory
      showPanel(.flight)
      refresh(at: gameDate, updateStatus: true)
    }
  }
#endif

extension GameScene {
  func openCargo() {
    refresh(at: gameDate, updateStatus: true)
    consoleView.cargoView.selection = .inventory
    showPanel(.cargo)
  }

  func openUpgrades() {
    refresh(at: gameDate, updateStatus: true)
    showPanel(.upgrades)
  }

  func collectCargo() {
    let now = gameDate
    refresh(at: now, updateStatus: true)
    guard progress.canCollect(at: now) else { return }
    openDailyCargo(at: now)
  }

  private func openDailyCargo(at now: Date) {
    var random = SystemRandomNumberGenerator()
    if progress.drawOffer(
      at: now, reachable: reachableBodies, from: shipPosition, centers: centers,
      random: &random)
    {
      progress.save()
    }
    consoleView.cargoView.selection =
      currentCargoOffer.map { .offer(.init(id: $0.id, rotation: 0)) } ?? .inventory
    showPanel(.cargo)
    if currentCargoOffer == nil {
      refreshCargo(
        notice:
          "No eligible brick offers right now. Initial offers must be more than 30 minutes away.")
    }
  }

  private func editCargo(_ selection: CargoView.Selection, notice: String? = nil) {
    consoleView.cargoView.selection = selection
    refreshCargo(notice: notice)
  }

  @objc private func tapOutsideCargo() {
    deselectCargo()
  }

  func deselectCargo(notice: String? = nil) {
    if case .stored(_, _, let pendingOffer?) = consoleView.cargoView.selection {
      editCargo(.offer(pendingOffer), notice: notice)
    } else {
      editCargo(.inventory, notice: notice)
    }
  }

  func rerollCargo(_ id: UUID) {
    let now = gameDate
    refresh(at: now, updateStatus: true)
    guard case .offer(let displayed) = consoleView.cargoView.selection, displayed.id == id,
      let offer = progress.availableCargoOffer(at: now), offer.id == id
    else { return }
    guard offer.rerollsRemaining(allowance: progress.level(.rerolls)) > 0 else {
      confirmSkipCargo(id)
      return
    }
    var random = SystemRandomNumberGenerator()
    let replaced = progress.rerollOffer(
      id: id, at: now, reachable: reachableBodies, random: &random)
    // An unsuccessful final reroll may still have committed its 50/50 choice.
    progress.save()
    if replaced, let offer = currentCargoOffer {
      editCargo(.offer(.init(id: offer.id, rotation: 0)))
    } else {
      refreshCargo(notice: "No new eligible brick right now. Your reroll is still available.")
    }
  }

  private func confirmSkipCargo(_ id: UUID) {
    guard let controller = view?.window?.rootViewController,
      controller.presentedViewController == nil
    else { return }
    let alert = UIAlertController(
      title: "Skip today’s brick?",
      message: "You’re out of rerolls. Your next chance to collect a brick is tomorrow.",
      preferredStyle: .alert)
    alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
    alert.addAction(
      UIAlertAction(title: "Skip Today", style: .destructive) { [weak self] _ in
        guard let self else { return }
        let now = self.gameDate
        self.refresh(at: now, updateStatus: true)
        guard self.progress.skipOffer(id: id, at: now) else { return }
        self.progress.save()
        self.updateCourseControls(at: now)
        self.editCargo(.inventory, notice: "Skipped today’s brick.")
      })
    controller.present(alert, animated: true)
  }

  func rotateCargoClockwise(count: Int) {
    refresh(at: gameDate, updateStatus: true)
    // Saved rotation indices follow the catalog's counterclockwise order.
    switch consoleView.cargoView.selection {
    case .offer(let draft):
      editCargo(.offer(.init(id: draft.id, rotation: (draft.rotation + count - 1) % count)))
    case .stored(let id, let rotation, let pendingOffer):
      guard progress.cargo.contains(where: { $0.id == id && $0.definition.canMoveAfterPlacement })
      else { return }
      editCargo(.stored(id, (rotation + count - 1) % count, pendingOffer: pendingOffer))
    case .inventory: break
    }
  }

  func tapCargoCell(_ cell: CargoCell, brick: UUID?) {
    let selection = consoleView.cargoView.selection
    let now = gameDate
    refresh(at: now, updateStatus: true)
    guard selection == consoleView.cargoView.selection else { return }
    switch selection {
    case .inventory:
      selectStoredBrick(brick)
    case .offer(let draft):
      if let brick {
        selectStoredBrick(brick)
        return
      }
      var random = SystemRandomNumberGenerator()
      guard
        let result = progress.loadBrick(
          offerID: draft.id, rotation: draft.rotation, anchor: cell, at: now,
          random: &random)
      else { return }
      progress.save()
      updateCourseControls(at: now)
      switch result {
      case .loaded:
        cargoImpact.impactOccurred()
        deselectCargo()
      case .exploded(let destroyedCount):
        let neighbors = destroyedCount == 1 ? "neighboring brick" : "neighboring bricks"
        let damage = destroyedCount > 0 ? " It destroyed \(destroyedCount) \(neighbors)." : ""
        editCargo(.inventory, notice: "Haumea exploded." + damage)
      }
    case .stored(let id, let rotation, _):
      if let brick, brick != id {
        selectStoredBrick(brick)
      } else if let selected = progress.cargo.first(where: { $0.id == id }),
        selected.anchor == cell, selected.rotation == rotation
      {
        deselectCargo()
      } else if progress.moveBrick(id: id, rotation: rotation, anchor: cell, at: now) {
        cargoImpact.impactOccurred()
        progress.save()
        deselectCargo()
      }
    }
  }

  private func selectStoredBrick(_ id: UUID?) {
    guard let brick = progress.cargo.first(where: { $0.id == id }) else { return }
    let rotation = brick.definition.rotations.indices.contains(brick.rotation) ? brick.rotation : 0
    editCargo(
      .stored(brick.id, rotation, pendingOffer: consoleView.cargoView.selection.pendingOffer))
  }

  func deliver(_ id: UUID) {
    let now = gameDate
    refresh(at: now, updateStatus: true)
    guard let payout = progress.deliverBrick(id: id, at: now) else { return }
    progress.save()
    deselectCargo(notice: "Delivered for \(payout) space money.")
  }

  func confirmDiscard(_ id: UUID) {
    guard let brick = progress.cargo.first(where: { $0.id == id }),
      let controller = view?.window?.rootViewController
    else { return }
    let alert = UIAlertController(
      title: "Discard \(brick.definition.name)?",
      message: "This clears its space in the bay.", preferredStyle: .alert)
    alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
    alert.addAction(
      UIAlertAction(title: "Discard", style: .destructive) { [weak self] _ in
        guard let self else { return }
        let now = self.gameDate
        self.refresh(at: now, updateStatus: true)
        guard self.progress.discardBrick(id: id, at: now) else { return }
        self.progress.save()
        self.deselectCargo()
      })
    controller.present(alert, animated: true)
  }

  private func refreshCargo(notice: String? = nil) {
    let cargoView = consoleView.cargoView
    let offerID = currentCargoOffer?.id
    switch cargoView.selection {
    case .offer(let draft) where offerID != draft.id:
      cargoView.selection = .inventory
    case .stored(let id, let rotation, let pendingOffer):
      let availableOffer = pendingOffer.flatMap { $0.id == offerID ? $0 : nil }
      if !progress.cargo.contains(where: { $0.id == id }) {
        cargoView.selection = availableOffer.map { .offer($0) } ?? .inventory
      } else if pendingOffer != availableOffer {
        cargoView.selection = .stored(id, rotation)
      }
    default: break
    }
    cargoView.render(scene: self, notice: notice)
    updateCargoBadge(at: gameDate)
  }

  private func updateUpgrades() {
    let upgrades = consoleView.upgradesView
    upgrades.clear()
    upgrades.addPanelHeader("Upgrades", balance: progress.balance)
    for upgrade in ShipUpgrade.allCases {
      let level = progress.level(upgrade)
      let title: String
      switch upgrade {
      case .cargo: title = "Cargo bay"
      case .radar: title = "Radar"
      case .engine: title = "Engine"
      case .directionalSpeedBonus: title = "Directional drive bonus"
      case .speedBoost: title = "Flight boost"
      case .rerolls: title = "Rerolls"
      case .flotationDevice: title = "Flotation device"
      }
      let details = upgradeDescription(for: upgrade, at: level)
      upgrades.addUpgradeTrack(
        title, details: details, upgrade: upgrade, level: level,
        balance: progress.balance
      ) { [weak self] in
        guard let self, self.progress.purchase(upgrade, expectedLevel: level) else { return }
        self.successFeedback.notificationOccurred(.success)
        self.progress.save()
        self.refresh(at: self.gameDate, updateStatus: true)
        self.updateUpgrades()
      }
    }
  }

  private func upgradeDescription(for upgrade: ShipUpgrade, at level: Int) -> String {
    guard level < upgrade.maxLevel else { return "Fully upgraded" }
    let nextLevel = level + 1
    switch upgrade {
    case .cargo:
      let currentBay = CargoBay(level: level)
      let nextBay = CargoBay(level: nextLevel)
      let current = currentBay.width * currentBay.height
      let next = nextBay.width * nextBay.height
      return "Next upgrade: increase storage units from \(current) to \(next)"
    case .radar:
      let current = formatDistance(Radar.ranges[level], useFractionalMillions: true)
      let next = formatDistance(Radar.ranges[nextLevel], useFractionalMillions: true)
      return "Next upgrade: increase base radar range from \(current) to \(next)"
    case .engine:
      let current = formatSpeed(GameProgress.engineSpeed(level: level))
      let next = formatSpeed(GameProgress.engineSpeed(level: nextLevel))
      return "Next upgrade: increase base drive speed from \(current) to \(next)"
    case .directionalSpeedBonus:
      let current = GameProgress.directionalBonusMultiplier(level: level).formatted()
      let next = GameProgress.directionalBonusMultiplier(level: nextLevel).formatted()
      return "Docked launch bonus \(current)× → \(next)×"
    case .speedBoost:
      let current = GameProgress.baseBoostMultiplier(level: level).formatted()
      let next = GameProgress.baseBoostMultiplier(level: nextLevel).formatted()
      return "Next upgrade: increase base boost from \(current)× to \(next)×"
    case .rerolls:
      return "Next upgrade: increase rerolls per offer from \(level) to \(nextLevel)"
    case .flotationDevice:
      return "Unlock landings and cargo for Jupiter, Saturn, Uranus, and Neptune"
    }
  }
}
