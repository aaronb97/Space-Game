import SpriteKit
import UIKit

final class Planet: SKShapeNode {
    let destination: OrbitCatalog.Destination
    var radius: Double { destination.radius }
    private(set) var distance = 0.0

    init(destination: OrbitCatalog.Destination) {
        self.destination = destination
        super.init()

        path = CGPath(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2), transform: nil)
        let color = UIColor(destination.color)
        fillColor = color
        strokeColor = color
        name = destination.name
    }

    func calculateDistance() {
        // SpriteKit stores the destination center relative to the ship, in kilometers.
        distance = max(0, hypot(position.x, position.y) - radius)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
