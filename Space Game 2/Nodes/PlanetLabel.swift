import SpriteKit
import UIKit

final class PlanetLabel: SKLabelNode {
  unowned let planet: Planet
  private let nameBounds: CGRect
  private let unidentifiedBounds: CGRect

  var localBounds: CGRect { text == Radar.unidentifiedLabel ? unidentifiedBounds : nameBounds }

  init(planet: Planet) {
    self.planet = planet
    let font =
      UIFont(name: "Courier", size: 12) ?? .monospacedSystemFont(ofSize: 12, weight: .regular)
    func bounds(for text: String) -> CGRect {
      let width = (text as NSString).size(withAttributes: [.font: font]).width
      return CGRect(x: -width / 2, y: font.descender, width: width, height: font.lineHeight)
    }
    nameBounds = bounds(for: planet.destination.name)
    unidentifiedBounds = bounds(for: Radar.unidentifiedLabel)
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
