import UIKit

final class ConsoleView: UIView, UIPickerViewDelegate, UIPickerViewDataSource {
    let speedLabel = OdometerLabel()
    let timeToDestLabel = OdometerLabel()
    let timeToSpeedBoostLabel = OdometerLabel()
    let notificationLabel = UILabel()
    let boostButton = UIButton(type: .system)
    let flightContent = UIView()
    let cargoView = CargoView()
    let upgradesView = ScrollPanelView()
    private let picker = UIPickerView()
    private let infoLabel = UILabel()
    private let courseContent = UIView()
    private var rows: [Planet] = []
    private var notificationTimer: Timer?
    private weak var gameScene: GameScene?
    private lazy var flightButton = iconButton("tv", label: "Flight display") { [weak self] in
        self?.gameScene?.openFlight()
    }
    private lazy var cargoButton = iconButton("shippingbox", label: "Cargo") { [weak self] in
        self?.gameScene?.openCargo()
    }
    private lazy var cargoBadge = cargoButton.addCountBadge()
    private lazy var upgradesButton = iconButton("arrow.up.circle", label: "Upgrades") { [weak self] in
        self?.gameScene?.openUpgrades()
    }

    init(gameScene: GameScene) {
        self.gameScene = gameScene
        super.init(frame: .zero)
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = .black.withAlphaComponent(0.85)
        layer.borderWidth = 1
        layer.borderColor = UIColor.white.withAlphaComponent(0.65).cgColor

        let header = UIStackView(arrangedSubviews: [flightButton, cargoButton, upgradesButton])
#if DEBUG
        let developer = UIButton(type: .system)
        developer.setTitle("Dev", for: .normal)
        developer.setTitleColor(.systemYellow, for: .normal)
        developer.accessibilityLabel = "Dev Menu"
        developer.widthAnchor.constraint(equalToConstant: 44).isActive = true
        developer.menu = gameScene.makeDeveloperMenu()
        developer.showsMenuAsPrimaryAction = true
        header.addArrangedSubview(developer)
#endif
        header.spacing = 2
        addSubview(header)
        header.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            header.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            header.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            header.heightAnchor.constraint(equalToConstant: 44)
        ])
        for content in [flightContent, courseContent, cargoView, upgradesView] {
            content.translatesAutoresizingMaskIntoConstraints = false
            insertSubview(content, belowSubview: header)
            NSLayoutConstraint.activate([
                content.topAnchor.constraint(equalTo: header.bottomAnchor),
                content.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
                content.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
                content.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6)
            ])
        }

        for label in [notificationLabel, infoLabel] {
            label.font = .monospacedSystemFont(ofSize: 14, weight: .regular)
            label.textColor = .white
            label.numberOfLines = 0
        }
        notificationLabel.textColor = .systemYellow
        boostButton.setTitle("Collect speed boost", for: .normal)
        boostButton.tintColor = .systemTeal
        boostButton.addAction(UIAction { [weak gameScene] _ in gameScene?.boostFlight() }, for: .touchUpInside)
        let boostHeight = boostButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        boostHeight.priority = .defaultHigh
        boostHeight.isActive = true
        timeToDestLabel.accessibilityCustomActions = [
            UIAccessibilityCustomAction(name: "Choose destination") { [weak gameScene] _ in
                gameScene?.openCourse() ?? false
            }
        ]
        let status = UIStackView(arrangedSubviews: [
            speedLabel, timeToDestLabel, timeToSpeedBoostLabel, boostButton, notificationLabel
        ])
        status.axis = .vertical
        status.alignment = .leading
        status.spacing = 8
        status.translatesAutoresizingMaskIntoConstraints = false
        flightContent.addSubview(status)
        NSLayoutConstraint.activate([
            speedLabel.widthAnchor.constraint(equalTo: status.widthAnchor),
            timeToDestLabel.widthAnchor.constraint(equalTo: status.widthAnchor),
            timeToSpeedBoostLabel.widthAnchor.constraint(equalTo: status.widthAnchor),
            status.leadingAnchor.constraint(equalTo: flightContent.leadingAnchor, constant: 6),
            status.trailingAnchor.constraint(equalTo: flightContent.trailingAnchor, constant: -6),
            status.topAnchor.constraint(equalTo: flightContent.topAnchor, constant: 8)
        ])

        picker.dataSource = self
        picker.delegate = self
        picker.translatesAutoresizingMaskIntoConstraints = false
        infoLabel.translatesAutoresizingMaskIntoConstraints = false
        courseContent.addSubview(picker)
        courseContent.addSubview(infoLabel)
        NSLayoutConstraint.activate([
            picker.topAnchor.constraint(equalTo: courseContent.topAnchor),
            picker.leadingAnchor.constraint(equalTo: courseContent.leadingAnchor),
            picker.trailingAnchor.constraint(equalTo: courseContent.trailingAnchor),
            picker.heightAnchor.constraint(equalTo: courseContent.heightAnchor, multiplier: 0.56),
            infoLabel.topAnchor.constraint(equalTo: picker.bottomAnchor, constant: 4),
            infoLabel.leadingAnchor.constraint(equalTo: courseContent.leadingAnchor, constant: 6),
            infoLabel.trailingAnchor.constraint(equalTo: courseContent.trailingAnchor, constant: -6),
            infoLabel.bottomAnchor.constraint(lessThanOrEqualTo: courseContent.bottomAnchor)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func show(_ panel: GameScene.Panel) {
        flightContent.isHidden = panel != .flight
        courseContent.isHidden = panel != .course
        cargoView.isHidden = panel != .cargo
        upgradesView.isHidden = panel != .upgrades
        let activeTint = UIColor(0x80caff)
        let tabs: [(UIButton, GameScene.Panel)] = [
            (flightButton, .flight), (cargoButton, .cargo), (upgradesButton, .upgrades)
        ]
        for (button, destination) in tabs {
            let isActive = panel == destination
            button.tintColor = isActive ? activeTint : .white
            if isActive {
                button.accessibilityTraits.insert(.selected)
            } else {
                button.accessibilityTraits.remove(.selected)
            }
        }
    }

    func setNotification(_ text: String?) {
        notificationTimer?.invalidate()
        notificationLabel.text = text
        guard text != nil else { return }
        notificationTimer = Timer.scheduledTimer(withTimeInterval: 8, repeats: false) { [weak self] _ in
            self?.notificationLabel.text = nil
        }
    }

    func setDeliverableCargoCount(_ count: Int) {
        let text = count.formatted()
        guard cargoBadge.text != text else { return }
        cargoBadge.text = text
        cargoBadge.isHidden = count == 0
        cargoButton.accessibilityValue = count == 1 ? "1 deliverable brick" : "\(text) deliverable bricks"
    }

    func reloadDestinations(preserveSelection: Bool) {
        guard let gameScene else { return }
        let row = picker.selectedRow(inComponent: 0)
        let previous = preserveSelection && rows.indices.contains(row) ? rows[row] : nil
        rows = gameScene.planetDict.values.filter { gameScene.progress.canLand(on: $0.destination) }
            .map { ($0, gameScene.distance(to: $0)) }
            .sorted { ($0.1, $0.0.destination.name) < ($1.1, $1.0.destination.name) }
            .map(\.0)
        picker.reloadAllComponents()
        let newRow = previous.flatMap { planet in rows.firstIndex { $0 === planet } } ?? 0
        if !rows.isEmpty { picker.selectRow(newRow, inComponent: 0, animated: false) }
        refreshSelectedPlanet()
    }

    func refreshSelectedPlanet() {
        guard let gameScene else { return }
        let row = picker.selectedRow(inComponent: 0)
        guard rows.indices.contains(row) else {
            infoLabel.text = nil
            gameScene.planetSelection = nil
            gameScene.goButton.isHidden = true
            return
        }
        let planet = rows[row]
        let name = planet.destination.name
        let distance = gameScene.distance(to: planet)
        let distanceText = "Distance: \(formatDistance(distance))"
        guard gameScene.reachableBodies.contains(name) else {
            infoLabel.text = "\(distanceText)\nOutside radar range"
            gameScene.planetSelection = nil
            gameScene.goButton.isHidden = true
            return
        }
        var details = [distanceText, planet.destination.type]
        let course = gameScene.previewCourse(to: planet)
        if gameScene.currentPlanet === planet {
            details.append("You are here")
        } else if gameScene.travelingTo === planet {
            details.append("Current destination")
        } else if let course {
            let eta = formatTime(Int(course.duration))
            if let penalty = course.speedPenalty {
                let percentage = penalty.formatted(.percent.precision(.fractionLength(0)))
                details.append("Speed penalty: \(percentage)")
                details.append("ETA at new speed: \(eta)")
            } else {
                if course.speedBonus > 0 {
                    let percentage = course.speedBonus < 0.01
                        ? "<1%" : course.speedBonus.formatted(.percent.precision(.fractionLength(0)))
                    details.append("Directional speed bonus: \(percentage)")
                }
                details.append("ETA at initial speed: \(eta)")
            }
            if gameScene.progress.visited.contains(name) { details.append("Previously visited") }
        }
        infoLabel.text = details.joined(separator: "\n")
        let canTravel = course != nil
        gameScene.planetSelection = canTravel ? planet : nil
        gameScene.goButton.setTitle("Go to \(name)", for: .normal)
        gameScene.goButton.isHidden = !canTravel
    }

    func numberOfComponents(in pickerView: UIPickerView) -> Int { 1 }
    func pickerView(_ pickerView: UIPickerView, numberOfRowsInComponent component: Int) -> Int { rows.count }

    func pickerView(_ pickerView: UIPickerView, viewForRow row: Int, forComponent component: Int, reusing view: UIView?) -> UIView {
        let label = view as? UILabel ?? UILabel()
        label.font = .monospacedSystemFont(ofSize: 20, weight: .regular)
        label.textAlignment = .center
        let planet = rows[row]
        let name = planet.destination.name
        let isKnown = gameScene?.reachableBodies.contains(name) == true
        let color = UIColor(planet.destination.color)
        label.text = isKnown ? name : "???"
        label.accessibilityLabel = isKnown ? name : "Unknown destination"
        label.textColor = color.lighter() ?? color
        return label
    }

    func pickerView(_ pickerView: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
        refreshSelectedPlanet()
    }

    private func iconButton(_ symbol: String, label: String, action: @escaping () -> Void) -> UIButton {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: symbol)?.withRenderingMode(.alwaysTemplate), for: .normal)
        button.tintColor = .white
        button.accessibilityLabel = label
        button.widthAnchor.constraint(equalToConstant: 44).isActive = true
        button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return button
    }
}
