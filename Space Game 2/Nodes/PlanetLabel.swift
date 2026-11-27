import SpriteKit
import UIKit

final class PlanetLabel: SKLabelNode {
    unowned let planet: Planet
    let localBounds: CGRect

    init(planet: Planet) {
        self.planet = planet
        let font = UIFont(name: "Courier", size: 12) ?? .monospacedSystemFont(ofSize: 12, weight: .regular)
        let width = (planet.destination.name as NSString).size(withAttributes: [.font: font]).width
        localBounds = CGRect(x: -width / 2, y: font.descender, width: width, height: font.lineHeight)
        super.init()

        text = planet.destination.name
        color = .white
        fontName = font.fontName
        fontSize = font.pointSize
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
