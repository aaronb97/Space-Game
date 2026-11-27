import SpriteKit
import UIKit

final class Planet: SKShapeNode {
    let destination: OrbitCatalog.Destination
    var radius: Double { destination.radius }

    init(destination: OrbitCatalog.Destination) {
        self.destination = destination
        super.init()

        path = CGPath(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2), transform: nil)
        let color = UIColor(destination.color)
        fillColor = color
        strokeColor = color
        lineWidth = 0
        name = destination.name
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
