import SpriteKit

final class PlanetLabel: SKLabelNode {
    unowned let planet: Planet

    init(planet: Planet) {
        self.planet = planet
        super.init()

        text = planet.destination.name
        color = .white
        fontName = "Courier"
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
