import SceneKit

/// A camera-facing nameplate at the depth of its planet.
final class RadarLabel: SCNNode {
  private let plateSize: CGSize

  init(name: String) {
    let text = name as NSString
    let attributes: [NSAttributedString.Key: Any] = [
      .font: UIFont.monospacedSystemFont(ofSize: 12, weight: .semibold),
      .foregroundColor: UIColor.white,
      .strokeColor: UIColor.black.withAlphaComponent(0.8), .strokeWidth: -2,
    ]
    plateSize = CGSize(width: ceil(text.size(withAttributes: attributes).width) + 4, height: 18)
    super.init()
    let plate = SCNPlane(width: plateSize.width, height: plateSize.height)
    let material = SCNMaterial()
    material.diffuse.contents = UIGraphicsImageRenderer(size: plateSize).image { _ in
      text.draw(at: CGPoint(x: 2, y: 1), withAttributes: attributes)
    }
    material.lightingModel = .constant
    material.writesToDepthBuffer = false
    plate.materials = [material]
    geometry = plate
    opacity = 0
    isHidden = true
  }

  required init?(coder: NSCoder) { fatalError() }

  private struct Disc {
    let center: CGPoint
    let radius: CGFloat
    let distance: Float

    func intersects(_ rect: CGRect) -> Bool {
      let dx = center.x - max(rect.minX, min(rect.maxX, center.x))
      let dy = center.y - max(rect.minY, min(rect.maxY, center.y))
      return dx * dx + dy * dy <= radius * radius
    }
  }

  static func layout(
    bodies: [RadarView.Body], eye: SCNNode, viewport: CGSize,
    rocket: SIMD3<Float>, rocketRadius: Float, docked: String?, active: Bool, elapsed: Float
  ) {
    guard viewport.width > 0, viewport.height > 0, let camera = eye.camera else { return }
    guard active || bodies.contains(where: { $0.unidentifiedOpacity != nil || !$0.label.isHidden })
    else { return }

    let origin = eye.simdPosition
    let orientation = eye.simdOrientation
    let focal = Float(viewport.height / 2) / tan(Float(camera.fieldOfView) * .pi / 360)
    let window = CGRect(origin: .zero, size: viewport)
    let central = window.insetBy(dx: viewport.width / 8, dy: viewport.height / 8)

    func project(_ position: SIMD3<Float>, radius: Float) -> (Disc, Float)? {
      let offset = position - origin
      let local = orientation.inverse.act(offset)
      let depth = -local.z
      guard depth >= Float(camera.zNear), depth < Float(camera.zFar) else { return nil }
      let scale = focal / depth
      let center = CGPoint(
        x: window.midX + CGFloat(local.x * scale),
        y: window.midY - CGFloat(local.y * scale))
      return (
        Disc(center: center, radius: CGFloat(radius * scale), distance: simd_length(offset)), scale
      )
    }

    let contacts = bodies.map { body in
      (
        body: body, position: body.orbit.simdPosition,
        radius: body.globe == nil
          ? 0
          : body.radius
            * (body.destination.type == "Star" ? RadarArtwork.solarHaloRadius : 1)
      )
    }
    let spheres = contacts.filter { $0.body.globe != nil }
    let discs = spheres.compactMap { sphere in
      project(sphere.position, radius: sphere.radius).map { (sphere.body, $0.0) }
    }
    let rocketDisc = project(rocket, radius: rocketRadius)?.0
    var candidates: [(body: RadarView.Body, frame: CGRect, distance: Float)] = []
    for contact in contacts {
      let body = contact.body
      let label = body.label
      guard let (disc, scale) = project(contact.position, radius: contact.radius),
        central.contains(disc.center)
      else {
        label.opacity = 0
        label.isHidden = true
        continue
      }
      let frame = CGRect(
        x: disc.center.x - label.plateSize.width / 2,
        y: min(window.maxY - label.plateSize.height, disc.center.y + disc.radius + 4),
        width: label.plateSize.width, height: label.plateSize.height)
      label.simdPosition =
        contact.position
        - eye.simdWorldUp * Float(frame.midY - disc.center.y) / scale
      label.simdOrientation = orientation
      label.simdScale = SIMD3(repeating: 1 / scale)
      guard active || body.unidentifiedOpacity != nil else { continue }

      if body.destination.type == "Moon" {
        guard
          let parent = spheres.first(where: { $0.body.destination.name == body.destination.system }
          ),
          simd_distance(parent.position, contact.position)
            > 0.25 * min(disc.distance, simd_distance(origin, parent.position))
        else { continue }
      }
      if body.destination.type == "Star",
        disc.distance < Float(0.95 * 30 * AU / RadarView.kilometersPerUnit)
      {
        continue
      }

      let ray = (contact.position - origin) / disc.distance
      let occulted = spheres.contains { other in
        guard other.body.label !== label else { return false }
        // Closest point on the finite eye-to-body segment, including the Sun's halo.
        let along = min(disc.distance, max(0, simd_dot(other.position - origin, ray)))
        return simd_distance_squared(other.position - origin, ray * along) < other.radius
          * other.radius
      }
      guard !occulted,
        !discs.contains(where: { other, foreground in
          other.label !== label
            && (foreground.distance < disc.distance || other.destination.type == "Star")
            && foreground.intersects(frame)
        })
      else { continue }
      if let rocketDisc, rocketDisc.distance < disc.distance, rocketDisc.intersects(frame) {
        continue
      }
      candidates.append((body, frame, disc.distance))
    }

    candidates.sort { lhs, rhs in
      let a = lhs.body.destination.name
      let b = rhs.body.destination.name
      if (a == docked) != (b == docked) { return a == docked }
      let leftOpacity = lhs.body.unidentifiedOpacity ?? 1
      let rightOpacity = rhs.body.unidentifiedOpacity ?? 1
      if leftOpacity != rightOpacity { return leftOpacity > rightOpacity }
      return (lhs.distance, a) < (rhs.distance, b)
    }
    var occupied: [CGRect] = []
    var accepted = Set<String>()
    for candidate in candidates where !occupied.contains(where: { $0.intersects(candidate.frame) })
    {
      occupied.append(candidate.frame)
      accepted.insert(candidate.body.destination.name)
    }
    for body in bodies {
      let label = body.label
      let step = CGFloat(elapsed / 0.15)
      label.opacity =
        accepted.contains(body.destination.name)
        ? min(CGFloat(body.unidentifiedOpacity ?? 1), label.opacity + step)
        : max(0, label.opacity - step)
      label.isHidden = label.opacity == 0
    }
  }
}
