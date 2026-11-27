import SpriteKit
import UIKit
import UserNotifications

final class GameScene: SKScene, UIGestureRecognizerDelegate {
    private enum Panel { case flight, course, menu }

    private let notificationCenter = UNUserNotificationCenter.current()
    private let boostNotification = "Speed Boost"
    private let arrivalNotification = "Landed"
    private let sceneCam = SKCameraNode()
    private let rocket = SKSpriteNode(imageNamed: "rocket.png")
    private var hasBlueRocket = false
    private var labels: [PlanetLabel] = []
    private var starfields: [SKSpriteNode] = []
    private let texturedPlanets = ["Earth", "The Moon", "Mars", "The Sun", "Mercury", "Uranus",
                                   "Neptune", "Saturn", "Jupiter", "Brick World"]
    private var lastRefresh: TimeInterval = 0
    private var lastVisibleUpdate: TimeInterval = 0
    private var lastFrameTime: TimeInterval?
    private var day: Int?
    private var centers: [String: SpacePoint] = [:]
    private var shipPosition = SpacePoint.zero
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
        camera = sceneCam
        addChild(sceneCam)

        rocket.size = CGSize(width: 20, height: 40)
        rocket.zPosition = 2
        addChild(rocket)
        updateRocketAppearance()

        for destination in OrbitCatalog.destinations {
            let planet = Planet(destination: destination)
            planet.zPosition = -1 / planet.radius
            planetDict[destination.name] = planet
            addChild(planet)

            let label = PlanetLabel(planet: planet)
            label.fontSize = 12
            labels.append(label)
            addChild(label)
        }

        createStarfield()
        setupControls(in: view)
        refresh(at: Date(), updateStatus: true)
        scheduleFlightNotifications()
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

        for gesture in [UIPinchGestureRecognizer(target: self, action: #selector(pinch)),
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
            for planet in planetDict.values {
                planet.calculateDistance()
            }
            showPanel(.course)
        case goButton:
            guard let selected = planetSelection else { return }
            let now = Date()
            refresh(at: now, updateStatus: true)
            guard selected !== currentPlanet, selected !== travelingTo else { return }
            selected.calculateDistance()
            progress.setCourse(to: selected.destination.name, from: shipPosition, centers: centers,
                               surfaceDistance: selected.distance, speed: departureSpeed, at: now)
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
        consoleView.isHidden = panel == .menu || (showingFlight && sceneCam.xScale > 1.5)
        setACourseButton.isHidden = !showingFlight || sceneCam.xScale > 1.5
        menuButton.isHidden = !showingFlight
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        panel == .flight
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                           shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
        true
    }

    @objc private func pinch(_ gesture: UIPinchGestureRecognizer) {
        guard gesture.state == .changed else { return }
        let scale = min(9.85e14, max(1, sceneCam.xScale / gesture.scale))
        gesture.scale = 1
        sceneCam.setScale(scale)

        let rocketScale = scale > 30 ? scale / 4 : 1
        rocket.size = CGSize(width: 20 * rocketScale, height: 40 * rocketScale)
        rocket.alpha = scale > 30 ? 0.5 : 1

        for planet in planetDict.values {
            planet.lineWidth = scale
        }
        for label in labels {
            label.setScale(scale)
        }
        for starfield in starfields {
            starfield.isHidden = scale > 1.5
        }
        updateControlsForZoom()
        movePlanetLabels()
    }

    @objc private func rotate(_ gesture: UIRotationGestureRecognizer) {
        guard gesture.state == .changed else { return }
        sceneCam.zRotation += gesture.rotation
        gesture.rotation = 0
        movePlanetLabels()
    }

    override func update(_ currentTime: TimeInterval) {
        let elapsed = max(0, currentTime - (lastFrameTime ?? currentTime))
        lastFrameTime = currentTime
        let updateStatus = currentTime - lastRefresh >= 1
        if updateStatus {
            lastRefresh = currentTime
        }
        refresh(at: Date(), updateStatus: updateStatus, animationDuration: elapsed)

        if currentTime - lastVisibleUpdate >= 0.15 {
            lastVisibleUpdate = currentTime
            updateVisiblePlanets()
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
                day = today
                changedDay = true
            }
        }

        let wasFlying = progress.flight != nil
        let event = updateStatus || progress.flight.map({ now >= $0.arrivesAt }) == true
            ? progress.advance(to: now, centers: centers) : nil

        if let flight = progress.flight, let destination = travelingTo, let center = centers[flight.destination] {
            // The ETA stays continuous when the map moves its endpoints at midnight.
            let origin = flight.origin(relativeTo: centers)
            let approach = center - origin
            let distance = hypot(approach.x, approach.y)
            let heading = distance > 0 ? approach / distance : .zero
            let surface = center - heading * min(distance, destination.radius)
            shipPosition = origin + (surface - origin) * flight.fraction(at: now)
            rocket.zRotation = atan2(approach.y, approach.x) - .pi / 2
            if distance > 0 && animationDuration > 0 {
                moveStarfield(velocity: heading * flight.speed, elapsed: animationDuration)
            }
        } else if changedDay || wasFlying, let planet = currentPlanet, let center = centers[progress.dockedAt] {
            let direction = progress.dockDirection
            shipPosition = center + direction * planet.radius
            rocket.zRotation = atan2(direction.y, direction.x) - .pi / 2
        }

        if changedDay || wasFlying {
            for (name, planet) in planetDict {
                if let center = centers[name] {
                    let offset = center - shipPosition
                    planet.position = CGPoint(x: offset.x, y: offset.y)
                }
            }
            movePlanetLabels()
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

    private func movePlanetLabels() {
        let rotation = sceneCam.zRotation
        let up = CGPoint(x: -sin(rotation), y: cos(rotation))
        for label in labels {
            let radius = label.planet.radius + 5 * sceneCam.xScale
            let center = label.planet.position
            label.position = CGPoint(x: center.x + up.x * radius, y: center.y + up.y * radius)
            label.zRotation = rotation
        }
    }

    private func updateVisiblePlanets() {
        let target = travelingTo ?? currentPlanet
        let visible = labels.filter { sceneCam.contains($0) }.sorted {
            let first = $0.planet === target ? Double.infinity : $0.planet.radius
            let second = $1.planet === target ? Double.infinity : $1.planet.radius
            return first > second
        }
        var shown: [PlanetLabel] = []
        for label in visible {
            let overlaps = shown.contains { label.intersects($0) }
            label.alpha = overlaps ? 0 : 1
            if !overlaps {
                shown.append(label)
            }
        }
        for name in texturedPlanets {
            guard let planet = planetDict[name] else { continue }
            if sceneCam.xScale < planet.radius * 2, sceneCam.contains(planet) {
                if planet.fillTexture == nil, let image = UIImage(named: name) {
                    planet.fillTexture = SKTexture(image: image)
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

    private func moveStarfield(velocity: SpacePoint, elapsed: TimeInterval) {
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
