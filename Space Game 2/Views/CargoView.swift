import UIKit

class ScrollPanelView: UIScrollView {
    let stack = UIStackView()

    init() {
        super.init(frame: .zero)
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: contentLayoutGuide.topAnchor, constant: 6),
            stack.leadingAnchor.constraint(equalTo: contentLayoutGuide.leadingAnchor, constant: 6),
            stack.trailingAnchor.constraint(equalTo: contentLayoutGuide.trailingAnchor, constant: -6),
            stack.bottomAnchor.constraint(equalTo: contentLayoutGuide.bottomAnchor, constant: -8),
            stack.widthAnchor.constraint(equalTo: frameLayoutGuide.widthAnchor, constant: -12)
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func clear() {
        stack.arrangedSubviews.forEach { $0.removeFromSuperview() }
    }

    func addText(_ text: String, title: Bool = false, color: UIColor = .white) {
        let label = UILabel()
        label.text = text
        label.font = title ? .boldSystemFont(ofSize: 19) : .systemFont(ofSize: 15)
        label.textColor = color
        label.numberOfLines = 0
        stack.addArrangedSubview(label)
    }

    func addAction(_ title: String, handler: @escaping () -> Void) {
        var config = UIButton.Configuration.tinted()
        config.title = title
        config.baseForegroundColor = .systemTeal
        config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 10)
        let button = UIButton(configuration: config)
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        button.addAction(UIAction { _ in handler() }, for: .touchUpInside)
        stack.addArrangedSubview(button)
    }

    func addPanelHeader(_ heading: String, balance: Int) {
        let title = UILabel()
        title.text = heading
        title.font = .boldSystemFont(ofSize: 19)
        title.textColor = .white

        let wallet = UILabel()
        wallet.text = "\(balance.formatted()) space money"
        wallet.font = .systemFont(ofSize: 15)
        wallet.textColor = .systemTeal
        wallet.textAlignment = .right

        let header = UIStackView(arrangedSubviews: [title, wallet])
        header.alignment = .firstBaseline
        header.spacing = 8
        stack.addArrangedSubview(header)
    }

    func addUpgradeTrack(_ title: String, details: String, upgrade: ShipUpgrade, level: Int,
                         balance: Int, purchase: @escaping () -> Void) {
        let price = upgrade.price(at: level)
        let canAfford = price.map { balance >= $0 } ?? false
        let priceFontSize: CGFloat = (price ?? 0) >= 100 ? 8 : 10
        let name = UILabel()
        name.text = title
        name.font = .boldSystemFont(ofSize: 19)
        name.textColor = .white
        name.accessibilityValue = "\(level) of \(upgrade.maxLevel) upgrades purchased"
        stack.addArrangedSubview(name)
        addText(details, color: UIColor.white.withAlphaComponent(0.78))

        let steps = UIStackView()
        steps.distribution = .fillEqually
        for index in 0..<ShipUpgrade.engine.maxLevel {
            guard index < upgrade.maxLevel else {
                steps.addArrangedSubview(UIView())
                continue
            }
            let acquired = index < level
            let isNext = index == level
            let button = UIButton(type: .custom)
            button.isEnabled = isNext && canAfford
            button.isAccessibilityElement = isNext
            if isNext, let price {
                button.accessibilityLabel = "\(title) level \(index + 1), \(price) space money"
                button.addAction(UIAction { _ in purchase() }, for: .touchUpInside)
            }
            let square = UILabel()
            square.isUserInteractionEnabled = false
            square.isAccessibilityElement = false
            square.text = isNext ? price?.formatted() : nil
            square.textColor = canAfford ? .systemTeal : .lightGray
            square.font = .monospacedDigitSystemFont(ofSize: priceFontSize, weight: .semibold)
            square.textAlignment = .center
            square.adjustsFontSizeToFitWidth = true
            square.minimumScaleFactor = 0.65
            square.backgroundColor = acquired ? .systemTeal : .clear
            square.layer.borderWidth = isNext ? 2 : 1
            square.layer.borderColor = (isNext && canAfford ? UIColor.systemTeal
                                         : UIColor.white.withAlphaComponent(isNext ? 0.6 : 0.25)).cgColor
            square.layer.cornerRadius = 3
            square.translatesAutoresizingMaskIntoConstraints = false
            button.addSubview(square)
            let preferredSize = square.widthAnchor.constraint(equalToConstant: 22)
            preferredSize.priority = .defaultHigh
            NSLayoutConstraint.activate([
                square.centerXAnchor.constraint(equalTo: button.centerXAnchor),
                square.centerYAnchor.constraint(equalTo: button.centerYAnchor),
                square.widthAnchor.constraint(lessThanOrEqualTo: button.widthAnchor, constant: -4),
                square.heightAnchor.constraint(equalTo: square.widthAnchor),
                preferredSize
            ])
            steps.addArrangedSubview(button)
        }
        steps.heightAnchor.constraint(equalToConstant: 44).isActive = true
        stack.addArrangedSubview(steps)
    }
}

final class CargoView: ScrollPanelView {
    struct OfferPlacement: Equatable {
        let id: UUID
        let rotation: Int
    }

    enum Selection: Equatable {
        case inventory
        case offer(OfferPlacement)
        case stored(UUID, Int, pendingOffer: OfferPlacement? = nil)

        var pendingOffer: OfferPlacement? {
            switch self {
            case .inventory: return nil
            case .offer(let offer): return offer
            case .stored(_, _, let offer): return offer
            }
        }
    }

    var selection = Selection.inventory
    private(set) var displayedOfferID: UUID?
    private(set) weak var gridScroll: UIScrollView?
    private var expiryCountdown: (deadline: Date, label: UILabel)?

    override init() {
        super.init()
        let fitsConsole = contentLayoutGuide.heightAnchor.constraint(equalTo: frameLayoutGuide.heightAnchor)
        fitsConsole.priority = .defaultLow
        NSLayoutConstraint.activate([
            contentLayoutGuide.heightAnchor.constraint(greaterThanOrEqualTo: frameLayoutGuide.heightAnchor),
            fitsConsole
        ])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func render(scene: GameScene, notice: String? = nil) {
        let horizontalOffset = gridScroll?.contentOffset.x ?? 0
        clear()
        expiryCountdown = nil
        let progress = scene.progress
        let now = scene.gameDate
        let currentOffer = progress.availableCargoOffer(at: now)
        displayedOfferID = currentOffer?.id
        let bay = progress.bay
        addPanelHeader("Cargo", balance: progress.balance)
        if let notice { addText(notice, color: .systemYellow) }

        let cellSize: CGFloat = 22
        var placement: (definition: BrickDefinition, rotation: Int, bay: CargoBay)?
        var storedPreview: UIView?
        var selectedID: UUID?
        var selectedDeliveryID: UUID?
        switch selection {
        case .inventory:
            if progress.isCargoLoadingBlocked {
                addText("Eris blocks new cargo. Deliver or discard it to collect again.", color: .systemYellow)
            } else if progress.canCollect(at: now) {
                addAction("Collect Brick") { [weak scene] in
                    scene?.collectCargo()
                }
            }

        case .offer(let draft):
            if let offer = currentOffer, offer.id == draft.id,
               let definition = BrickCatalog.byDestination[offer.destination] {
                placement = (definition, draft.rotation, bay)
                let remaining = offer.rerollsRemaining(allowance: progress.level(.rerolls))
                let reroll = rerollButton(remaining: remaining) { [weak scene] in
                    scene?.rerollCargo(draft.id)
                }
                let close = iconButton("xmark", label: "Deselect brick") { [weak scene] in
                    scene?.deselectCargo()
                }
                addBrickHeader(definition, payout: offer.payout, scene: scene, trailing: [reroll, close])
                if let window = definition.collectionWindow { addText(window.note) }
            }

        case .stored(let id, let rotation, let pendingOffer):
            if let brick = progress.cargo.first(where: { $0.id == id }) {
                selectedID = id
                let canMove = brick.definition.canMoveAfterPlacement
                if canMove {
                    let movingBay = CargoBay(level: progress.level(.cargo), bricks: progress.cargo, excluding: id)
                    placement = (brick.definition, rotation, movingBay)
                }
                if let pendingOffer, pendingOffer.id == currentOffer?.id {
                    let shape = brick.definition.rotations.count == 1
                        ? brick.placedShape : brick.definition.rotations[rotation]
                    storedPreview = footprint(brick.definition, shape: shape, cellSize: 14, selected: true)
                }
                let trash = iconButton("trash", label: "Discard brick", tint: .systemRed) { [weak scene] in
                    scene?.confirmDiscard(id)
                }
                let close = iconButton("xmark", label: "Deselect brick") { [weak scene] in
                    scene?.deselectCargo()
                }
                if progress.canDeliver(brick, at: now) { selectedDeliveryID = id }
                addBrickHeader(brick.definition, payout: brick.payout, scene: scene, trailing: [trash, close],
                               allowsRotation: canMove, expiresAt: brick.expiresAt)
                if !canMove, let rule = brick.definition.ruleDescription { addText(rule) }
            }
        }

        if let placement {
            if expiryCountdown == nil, let rule = placement.definition.ruleDescription { addText(rule) }
            if !placement.bay.canFit(placement.definition) {
                addText("This brick cannot fit in the current arrangement.", color: .systemYellow)
            }
        }
        if let storedPreview { stack.addArrangedSubview(storedPreview) }

        let columns = max(bay.width, (bay.occupancy.keys.map(\.x).max() ?? -1) + 1)
        let rows = max(bay.height, (bay.occupancy.keys.map(\.y).max() ?? -1) + 1)
        if columns > bay.width || rows > bay.height {
            addText("Move or deliver overflow cargo to clear the extra space.")
        }
        let scroll = UIScrollView()
        scroll.accessibilityLabel = "Cargo grid"
        scroll.translatesAutoresizingMaskIntoConstraints = false
        let grid = UIView()
        grid.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(grid)

        let sidebar: UIView
        if let draft = selection.pendingOffer, let offer = currentOffer, offer.id == draft.id,
           let definition = BrickCatalog.byDestination[offer.destination] {
            sidebar = footprint(definition, shape: definition.rotations[draft.rotation], cellSize: cellSize,
                                selected: selection == .offer(draft))
        } else {
            sidebar = makeCargoList(progress.cargo)
        }
        let cargoRow = UIStackView(arrangedSubviews: [scroll, sidebar])
        cargoRow.alignment = .top
        cargoRow.spacing = 8
        cargoRow.translatesAutoresizingMaskIntoConstraints = false
        let cargoArea = UIView()
        cargoArea.addSubview(cargoRow)
        stack.addArrangedSubview(cargoArea)
        let preferredGridWidth = scroll.widthAnchor.constraint(equalTo: grid.widthAnchor)
        preferredGridWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            cargoRow.centerXAnchor.constraint(equalTo: cargoArea.centerXAnchor),
            cargoRow.centerYAnchor.constraint(equalTo: cargoArea.centerYAnchor),
            cargoRow.leadingAnchor.constraint(greaterThanOrEqualTo: cargoArea.leadingAnchor),
            cargoRow.trailingAnchor.constraint(lessThanOrEqualTo: cargoArea.trailingAnchor),
            cargoRow.topAnchor.constraint(greaterThanOrEqualTo: cargoArea.topAnchor),
            cargoRow.bottomAnchor.constraint(lessThanOrEqualTo: cargoArea.bottomAnchor),
            sidebar.widthAnchor.constraint(equalToConstant: 110),
            preferredGridWidth,
            grid.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            grid.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            grid.leadingAnchor.constraint(equalTo: scroll.contentLayoutGuide.leadingAnchor),
            grid.trailingAnchor.constraint(equalTo: scroll.contentLayoutGuide.trailingAnchor),
            grid.widthAnchor.constraint(equalToConstant: CGFloat(columns) * cellSize),
            scroll.heightAnchor.constraint(equalToConstant: CGFloat(rows) * cellSize),
            grid.heightAnchor.constraint(equalTo: scroll.heightAnchor)
        ])

        for brick in progress.cargo {
            let shape = brick.placedShape
            let origin = brick.anchor - shape.anchorOffset
            let piece = BrickShapeView(shape: shape, color: UIColor(brick.definition.color),
                                       cellSize: cellSize, selected: brick.id == selectedID,
                                       deliverable: progress.canDeliver(brick, at: now))
            piece.frame.origin = CGPoint(x: CGFloat(origin.x) * cellSize,
                                         y: CGFloat(rows - origin.y - shape.height) * cellSize)
            grid.addSubview(piece)
        }
        for y in (0..<rows).reversed() {
            for x in 0..<columns {
                let cell = CargoCell(x: x, y: y)
                let brick = bay.occupancy[cell]
                guard brick != nil || (x < bay.width && y < bay.height) else { continue }
                let valid = placement.map { $0.bay.permits($0.definition, rotation: $0.rotation, at: cell) } ?? false
                let tile = UIButton(type: .system)
                tile.frame = cargoCellFrame(cell, rows: rows, cellSize: cellSize)
                if brick == nil {
                    tile.backgroundColor = UIColor.white.withAlphaComponent(0.11)
                    tile.layer.borderWidth = 0.5
                    tile.layer.borderColor = UIColor.black.cgColor
                }
                if valid {
                    let marker = anchorMarker(in: tile.bounds)
                    tile.addSubview(marker)
                    addCargoPulse(on: marker.layer, keyPath: "opacity", from: 1.0, to: 0.08)
                } else if let brick, brick.anchor == cell {
                    tile.setTitle(String(brick.definition.name.prefix(2)), for: .normal)
                    tile.setTitleColor(.black, for: .normal)
                    tile.titleLabel?.font = .monospacedSystemFont(ofSize: 9, weight: .bold)
                }
                let name = brick?.definition.name ?? "Empty"
                tile.accessibilityLabel = "\(name), column \(x + 1), row \(y + 1)"
                if let brick, brick.anchor == cell, progress.canDeliver(brick, at: now) {
                    tile.accessibilityValue = "Ready to deliver"
                }
                tile.accessibilityHint = valid ? "Places the selected brick" : nil
                tile.addAction(UIAction { [weak scene] _ in scene?.tapCargoCell(cell, brick: brick?.id) }, for: .touchUpInside)
                grid.addSubview(tile)
            }
        }
        scroll.contentOffset.x = horizontalOffset
        gridScroll = scroll
        if let selectedDeliveryID {
            addAction("Deliver Brick") { [weak scene] in scene?.deliver(selectedDeliveryID) }
        }
    }

    private func makeCargoList(_ cargo: [CargoBrick]) -> UIStackView {
        let list = UIStackView()
        list.axis = .vertical
        list.spacing = 4
        let title = UILabel()
        title.text = "Cargo contents"
        title.font = .systemFont(ofSize: 13, weight: .semibold)
        title.textColor = .white
        title.numberOfLines = 0
        title.accessibilityTraits.insert(.header)
        list.addArrangedSubview(title)

        if cargo.isEmpty {
            let empty = UILabel()
            empty.text = "Empty"
            empty.font = .systemFont(ofSize: 13)
            empty.textColor = .lightGray
            list.addArrangedSubview(empty)
        }

        let counts = Dictionary(grouping: cargo, by: \.destination).mapValues(\.count)
        for definition in BrickCatalog.bricks.sorted(by: { $0.name < $1.name }) {
            guard let count = counts[definition.destination] else { continue }
            let row = UILabel()
            row.text = "\(count)× \(definition.name)"
            row.font = .systemFont(ofSize: 13)
            row.textColor = UIColor(definition.color)
            row.numberOfLines = 0
            list.addArrangedSubview(row)
        }
        return list
    }

    private func addBrickHeader(_ definition: BrickDefinition, payout: Int, scene: GameScene,
                                trailing: [UIView], allowsRotation: Bool = true,
                                expiresAt: Date? = nil) {
        let name = UILabel()
        name.text = definition.name
        name.font = .boldSystemFont(ofSize: 19)
        name.textColor = UIColor(definition.color)
        name.numberOfLines = 0

        let details = UIStackView(arrangedSubviews: [name])
        details.axis = .vertical
        details.spacing = 2
        let quote = UILabel()
        quote.text = "Delivery reward: \(payout.formatted()) space money"
        quote.textColor = .white
        quote.font = .systemFont(ofSize: 15)
        quote.numberOfLines = 0
        details.addArrangedSubview(quote)

        if let expiresAt {
            let countdown = UILabel()
            countdown.textColor = .systemYellow
            countdown.font = .systemFont(ofSize: 15)
            countdown.numberOfLines = 0
            details.addArrangedSubview(countdown)
            expiryCountdown = (expiresAt, countdown)
            updateExpiryCountdown(at: scene.gameDate)
        }

        var controls: [UIView] = [details]
        let rotations = definition.rotations.count
        if allowsRotation, rotations > 1 {
            controls.append(iconButton("rotate.right", label: "Rotate brick clockwise") { [weak scene] in
                scene?.rotateCargoClockwise(count: rotations)
            })
        }
        let header = UIStackView(arrangedSubviews: controls + trailing)
        header.alignment = .top
        stack.addArrangedSubview(header)
    }

    func updateExpiryCountdown(at now: Date) {
        guard let expiryCountdown else { return }
        let remaining = Int(max(0, expiryCountdown.deadline.timeIntervalSince(now)).rounded(.up))
        let text = "Expires in \(formatTime(remaining))"
        if expiryCountdown.label.text != text { expiryCountdown.label.text = text }
    }

    private func rerollButton(remaining: Int, action: @escaping () -> Void) -> UIButton {
        let label = remaining > 0 ? "Reroll brick" : "Skip today’s brick"
        let button = iconButton("dice", label: label, action: action)
        button.accessibilityValue = "\(remaining) rerolls remaining"

        let badge = button.addCountBadge()
        badge.text = String(remaining)
        if remaining == 0 {
            badge.backgroundColor = .darkGray
            badge.textColor = .white
        }
        return button
    }

    private func iconButton(_ symbol: String, label: String, tint: UIColor = .white,
                            action: @escaping () -> Void) -> UIButton {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: symbol), for: .normal)
        button.tintColor = tint
        button.accessibilityLabel = label
        button.widthAnchor.constraint(equalToConstant: 44).isActive = true
        button.heightAnchor.constraint(equalToConstant: 44).isActive = true
        button.addAction(UIAction { _ in action() }, for: .touchUpInside)
        return button
    }

    private func footprint(_ definition: BrickDefinition, shape: CargoShape, cellSize: CGFloat,
                           selected: Bool = false) -> UIView {
        let piece = BrickShapeView(shape: shape, color: UIColor(definition.color), cellSize: cellSize,
                                   selected: selected)
        piece.translatesAutoresizingMaskIntoConstraints = false
        piece.widthAnchor.constraint(equalToConstant: piece.bounds.width).isActive = true
        piece.heightAnchor.constraint(equalToConstant: piece.bounds.height).isActive = true
        piece.addSubview(anchorMarker(in: cargoCellFrame(shape.anchorOffset, rows: shape.height, cellSize: cellSize)))
        piece.isAccessibilityElement = true
        piece.accessibilityLabel = "\(definition.name) shape"
        piece.accessibilityValue = "\(shape.width) columns by \(shape.height) rows"
        if selected { piece.accessibilityTraits.insert(.selected) }
        let column = UIStackView(arrangedSubviews: [piece])
        column.axis = .vertical
        column.alignment = .center
        return column
    }

    private func anchorMarker(in cell: CGRect) -> UIView {
        let marker = UIView(frame: CGRect(x: cell.midX - 4, y: cell.midY - 4, width: 8, height: 8))
        marker.backgroundColor = .white
        marker.layer.cornerRadius = 4
        marker.layer.borderWidth = 1
        marker.layer.borderColor = UIColor.darkGray.cgColor
        marker.isUserInteractionEnabled = false
        return marker
    }
}

private func cargoCellFrame(_ cell: CargoCell, rows: Int, cellSize: CGFloat) -> CGRect {
    CGRect(x: CGFloat(cell.x) * cellSize, y: CGFloat(rows - 1 - cell.y) * cellSize,
           width: cellSize, height: cellSize)
}

private func addCargoPulse(on layer: CALayer, keyPath: String, from start: Any, to end: Any) {
    guard !UIAccessibility.isReduceMotionEnabled else { return }
    let pulse = CABasicAnimation(keyPath: keyPath)
    pulse.fromValue = start
    pulse.toValue = end
    pulse.duration = 1.5
    pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
    pulse.autoreverses = true
    pulse.repeatCount = .infinity
    layer.add(pulse, forKey: "cargoPulse")
}

private final class BrickShapeView: UIView {
    private let shape: CargoShape
    private let color: UIColor
    private let cellSize: CGFloat
    private let selected: Bool
    private lazy var outline: CGPath = makeOutline()

    init(shape: CargoShape, color: UIColor, cellSize: CGFloat, selected: Bool = false,
         deliverable: Bool = false) {
        self.shape = shape
        self.color = color
        self.cellSize = cellSize
        self.selected = selected
        super.init(frame: CGRect(x: 0, y: 0, width: CGFloat(shape.width) * cellSize,
                                 height: CGFloat(shape.height) * cellSize))
        isOpaque = false
        isUserInteractionEnabled = false
        backgroundColor = .clear
        if deliverable { addDeliveryOutline() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        context.setFillColor(color.cgColor)
        context.setShouldAntialias(false)
        for cell in shape.cells {
            context.fill(cargoCellFrame(cell, rows: shape.height, cellSize: cellSize))
        }
        context.setShouldAntialias(true)
        context.setStrokeColor((selected ? UIColor.white : UIColor.black.withAlphaComponent(0.65)).cgColor)
        context.setLineWidth(selected ? 3 : 1.5)
        context.setLineCap(.square)
        context.addPath(outline)
        context.strokePath()
    }

    private func makeOutline() -> CGPath {
        let path = CGMutablePath()
        for cell in shape.cells {
            let frame = cargoCellFrame(cell, rows: shape.height, cellSize: cellSize)
            for offset in CargoCell.edgeOffsets where !shape.cells.contains(cell + offset) {
                if offset.x != 0 {
                    let x = offset.x > 0 ? frame.maxX : frame.minX
                    path.move(to: CGPoint(x: x, y: frame.minY))
                    path.addLine(to: CGPoint(x: x, y: frame.maxY))
                } else {
                    let y = offset.y > 0 ? frame.minY : frame.maxY
                    path.move(to: CGPoint(x: frame.minX, y: y))
                    path.addLine(to: CGPoint(x: frame.maxX, y: y))
                }
            }
        }
        return path
    }

    private func addDeliveryOutline() {
        let highlight = CAShapeLayer()
        highlight.frame = bounds
        highlight.path = outline
        highlight.fillColor = nil
        highlight.strokeColor = UIColor.white.cgColor
        highlight.lineWidth = 5
        highlight.lineCap = .square

        // Center the stroke on the outline and keep only the part within occupied cells.
        let footprint = CGMutablePath()
        footprint.addRects(shape.cells.map { cargoCellFrame($0, rows: shape.height, cellSize: cellSize) })
        let mask = CAShapeLayer()
        mask.frame = highlight.bounds
        mask.path = footprint
        mask.fillColor = UIColor.black.cgColor
        highlight.mask = mask
        layer.addSublayer(highlight)
        addCargoPulse(on: highlight, keyPath: "strokeColor", from: UIColor.white.cgColor, to: UIColor.gray.cgColor)
    }
}
