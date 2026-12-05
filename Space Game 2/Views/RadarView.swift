import SceneKit

final class RadarView: UIView {
  struct Body {
    let destination: OrbitCatalog.Destination
    let radius: Float
    let globe: SCNNode?
    var unidentifiedOpacity: Double?
    let orbit: SCNNode
    let label: RadarLabel

    var cameraClearanceRadius: Float {
      let shipHeight = Float(MapCamera.rocketSizeKilometers.height / RadarView.kilometersPerUnit)
      return radius + min(radius * 0.02, shipHeight * 0.15)
    }
  }

  // Scene units are Earth radii. Subtract the ship's position in Double before
  // converting to Float, so a ship landed on a distant moon stays stable.
  static let kilometersPerUnit = 6371.0

  static func vector(_ point: SpacePoint) -> SIMD3<Float> {
    let v = point.vector / kilometersPerUnit
    return SIMD3<Float>(SIMD3(v.x, v.z, -v.y))
  }

  private let space = SCNView()
  private let world = SCNScene()
  private let eye = SCNNode()
  private let lens = SCNCamera()
  private let sky = RadarArtwork.sky()
  private let rocket = RadarRocket()
  private let sunlight = SCNNode()
  private let returnButton = UIButton(type: .system)
  private let onResetZoom: () -> Void
  private var bodies: [Body] = []
  private var cameraRoll: Float?
  private var lastDistance: (requested: Float, actual: Float)?
  private var manuallyPanned = false
  private var orbit = RadarOrbit()
  private var lastInteraction = CACurrentMediaTime()
  private var dragging = false
  private var hasWarmedUp = false

  // At the ship, perspective must project one map point to the same number
  // of kilometers as SpriteKit. Focal length is measured in logical points.
  private var baseCameraDistance: Float {
    let halfFOV = Float(lens.fieldOfView) * .pi / 360
    let focalLength = Float(max(1, bounds.height)) / (2 * tan(halfFOV))
    return focalLength * Float(MapCamera.kilometersPerPoint / Self.kilometersPerUnit)
  }

  var maximumZoomFactor: CGFloat {
    CGFloat(5_000_000 / baseCameraDistance)
  }

  init(frame: CGRect, onResetZoom: @escaping () -> Void, onReturn: @escaping () -> Void) {
    self.onResetZoom = onResetZoom
    super.init(frame: frame)
    backgroundColor = .black
    space.frame = bounds
    space.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    space.backgroundColor = .black
    space.antialiasingMode = .multisampling2X
    space.scene = world
    addSubview(space)
    eye.camera = lens
    lens.fieldOfView = 60
    lens.projectionDirection = .vertical
    space.pointOfView = eye
    for node in [eye, sky, rocket, sunlight] { world.rootNode.addChildNode(node) }

    let ambient = SCNNode()
    ambient.light = SCNLight()
    ambient.light?.type = .ambient
    ambient.light?.color = UIColor(0x999eae)
    ambient.light?.intensity = 100
    world.rootNode.addChildNode(ambient)
    sunlight.light = SCNLight()
    sunlight.light?.type = .omni
    sunlight.light?.attenuationFalloffExponent = 0
    sunlight.light?.intensity = 1100

    let drag = UIPanGestureRecognizer(target: self, action: #selector(pan))
    drag.maximumNumberOfTouches = 1
    space.addGestureRecognizer(drag)
    let tap = UITapGestureRecognizer(target: self, action: #selector(resetZoom))
    tap.numberOfTapsRequired = 2
    space.addGestureRecognizer(tap)

    returnButton.setImage(UIImage(systemName: "tv"), for: .normal)
    returnButton.tintColor = .white
    returnButton.backgroundColor = UIColor.black.withAlphaComponent(0.72)
    returnButton.layer.borderWidth = 1
    returnButton.layer.borderColor = UIColor.white.withAlphaComponent(0.55).cgColor
    returnButton.layer.cornerRadius = 23
    returnButton.accessibilityLabel = "Return to flight display"
    returnButton.addAction(UIAction { _ in onReturn() }, for: .touchUpInside)
    returnButton.translatesAutoresizingMaskIntoConstraints = false
    addSubview(returnButton)
    NSLayoutConstraint.activate([
      returnButton.centerXAnchor.constraint(equalTo: safeAreaLayoutGuide.centerXAnchor),
      returnButton.bottomAnchor.constraint(
        equalTo: safeAreaLayoutGuide.bottomAnchor, constant: -20),
      returnButton.widthAnchor.constraint(equalToConstant: 46),
      returnButton.heightAnchor.constraint(equalToConstant: 46),
    ])
    accessibilityViewIsModal = true
  }

  required init?(coder: NSCoder) { fatalError() }

  @objc private func pan(_ gesture: UIPanGestureRecognizer) {
    lastInteraction = CACurrentMediaTime()
    dragging = gesture.state == .began || gesture.state == .changed
    if dragging {
      let translation = gesture.translation(in: space)
      if translation != .zero { manuallyPanned = true }
      orbit.drag(by: translation, viewport: bounds.size)
      gesture.setTranslation(.zero, in: space)
    } else {
      let velocity = gesture.state == .ended ? gesture.velocity(in: space) : .zero
      orbit.release(velocity: velocity, viewport: bounds.size)
    }
  }

  @objc private func resetZoom() {
    orbit.release(velocity: .zero, viewport: bounds.size)
    lastInteraction = CACurrentMediaTime()
    onResetZoom()
  }

  func warmUp() {
    // Upload even the offscreen contacts, then exercise the actual view's
    // materials, pipelines and render targets before the first gesture.
    _ = space.prepare(world, shouldAbortBlock: nil)
    autoreleasepool { _ = space.snapshot() }
    hasWarmedUp = true
  }

  func resetCamera() {
    orbit = RadarOrbit()
    dragging = false
    cameraRoll = nil
    lastDistance = nil
    manuallyPanned = false
    lastInteraction = CACurrentMediaTime()
  }

  func update(
    centers: [String: SpacePoint], ship: SpacePoint, heading: SpacePoint, docked: String?,
    departure: String?, destination: String?, mapHeading: Float, blending: Bool,
    blue: Bool, boost: Float, elapsed: TimeInterval, zoomFactor: Float, pinching: Bool
  ) {
    var systemExtent: Float = 0
    for body in bodies {
      guard let center = centers[body.destination.name] else { continue }
      let position = Self.vector(center - ship)
      systemExtent = max(
        systemExtent, simd_length(position) + body.radius * RadarArtwork.solarHaloRadius)
      body.globe?.simdPosition = position
      body.orbit.simdPosition = position
    }

    let nearest = bodies.lazy.filter { $0.globe != nil }.min {
      simd_length($0.orbit.simdPosition) - $0.radius < simd_length($1.orbit.simdPosition)
        - $1.radius
    }
    let height = Float(MapCamera.rocketSizeKilometers.height) / Float(Self.kilometersPerUnit)
    let direction = heading.length > 0 ? simd_normalize(Self.vector(heading)) : SIMD3(0, 1, 0)
    var focus = SIMD3<Float>.zero
    var outward = direction
    if let nearest {
      let distance = simd_length(nearest.orbit.simdPosition)
      if distance > 0 { outward = -nearest.orbit.simdPosition / distance }
      focus = outward * max(0, nearest.radius + height * 0.51 - distance)
    }
    let toSun = Self.vector((centers["The Sun"] ?? .zero) - ship)
    let up = Self.orbitNormal(from: departure, to: destination, centers: centers)
    let north = SIMD3<Float>(0, 1, 0)
    var front = simd_cross(north, up)
    if simd_length_squared(front) < 1e-8 { front = simd_cross(SIMD3(1, 0, 0), up) }
    front = simd_normalize(front)
    let side = simd_cross(up, front)
    if cameraRoll == nil {
      // Open broadside to the hull, on the outward side of the nearby globe.
      var broadside = Self.tangent(to: direction, toward: simd_cross(up, direction))
      if simd_dot(broadside, outward) < 0 { broadside = -broadside }
      let ray = simd_normalize(broadside + 0.35 * outward)
      orbit = RadarOrbit(
        yaw: atan2(simd_dot(ray, side), simd_dot(ray, front)),
        pitch: asin(simd_clamp(simd_dot(ray, up), -1, 1)))
    }

    rocket.setBlue(blue)
    rocket.updateOutline(zoomFactor: zoomFactor)
    rocket.updateSpin(inFlight: docked == nil, boost: boost, elapsed: elapsed)
    rocket.simdPosition = focus
    let window = Self.tangent(to: direction, toward: front)
    rocket.simdOrientation = simd_quatf(
      simd_float3x3(
        columns: (
          simd_cross(direction, window), direction, window
        )))
    sunlight.simdPosition = toSun

    let dt = Float(min(elapsed, 1.0 / 15))
    let now = CACurrentMediaTime()
    if pinching { lastInteraction = now }
    if !blending || dragging { orbit.advance(elapsed: dt, dragging: dragging) }
    let yaw = orbit.yaw
    let pitch = orbit.pitch
    let ray = (front * cos(yaw) + side * sin(yaw)) * cos(pitch) + up * sin(pitch)
    let axis = simd_normalize(ray)
    let radius = safeCameraDistance(
      from: focus, along: axis, requested: baseCameraDistance * zoomFactor, elapsed: dt)
    eye.simdPosition = focus + axis * radius
    eye.simdLook(at: focus, up: up, localFront: SIMD3(0, 0, -1))
    // Roll around the optical axis after collision correction, so perspective
    // projects the nose at the sprite's actual angle even on a rotated map.
    var roll = cameraRoll ?? 0
    if blending && pinching && !dragging { manuallyPanned = false }
    if (blending && !manuallyPanned) || cameraRoll == nil {
      let local = eye.simdOrientation.inverse.act(direction)
      if hypot(local.x, local.y) > 1e-6 {
        let delta = atan2(local.y, local.x) - mapHeading
        roll = atan2(sin(delta), cos(delta))
      }
    } else {
      // Settle onto the route horizon as the user takes over the orbit. Limit
      // roll per frame even when the rocket passes end-on during a manual pan.
      let step = dt * (manuallyPanned ? 1.5 : 0.18)
      roll -= simd_clamp(roll, -step, step)
    }

    cameraRoll = roll
    eye.simdOrientation *= simd_quatf(angle: roll, axis: SIMD3(0, 0, 1))
    let far = max(400, Double(radius * 3 + systemExtent))
    lens.zNear = max(0.000001, Double(radius) * 0.0001)
    lens.zFar = far
    sky.simdPosition = eye.simdPosition
    sky.simdScale = SIMD3(repeating: max(32, radius * 0.1))
    let showLabels = dragging || pinching || now - lastInteraction <= 2
    RadarLabel.layout(
      bodies: bodies, eye: eye, viewport: bounds.size,
      rocket: focus, rocketRadius: height * 0.51, docked: docked, active: showLabels, elapsed: dt)
  }

  static func orbitNormal(
    from departure: String?, to destination: String?, centers: [String: SpacePoint]
  )
    -> SIMD3<Float>
  {
    // HabitShip stabilizes the normal in the hemisphere opposite ecliptic north.
    // One SceneKit Y unit points along catalog +Z.
    let ecliptic = SIMD3<Float>(0, -1, 0)
    guard let departure, let destination, departure != "The Moon", destination != "The Moon",
      let start = OrbitCatalog.byName[departure], let end = OrbitCatalog.byName[destination],
      start.system == end.system, let parent = centers[start.system],
      let first = centers[departure], let second = centers[destination]
    else { return ecliptic }

    // Parent-to-moon legs repeat a point, just as in HabitShip. Collinear points
    // likewise leave the local plane undefined and use the ecliptic.
    let a = (first - parent).vector
    let b = (second - parent).vector
    let normal = simd_cross(a, b)
    guard simd_length_squared(normal) > 1e-16 * simd_length_squared(a) * simd_length_squared(b)
    else { return ecliptic }

    let n = simd_normalize(normal)
    let up = SIMD3<Float>(Float(n.x), Float(n.z), -Float(n.y))
    return up.y > 0 ? -up : up
  }

  private func safeCameraDistance(
    from focus: SIMD3<Float>, along axis: SIMD3<Float>, requested: Float, elapsed: Float
  ) -> Float {
    // A pan owns the entire viewing direction. A globe may pass between the
    // rocket and the eye during an orbit; only the eye needs surface clearance.
    let previous = lastDistance?.actual ?? 0
    var distance = requested
    if let lastDistance, lastDistance.requested == requested, previous != requested {
      // Restore the requested zoom gently when a pan clears an obstruction.
      distance = previous + (requested - previous) * (1 - exp(-10 * elapsed))
      if abs(distance - requested) < requested * 0.0001 { distance = requested }
    }

    let unit = simd_normalize(SIMD3<Double>(axis))
    for body in bodies {
      guard let globe = body.globe else { continue }
      let center = SIMD3<Double>(globe.simdPosition) - SIMD3<Double>(focus)
      let along = simd_dot(center, unit)
      guard along > 0 else { continue }

      let clearance = Double(body.cameraClearanceRadius)
      let chordSquared = clearance * clearance - simd_length_squared(simd_cross(center, unit))
      guard chordSquared > 0 else { continue }

      let halfChord = sqrt(chordSquared)
      let near = Float(along - halfChord).nextDown
      let far = Float(along + halfChord).nextUp
      // Zoom cannot cross the interval inside the globe. If a sideways pan
      // moves the previous radius inside it, continue on the surface that the
      // orbit entered: near for circles inside the tangent radius, far outside.
      let tangentSquared = simd_length_squared(center) - clearance * clearance
      if previous <= near
        || (previous < far && Double(previous) * Double(previous) <= tangentSquared)
      {
        distance = min(distance, near)
      } else {
        distance = max(distance, far)
      }
    }

    lastDistance = (requested, distance)
    return distance
  }

  func setTrails(_ trails: [OrbitCatalog.Trail]) {
    for body in bodies {
      if let trail = trails.first(where: { $0.destination.name == body.destination.name }) {
        body.orbit.geometry = RadarArtwork.trail(trail, radius: body.radius)
      }
    }
  }

  func rebuildBodies(contacts: Set<String>, unidentified: [String: Double]) {
    var previous = Dictionary(uniqueKeysWithValues: bodies.map { ($0.destination.name, $0) })
    var added = false
    bodies = OrbitCatalog.destinations.compactMap { destination in
      let name = destination.name
      let identified = contacts.contains(name)
      let opacity = unidentified[name]
      guard identified || opacity != nil else { return nil }

      if var body = previous[name], (body.globe != nil) == identified {
        previous.removeValue(forKey: name)
        body.unidentifiedOpacity = opacity
        body.orbit.opacity = CGFloat(opacity ?? 1)
        return body
      }

      added = true
      let radius = Float(destination.radius / Self.kilometersPerUnit)
      let globe = identified ? RadarArtwork.body(destination) : nil
      if let globe {
        globe.simdScale = SIMD3(repeating: radius)
        world.rootNode.addChildNode(globe)
      }

      let orbit = SCNNode()
      orbit.opacity = CGFloat(opacity ?? 1)
      let label = RadarLabel(name: identified ? destination.name : Radar.unidentifiedLabel)
      world.rootNode.addChildNode(label)
      world.rootNode.addChildNode(orbit)
      return Body(
        destination: destination, radius: radius, globe: globe, unidentifiedOpacity: opacity,
        orbit: orbit, label: label)
    }

    for body in previous.values {
      body.globe?.removeFromParentNode()
      body.orbit.removeFromParentNode()
      body.label.removeFromParentNode()
    }

    if added, hasWarmedUp {
      // Radar contacts can introduce assets while the console is open.
      space.prepare([world], completionHandler: nil)
    }
  }

  private static func tangent(to normal: SIMD3<Float>, toward vector: SIMD3<Float>) -> SIMD3<Float>
  {
    let tangent = vector - simd_dot(normal, vector) * normal
    if simd_length_squared(tangent) > 1e-8 { return simd_normalize(tangent) }
    let axis: SIMD3<Float> = abs(normal.y) < 0.9 ? SIMD3(0, 1, 0) : SIMD3(0, 0, 1)
    return simd_normalize(simd_cross(normal, axis))
  }
}

// HabitShip integrates the gesture target and camera at 60 Hz. Keep the same
// response to a full-screen drag, release velocity and elapsed render time.
struct RadarOrbit {
  private(set) var yaw: Float
  private(set) var pitch: Float
  private var yawTarget: Float
  private var pitchTarget: Float
  private var velocity = SIMD2<Float>.zero

  init(yaw: Float = 0.35, pitch: Float = 0.32) {
    self.yaw = yaw
    self.pitch = pitch
    yawTarget = yaw
    pitchTarget = pitch
  }

  private func angles(_ points: CGPoint, viewport: CGSize) -> SIMD2<Float> {
    SIMD2(
      -2 * .pi * Float(points.x / max(1, viewport.width)),
      .pi * Float(points.y / max(1, viewport.height)))
  }

  mutating func drag(by delta: CGPoint, viewport: CGSize) {
    velocity = .zero
    let change = angles(delta, viewport: viewport)
    yawTarget += change.x
    pitchTarget = min(1.1, max(-1.1, pitchTarget + change.y))
  }

  mutating func release(velocity pointsPerSecond: CGPoint, viewport: CGSize) {
    velocity = simd_clamp(
      angles(pointsPerSecond, viewport: viewport) / 60,
      SIMD2(-0.2, -0.15), SIMD2(0.2, 0.15))
  }

  mutating func advance(elapsed: Float, dragging: Bool) {
    var frames = elapsed * 60
    while frames > 0 {
      let step = min(1, frames)
      frames -= step
      if abs(velocity.x) < 0.000001 { velocity.x = 0 }
      if abs(velocity.y) < 0.000001 { velocity.y = 0 }
      if !dragging && velocity == .zero { yawTarget += 0.001 * step }
      let friction = pow(Float(0.92), step)
      let travel = velocity * ((1 - friction) / (1 - 0.92))
      yawTarget += travel.x
      pitchTarget = min(1.1, max(-1.1, pitchTarget + travel.y))
      velocity *= friction
      yaw += (yawTarget - yaw) * (1 - pow(0.85, step))
      pitch += (pitchTarget - pitch) * (1 - pow(0.82, step))
    }
  }
}
