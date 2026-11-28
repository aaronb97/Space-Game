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

    func addAction(_ title: String, enabled: Bool = true, handler: @escaping () -> Void) {
        var config = UIButton.Configuration.tinted()
        config.title = title
        config.baseForegroundColor = .systemTeal
        config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 10)
        let button = UIButton(configuration: config)
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        button.isEnabled = enabled
        button.addAction(UIAction { _ in handler() }, for: .touchUpInside)
        stack.addArrangedSubview(button)
    }
}

final class CargoView: ScrollPanelView {
    enum Selection: Equatable {
        case inventory(UUID?)
        case offer(UUID, Int)
        case move(UUID, Int)
    }

    var selection = Selection.inventory(nil)
    private weak var gridScroll: UIScrollView?

    func render(scene: GameScene, notice: String? = nil) {
        let horizontalOffset = gridScroll?.contentOffset.x ?? 0
        clear()
        let progress = scene.progress
        let bay = progress.bay
        let colors: [UIColor] = [.systemBlue, .systemOrange, .systemPurple, .systemGreen, .systemPink, .systemIndigo, .systemBrown]
        let cargoColors = Dictionary(uniqueKeysWithValues: progress.cargo.enumerated().map { ($0.element.id, colors[$0.offset % colors.count]) })
        addText("Cargo · \(Self.size(bay.width, bay.height))", title: true)
        if let notice { addText(notice, color: .systemYellow) }

        var placement: (definition: BrickDefinition, rotation: Int, bay: CargoBay)?
        var selectedID: UUID?
        switch selection {
        case .inventory(let id):
            if progress.canCollect(at: Date()) {
                addAction(scene.currentCargoOffer == nil ? "Collect Brick" : "Resume brick placement") { [weak scene] in
                    scene?.collectCargo()
                }
            }
            selectedID = id
            if let brick = progress.cargo.first(where: { $0.id == id }) {
                describe(brick.definition, rotation: brick.rotation, scene: scene)
                if progress.flight == nil && progress.dockedAt == brick.destination {
                    addAction("Deliver for \(progress.reward(for: brick.definition))") { [weak scene] in scene?.deliver(brick.id) }
                }
                addAction("Move brick") { [weak scene] in scene?.editCargo(.move(brick.id, brick.rotation)) }
                addAction("Discard brick") { [weak scene] in scene?.confirmDiscard(brick.id) }
            } else {
                addText(progress.cargo.isEmpty ? "Your hold is empty." : "Select a brick to view its delivery details.")
            }

        case .offer(let id, let rotation):
            if let offer = scene.currentCargoOffer, offer.id == id,
               let definition = BrickCatalog.byDestination[offer.destination] {
                placement = (definition, rotation, bay)
                describe(definition, rotation: rotation, scene: scene)
                addAction("Reroll (\(2 - offer.rerollsUsed) left)", enabled: offer.rerollsUsed < 2) { [weak scene] in
                    scene?.rerollCargo(id)
                }
                addAction("View stored cargo") { [weak scene] in scene?.editCargo(.inventory(nil)) }
            }

        case .move(let id, let rotation):
            if let brick = progress.cargo.first(where: { $0.id == id }) {
                selectedID = id
                let movingBay = CargoBay(level: progress.level(.cargo), bricks: progress.cargo, excluding: id)
                placement = (brick.definition, rotation, movingBay)
                describe(brick.definition, rotation: rotation, scene: scene)
                addAction("Cancel move") { [weak scene] in scene?.editCargo(.inventory(id)) }
            }
        }

        if let placement {
            if placement.definition.rotations.count > 1 {
                addAction("Rotate brick") { [weak scene] in scene?.rotateCargo(count: placement.definition.rotations.count) }
            }
            if !placement.bay.canFit(placement.definition) {
                addText("This brick cannot fit in the current arrangement.", color: .systemYellow)
            } else {
                addText("Tap a highlighted cell to place the brick at its marked anchor.")
            }
            stack.addArrangedSubview(footprint(placement.definition.rotations[placement.rotation]))
        }

        let scroll = UIScrollView()
        scroll.accessibilityLabel = "Cargo grid"
        scroll.translatesAutoresizingMaskIntoConstraints = false
        let grid = UIStackView()
        grid.axis = .vertical
        grid.spacing = 1
        grid.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(grid)
        stack.addArrangedSubview(scroll)
        let compact = scroll.contentLayoutGuide.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor)
        compact.priority = .defaultHigh
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor),
            grid.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor),
            grid.leadingAnchor.constraint(greaterThanOrEqualTo: scroll.contentLayoutGuide.leadingAnchor),
            grid.trailingAnchor.constraint(lessThanOrEqualTo: scroll.contentLayoutGuide.trailingAnchor),
            grid.centerXAnchor.constraint(equalTo: scroll.contentLayoutGuide.centerXAnchor),
            compact,
            scroll.heightAnchor.constraint(equalToConstant: CGFloat(bay.height * 44 + bay.height - 1))
        ])
        for y in (0..<bay.height).reversed() {
            let row = UIStackView()
            row.spacing = 1
            grid.addArrangedSubview(row)
            for x in 0..<bay.width {
                let cell = CargoCell(x: x, y: y)
                let brick = bay.occupancy[cell]
                let valid = placement.map { $0.bay.permits($0.definition, rotation: $0.rotation, at: cell) } ?? false
                let tile = UIButton(type: .system)
                tile.widthAnchor.constraint(equalToConstant: 44).isActive = true
                tile.heightAnchor.constraint(equalToConstant: 44).isActive = true
                tile.layer.cornerRadius = 3
                let base = brick.flatMap { cargoColors[$0.id] }
                tile.backgroundColor = base?.withAlphaComponent(0.67) ?? UIColor.white.withAlphaComponent(0.09)
                if let brick, brick.anchor == cell {
                    tile.setTitle(String(brick.definition.name.prefix(2)), for: .normal)
                    tile.setTitleColor(.white, for: .normal)
                    tile.titleLabel?.font = .monospacedSystemFont(ofSize: 12, weight: .semibold)
                }
                let isSelected = brick.map { $0.id == selectedID } ?? false
                tile.layer.borderWidth = valid || isSelected ? 2 : 0
                tile.layer.borderColor = (valid ? UIColor.systemTeal : .white).cgColor
                let name = brick?.definition.name ?? "Empty"
                tile.accessibilityLabel = "\(name), column \(x + 1), row \(y + 1)"
                tile.accessibilityHint = valid ? "Places the selected brick" : nil
                tile.addAction(UIAction { [weak scene] _ in scene?.tapCargoCell(cell, brick: brick?.id) }, for: .touchUpInside)
                row.addArrangedSubview(tile)
            }
        }
        scroll.contentOffset.x = horizontalOffset
        gridScroll = scroll
    }

    private func describe(_ definition: BrickDefinition, rotation: Int, scene: GameScene) {
        let shape = definition.rotations[rotation]
        addText("\(definition.name) · \(Self.size(shape.width, shape.height))", title: true)
        let range = scene.reachableBodies.contains(definition.destination) ? "" : " · Out of radar range"
        let payout = scene.progress.reward(for: definition)
        addText("Deliver to \(definition.destination) for \(payout)\(range)")
        if payout > definition.baseReward { addText("Includes the first-delivery bonus", color: .systemTeal) }
        if let rule = definition.ruleDescription { addText(rule) }
    }

    private func footprint(_ shape: CargoShape) -> UIView {
        let column = UIStackView()
        column.axis = .vertical
        column.alignment = .center
        column.spacing = 2
        column.accessibilityLabel = "Brick shape"
        for y in (0..<shape.height).reversed() {
            let row = UIStackView()
            row.spacing = 2
            for x in 0..<shape.width {
                let cell = CargoCell(x: x, y: y)
                let square = UIView()
                square.backgroundColor = shape.cells.contains(cell) ? .systemTeal : .clear
                if cell == shape.anchorOffset { square.backgroundColor = .white }
                square.widthAnchor.constraint(equalToConstant: 14).isActive = true
                square.heightAnchor.constraint(equalToConstant: 14).isActive = true
                row.addArrangedSubview(square)
            }
            column.addArrangedSubview(row)
        }
        return column
    }

    static func size(_ width: Int, _ height: Int) -> String {
        "\((Double(width) / 2).formatted()) × \((Double(height) / 2).formatted())"
    }
}
