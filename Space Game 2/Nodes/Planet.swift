import SpriteKit
import UIKit

final class Planet: SKShapeNode {
  let destination: OrbitCatalog.Destination
  var radius: Double { destination.radius }
  var visibleRadiusMultiplier: Double {
    destination.type == "Star" ? Double(RadarArtwork.solarHaloRadius) : 1
  }

  init(destination: OrbitCatalog.Destination) {
    self.destination = destination
    super.init()

    path = CGPath(
      ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2),
      transform: nil)
    let color = UIColor(destination.color)
    fillColor = destination.type == "Star" ? .white : color
    strokeColor = fillColor
    lineWidth = 0
    name = destination.name

    if destination.type == "Star" {
      let diameter = 2 * radius * visibleRadiusMultiplier
      let halo = SKSpriteNode(texture: SKTexture(image: RadarArtwork.solarHaloImage(color: color)))
      halo.size = CGSize(width: diameter, height: diameter)
      halo.blendMode = .add
      halo.zPosition = 0.5
      addChild(halo)
    }
  }

  required init?(coder: NSCoder) {
    fatalError("init(coder:) has not been implemented")
  }
}
