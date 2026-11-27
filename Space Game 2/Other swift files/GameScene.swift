import SpriteKit
import UIKit
import UserNotifications

final class GameScene: SKScene, UIGestureRecognizerDelegate {
    private enum Panel { case flight, course, menu }

    private let notificationCenter = UNUserNotificationCenter.current()
    private let boostNotification = "Speed Boost"
    private let arrivalNotification = "Landed"
    private var mapCamera = MapCamera()
    private var cameraReturn: (camera: MapCamera, beganAt: TimeInterval)?
    private var mapNeedsRender = true
    private let trailLayer = OrbitTrailLayer()
    private let rocket = SKSpriteNode(imageNamed: "rocket.png")
    private var hasBlueRocket = false
    private var labels: [PlanetLabel] = []
    private var starfields: [SKSpriteNode] = []
    private let texturedPlanets = ["Earth", "The Moon", "Mars", "The Sun", "Mercury", "Uranus",
                                   "Neptune", "Saturn", "Jupiter", "Brick World"]
    private var lastRefresh: TimeInterval = 0
    private var lastFrameTime: TimeInterval?
    private var day: Int?
    private var centers: [String: SpacePoint] = [:]
    private var shipPosition = SpacePoint.zero
    private var shipHeading = SpacePoint(0, 1, 0)
    private var progress = GameProgress.load()

    private(set) var planetDict: [String: Planet] = [:]
    var currentPlanet: Planet? { progress.flight == nil ? planetDict[progress.dockedAt] : nil }
    var travelingTo: Planet? { progress.flight.flatMap { planetDict[$0.destination] } }
    var visited: Set<String> { progress.visited }
    var flags: [String: Date] { progress.flags }

    private var consoleView: ConsoleView!
    private var menuView: MenuView!
    private var consoleHeight: NSLayoutConstraint!
    private var consoleBottom: NSLayoutConstraint!
    private let setACourseButton = UIButton(type: .system)
    private let menuButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)
    let goButton = UIButton(type: .system)
    var planetSelection: Planet?
    private var panel = Panel.flight

    override func didMove(to view: SKView) {
        backgroundColor = .spaceColor
        anchorPoint = CGPoint(x: 0.5, y: 0.5)
        trailLayer.zPosition = -1
        addChild(trailLayer)

        rocket.size = CGSize(width: 20, height: 40)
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
        refresh(at: Date(), updateStatus: true)
        scheduleFlightNotifications()
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        invalidateMapProjection()
    }

    private func setupControls(in view: SKView) {
        consoleView = ConsoleView(gameScene: self)
        view.addSubview(consoleView)

        let safeArea = view.safeAreaLayoutGuide
        consoleHeight = consoleView.heightAnchor.constraint(equalToConstant: 225)
        consoleBottom = consoleView.bottomAnchor.constraint(equalTo: safeArea.bottomAnchor, constant: -25)

        setACourseButton.setTitle("Set a Course", for: .normal)
        cancelButton.setTitle("Cancel", for: .normal)
        for button in [setACourseButton, goButton, cancelButton] {
            button.translatesAutoresizingMaskIntoConstraints = false
            button.setTitleColor(.white, for: .normal)
            button.backgroundColor = UIColor.black.withAlphaComponent(0.65)
            button.layer.cornerRadius = 12
            button.layer.borderWidth = 1
            button.layer.borderColor = UIColor.white.cgColor
            button.addTarget(self, action: #selector(buttonPressed), for: .touchUpInside)
            view.addSubview(button)
        }

        menuButton.translatesAutoresizingMaskIntoConstraints = false
        menuButton.setImage(UIImage(named: "menuIcon")?.withRenderingMode(.alwaysOriginal), for: .normal)
        menuButton.accessibilityLabel = "Menu"
        menuButton.addTarget(self, action: #selector(buttonPressed), for: .touchUpInside)
        view.addSubview(menuButton)

        menuView = MenuView(frame: view.bounds, gamescene: self)
        menuView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(menuView)

        let courseTop = setACourseButton.topAnchor.constraint(equalTo: safeArea.topAnchor, constant: view.bounds.height / 4)
        courseTop.priority = .defaultHigh
        NSLayoutConstraint.activate([
            consoleView.centerXAnchor.constraint(equalTo: safeArea.centerXAnchor),
            consoleView.widthAnchor.constraint(equalToConstant: 300),
            consoleHeight,
            consoleBottom,
            courseTop,
            setACourseButton.bottomAnchor.constraint(lessThanOrEqualTo: consoleView.topAnchor, constant: -8),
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
            menuButton.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor, constant: -15),
            menuButton.topAnchor.constraint(equalTo: safeArea.topAnchor, constant: 15),
            menuButton.widthAnchor.constraint(equalToConstant: 30),
            menuButton.heightAnchor.constraint(equalToConstant: 30),
            menuView.topAnchor.constraint(equalTo: view.topAnchor),
            menuView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            menuView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            menuView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        let drag = UIPanGestureRecognizer(target: self, action: #selector(dragCamera))
        drag.maximumNumberOfTouches = 1
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(returnCamera))
        doubleTap.numberOfTapsRequired = 2
        for gesture in [drag, doubleTap, UIPinchGestureRecognizer(target: self, action: #selector(pinch)),
                        UIRotationGestureRecognizer(target: self, action: #selector(rotate))] {
            gesture.delegate = self
            view.addGestureRecognizer(gesture)
        }
        showPanel(.flight)
    }

    @objc private func buttonPressed(_ button: UIButton) {
        switch button {
        case setACourseButton:
            refresh(at: Date(), updateStatus: true)
            showPanel(.course)
        case goButton:
            guard let selected = planetSelection else { return }
            let now = Date()
            refresh(at: now, updateStatus: true)
            guard selected !== currentPlanet, selected !== travelingTo else { return }
            progress.setCourse(to: selected.destination.name, from: shipPosition, centers: centers,
                               surfaceDistance: distance(to: selected), speed: departureSpeed, at: now)
            progress.save()
            showPanel(.flight)
            refresh(at: now, updateStatus: true)
            notificationCenter.requestAuthorization(options: [.alert, .sound]) { [weak self] granted, _ in
                guard granted else { return }
                DispatchQueue.main.async { self?.scheduleFlightNotifications() }
            }
        case cancelButton:
            showPanel(.flight)
        case menuButton:
            showPanel(.menu)
        default:
            break
        }
    }

    private func showPanel(_ newPanel: Panel) {
        guard let view else { return }
        let showingCourse = newPanel == .course
        let consoleLayoutChanged = (panel == .course) != showingCourse
        panel = newPanel

        goButton.isHidden = true
        cancelButton.isHidden = !showingCourse
        menuView.isHidden = panel != .menu
        updateControlsForZoom()

        if showingCourse {
            consoleView.preparePlanetList()
        } else {
            planetSelection = nil
            consoleView.prepareGo()
        }

        guard consoleLayoutChanged else { return }
        view.layoutIfNeeded()
        consoleHeight.constant = showingCourse ? min(375, view.bounds.height * 0.54) : 225
        consoleBottom.constant = showingCourse ? -125 : -25
        UIView.animate(withDuration: 0.5, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
            view.layoutIfNeeded()
        }
    }

    func hideMenu() {
        showPanel(.flight)
    }

    private func updateControlsForZoom() {
        let showingFlight = panel == .flight
        let zoomedOut = mapCamera.zoom > 1.5
        consoleView.isHidden = panel == .menu || (showingFlight && zoomedOut)
        setACourseButton.isHidden = !showingFlight || zoomedOut
        menuButton.isHidden = !showingFlight
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        panel == .flight && (!(gestureRecognizer is UITapGestureRecognizer) || mapCamera.zoom > MapCamera.defaultZoom)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard let touchedView = touch.view else { return false }
        if touchedView.isDescendant(of: consoleView) {
            return gestureRecognizer is UIPinchGestureRecognizer || gestureRecognizer is UIRotationGestureRecognizer
        }
        return !touchedView.isDescendant(of: setACourseButton) && !touchedView.isDescendant(of: menuButton)
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        !(gestureRecognizer is UITapGestureRecognizer || otherGestureRecognizer is UITapGestureRecognizer)
    }

    @objc private func pinch(_ gesture: UIPinchGestureRecognizer) {
        guard gesture.state == .began || gesture.state == .changed else { return }
        cameraReturn = nil
        let previousZoom = mapCamera.zoom
        mapCamera.pinch(by: gesture.scale)
        gesture.scale = 1
        guard previousZoom != mapCamera.zoom else { return }
        cameraChanged(fromZoom: previousZoom)
    }

    @objc private func rotate(_ gesture: UIRotationGestureRecognizer) {
        guard gesture.state == .began || gesture.state == .changed else { return }
        cameraReturn = nil
        mapCamera.roll(by: -gesture.rotation)
        gesture.rotation = 0
        invalidateMapProjection()
    }

    @objc private func dragCamera(_ gesture: UIPanGestureRecognizer) {
        guard gesture.state == .began || gesture.state == .changed, gesture.numberOfTouches == 1 else { return }
        cameraReturn = nil
        mapCamera.drag(by: gesture.translation(in: view))
        gesture.setTranslation(.zero, in: view)
        invalidateMapProjection()
    }

    @objc private func returnCamera() {
        guard mapCamera.zoom > MapCamera.defaultZoom, let lastFrameTime else { return }
        cameraReturn = (mapCamera, lastFrameTime)
    }

    private func cameraChanged(fromZoom previousZoom: Double) {
        if (previousZoom > 1.5) != (mapCamera.zoom > 1.5) {
            updateControlsForZoom()
            for tile in starfields { tile.isHidden = mapCamera.zoom > 1.5 }
        }
        invalidateMapProjection()
    }

    private func invalidateMapProjection() {
        mapNeedsRender = true
        trailLayer.invalidateProjection()
    }

    override func update(_ currentTime: TimeInterval) {
        let elapsed = max(0, currentTime - (lastFrameTime ?? currentTime))
        lastFrameTime = currentTime
        let updateStatus = currentTime - lastRefresh >= 1
        if updateStatus {
            lastRefresh = currentTime
        }
        if let cameraReturn {
            let progress = min(1, max(0, (currentTime - cameraReturn.beganAt) / 0.45))
            let previousZoom = mapCamera.zoom
            mapCamera = cameraReturn.camera.returningToDefault(progress: progress)
            if progress == 1 { self.cameraReturn = nil }
            cameraChanged(fromZoom: previousZoom)
        }
        refresh(at: Date(), updateStatus: updateStatus, animationDuration: elapsed)
        if mapNeedsRender {
            mapNeedsRender = false
            renderMap()
        }
    }

    func resume() {
        guard consoleView != nil else { return }
        lastFrameTime = nil
        refresh(at: Date(), updateStatus: true)
    }

    private func refresh(at now: Date, updateStatus: Bool, animationDuration: TimeInterval = 0) {
        var changedDay = false
        if day == nil || updateStatus {
            let today = OrbitCatalog.day(containing: now)
            if day != today {
                centers = OrbitCatalog.positions(on: today)
                trailLayer.setTrails(OrbitCatalog.trails(on: today, centers: centers))
                day = today
                changedDay = true
            }
        }

        let wasFlying = progress.flight != nil
        let event = updateStatus || progress.flight.map({ now >= $0.arrivesAt }) == true
            ? progress.advance(to: now, centers: centers) : nil

        let previousPosition = shipPosition
        let previousHeading = shipHeading
        if let flight = progress.flight, let destination = travelingTo, let center = centers[flight.destination] {
            // The ETA stays continuous when the map moves its endpoints at midnight.
            let origin = flight.origin(relativeTo: centers)
            let approach = center - origin
            let distance = approach.length
            let heading = distance > 0 ? approach / distance : .zero
            let surface = center - heading * min(distance, destination.radius)
            shipPosition = origin + (surface - origin) * flight.fraction(at: now)
            shipHeading = heading
            if distance > 0 && animationDuration > 0 && mapCamera.zoom <= 1.5 {
                moveStarfield(speed: flight.speed, elapsed: animationDuration)
            }
        } else if changedDay || wasFlying, let planet = currentPlanet, let center = centers[progress.dockedAt] {
            let direction = progress.dockDirection
            shipPosition = center + direction * planet.radius
            shipHeading = direction
        }

        if changedDay || previousPosition.vector != shipPosition.vector || previousHeading.vector != shipHeading.vector || event != nil {
            mapNeedsRender = true
        }

        if let event {
            progress.save()
            scheduleFlightNotifications()
            switch event {
            case .boost:
                consoleView.setNotification("Your speed has doubled!")
            case let .arrival(newFlag):
                updateRocketAppearance()
                if let newFlag {
                    consoleView.setNotification("You collected the \(newFlag) flag!")
                }
            }
        }

        if updateStatus || event != nil {
            updateConsole(at: now)
        }
    }

    func distance(to planet: Planet) -> Double {
        guard let center = centers[planet.destination.name] else { return 0 }
        return max(0, (center - shipPosition).length - planet.radius)
    }

    private func updateConsole(at now: Date) {
        let speed = progress.flight?.speed ?? 0
        consoleView.speedLabel.text = "Speed: \(formatSpeed(speed))"
        if let flight = progress.flight {
            let remaining = max(0, flight.arrivesAt.timeIntervalSince(now))
            consoleView.timeToDestLabel.text = "Time to \(flight.destination): \(formatTime(Int(remaining)))"
            let boostTime = max(0, flight.nextBoost.timeIntervalSince(now))
            consoleView.timeToSpeedBoostLabel.text = "Speed boost available in \(formatTime(Int(boostTime)))"
        } else {
            consoleView.timeToDestLabel.text = nil
            consoleView.timeToSpeedBoostLabel.text = "Welcome to \(progress.dockedAt)"
        }
        if panel == .course {
            consoleView.refreshSelectedPlanet()
        }
    }

    private var departureSpeed: Double {
        var speed = 40_000.0
        for name in progress.visited {
            switch planetDict[name]?.destination.type {
            case "Planet": speed += 10_000
            case "Dwarf Planet": speed += 7_500
            case "Moon": speed += 5_000
            case "Irregular Moon": speed += 2_500
            case "Star": speed += name == "The Sun" ? 15_000 : 100_000
            case "Red Dwarf Star": speed += 70_000
            case "Asteroid": speed += 2_000
            case "Comet": speed += 6_666
            case "Black Hole": speed += 200_000
            case "Brick World": speed += 123_456
            default: break
            }
        }
        return speed
    }

    private func updateRocketAppearance() {
        guard !hasBlueRocket, progress.visited.count >= 47 else { return }
        rocket.texture = SKTexture(imageNamed: "blue rocket")
        hasBlueRocket = true
    }

    private func scheduleFlightNotifications() {
        notificationCenter.removePendingNotificationRequests(withIdentifiers: [boostNotification, arrivalNotification])
        let now = Date()
        guard let flight = progress.flight else { return }
        if flight.nextBoost < flight.arrivesAt {
            scheduleNotification(boostNotification, title: "You have an available speed boost!", at: flight.nextBoost, now: now)
        }
        scheduleNotification(arrivalNotification, title: "You have landed on \(flight.destination)", at: flight.arrivesAt, now: now)
    }

    private func scheduleNotification(_ identifier: String, title: String, at date: Date, now: Date) {
        let interval = date.timeIntervalSince(now)
        guard interval > 0 else { return }

        let content = UNMutableNotificationContent()
        content.title = title
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        notificationCenter.add(UNNotificationRequest(identifier: identifier, content: content, trigger: trigger))
    }

    private func renderMap() {
        let projection = mapCamera.projection
        let viewport = CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height)
        trailLayer.render(using: projection, around: shipPosition, in: viewport)

        let heading = projection.direction(shipHeading)
        if hypot(heading.x, heading.y) > 1e-8 {
            rocket.zRotation = atan2(heading.y, heading.x) - .pi / 2
        }
        let rocketScale = max(0.25, 1 / projection.zoom)
        rocket.size = CGSize(width: 20 * rocketScale, height: 40 * rocketScale)
        rocket.alpha = 1 - 0.5 * min(1, max(0, (projection.zoom - 4) / 26))

        var visibleBodies: [(planet: Planet, depth: Double)] = []
        var visibleLabels: [(label: PlanetLabel, bounds: CGRect)] = []
        for label in labels {
            let planet = label.planet
            guard let center = centers[planet.destination.name] else { continue }
            let projected = projection.project(center - shipPosition)
            let radius = max(0.75, planet.radius / projection.zoom)
            if viewport.insetBy(dx: -radius, dy: -radius).contains(CGPoint(x: projected.x, y: projected.y)) {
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
                visibleLabels.append((label, bounds))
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
           let index = visibleLabels.firstIndex(where: { $0.label.planet === target }) {
            visibleLabels.insert(visibleLabels.remove(at: index), at: 0)
        }
        var occupied: [CGRect] = []
        for (label, bounds) in visibleLabels {
            let overlaps = occupied.contains { $0.intersects(bounds) }
            label.isHidden = overlaps
            if !overlaps { occupied.append(bounds) }
        }

        updatePlanetTextures(zoom: projection.zoom)
    }

    private func updatePlanetTextures(zoom: Double) {
        for name in texturedPlanets {
            guard let planet = planetDict[name] else { continue }
            if planet.radius / zoom >= 12, !planet.isHidden {
                if planet.fillTexture == nil {
                    planet.fillTexture = SKTexture(imageNamed: name)
                    planet.fillColor = .white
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
