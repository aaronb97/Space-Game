import SceneKit

enum RadarArtwork {
  static let solarHaloRadius: Float = 5

  static func solarHaloImage(color: UIColor) -> UIImage {
    let locations = (0...16).map { CGFloat($0) / 16 }
    let colors = locations.map { radius in
      // Match HabitShip's smoothstep falloff and 2.5 power.
      let falloff = 1 - radius * radius * (3 - 2 * radius)
      return color.withAlphaComponent(pow(falloff, 2.5)).cgColor
    }
    let size = CGSize(width: 128, height: 128)
    return UIGraphicsImageRenderer(size: size).image { image in
      guard
        let gradient = CGGradient(
          colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray,
          locations: locations
        )
      else { return }

      let center = CGPoint(x: size.width / 2, y: size.height / 2)
      image.cgContext.drawRadialGradient(
        gradient, startCenter: center, startRadius: 0,
        endCenter: center, endRadius: size.width / 2, options: [])
    }
  }

  private static func texture(_ name: String, ext: String = "jpg") -> UIImage? {
    UIImage(named: "RadarAssets/\(name).\(ext)")
  }

  static func sky() -> SCNNode {
    let sphere = SCNSphere(radius: 1)
    sphere.segmentCount = 72
    let material = SCNMaterial()
    material.diffuse.contents = texture("space")
    material.lightingModel = .constant
    material.cullMode = .front
    material.writesToDepthBuffer = false
    material.readsFromDepthBuffer = false
    sphere.materials = [material]
    let node = SCNNode(geometry: sphere)
    node.renderingOrder = -100
    return node
  }

  static func body(_ body: OrbitCatalog.Destination) -> SCNNode {
    let sphere = SCNSphere(radius: 1)
    sphere.segmentCount = 64
    let material = SCNMaterial()
    material.lightingModel = .lambert
    let name = body.name.lowercased().replacingOccurrences(of: "the ", with: "")
    if body.type == "Star" {
      material.diffuse.contents = UIColor.white
      material.lightingModel = .constant
    } else if let image = texture(name, ext: name == "triton" ? "png" : "jpg") {
      material.diffuse.contents = image
    } else {
      // Unmapped moons retain their catalog tint over the lunar relief.
      material.diffuse.contents = texture("moon")
      material.multiply.contents = UIColor(body.color).lighter()
    }
    sphere.materials = [material]
    let node = SCNNode(geometry: sphere)
    if body.type == "Star" {
      let diameter = 2 * solarHaloRadius
      let plane = SCNPlane(width: CGFloat(diameter), height: CGFloat(diameter))
      let glow = SCNMaterial()
      glow.diffuse.contents = solarHaloImage(color: UIColor(body.color))
      glow.lightingModel = .constant
      glow.blendMode = .add
      glow.isDoubleSided = true
      glow.writesToDepthBuffer = false
      plane.materials = [glow]
      let halo = SCNNode(geometry: plane)
      halo.constraints = [SCNBillboardConstraint()]
      halo.renderingOrder = 2
      node.addChildNode(halo)
    }
    if name == "saturn" {
      let ring = SCNPlane(width: 5.5, height: 5.5)
      let bands = SCNMaterial()
      bands.diffuse.contents = texture("saturn_rings", ext: "png")
      bands.lightingModel = .constant
      bands.isDoubleSided = true
      bands.writesToDepthBuffer = false
      ring.materials = [bands]
      let rings = SCNNode(geometry: ring)
      rings.eulerAngles.x = -.pi / 2
      node.addChildNode(rings)
      node.eulerAngles.z = 0.47
    }
    return node
  }

  static func trail(_ trail: OrbitCatalog.Trail, radius: Float) -> SCNNode? {
    guard let head = trail.points.first, trail.points.count > 1 else { return nil }
    var positions = trail.points.map { RadarView.vector($0 - head) }
    // Solar orbit samples can be much farther apart than the near-body fade.
    let fadeDistance = 4 * radius
    let firstLength = simd_length(positions[1])
    if firstLength > fadeDistance {
      positions.insert(positions[1] * (fadeDistance / firstLength), at: 1)
    }
    let color = trail.destination.color
    let rgb = SIMD3<Float>(Float(color >> 16), Float((color >> 8) & 255), Float(color & 255)) / 255
    let colors = positions.enumerated().map { index, position in
      let age = 1 - Float(index) / Float(positions.count - 1)
      let near = min(1, simd_length(position) / fadeDistance)
      return SIMD4<Float>(rgb, 0.85 * pow(age * near, 3))
    }
    let source = colors.withUnsafeBytes {
      SCNGeometrySource(
        data: Data($0), semantic: .color, vectorCount: colors.count,
        usesFloatComponents: true, componentsPerVector: 4, bytesPerComponent: 4,
        dataOffset: 0, dataStride: MemoryLayout<SIMD4<Float>>.stride)
    }
    let indices = (1..<positions.count).flatMap { [Int32($0 - 1), Int32($0)] }
    let line = SCNGeometry(
      sources: [SCNGeometrySource(vertices: positions.map(SCNVector3.init)), source],
      elements: [SCNGeometryElement(indices: indices, primitiveType: .line)])
    let material = SCNMaterial()
    material.lightingModel = .constant
    material.blendMode = .alpha
    material.writesToDepthBuffer = false
    line.materials = [material]
    return SCNNode(geometry: line)
  }
}

final class RadarRocket: SCNNode {
  private let hullPivot = SCNNode()
  private var spinAngle: Float = 0
  private let model: SCNNode
  private let plume = SCNCone(topRadius: 0.102, bottomRadius: 0, height: 0.25)
  private let core = SCNCone(topRadius: 0.071, bottomRadius: 0, height: 0.22)
  private var blue: Bool?

  override init() {
    let scene = SCNScene(named: "RadarAssets/Rocket.scn")!
    model = SCNNode()
    super.init()
    for child in scene.rootNode.childNodes { model.addChildNode(child) }
    // The HabitShip Emoji mesh points along +Z and its porthole faces +X.
    model.simdOrientation = simd_quatf(
      simd_float3x3(
        columns: (
          SIMD3(0, 0, 1), SIMD3(1, 0, 0), SIMD3(0, 1, 0)
        )))
    model.simdScale = SIMD3(repeating: 0.61)
    model.position.y = -0.35
    hullPivot.addChildNode(model)
    addChildNode(hullPivot)
    for (shape, y) in [(plume, Float(-0.375)), (core, Float(-0.4))] {
      let flame = SCNNode(geometry: shape)
      shape.firstMaterial = SCNMaterial()
      shape.firstMaterial?.lightingModel = .constant
      flame.position.y = y
      addChildNode(flame)
    }
    // Fit the entire mesh, including the plume, to the 2D sprite's world dimensions.
    let (low, high) = boundingBox
    let extent = SIMD3<Float>(high) - SIMD3<Float>(low)
    let size = MapCamera.rocketSizeKilometers
    let width = Float(size.width) / Float(RadarView.kilometersPerUnit)
    let height = Float(size.height) / Float(RadarView.kilometersPerUnit)
    simdScale = SIMD3(width / extent.x, height / extent.y, width / extent.z)
    setBlue(false)
  }

  required init?(coder: NSCoder) { fatalError() }

  func updateSpin(inFlight: Bool, boost: Float, elapsed: TimeInterval) {
    if inFlight {
      let rate: Float = 1.8 * (1 + 9 * boost)
      spinAngle = (spinAngle + rate * Float(elapsed)).truncatingRemainder(dividingBy: 2 * .pi)
    }

    // Spin just the hull around its nose-to-tail axis. The exhaust follows the ship.
    hullPivot.eulerAngles.y = inFlight ? spinAngle : 0
  }

  func setBlue(_ unlocked: Bool) {
    guard blue != unlocked else { return }
    blue = unlocked
    model.enumerateChildNodes { node, _ in
      for material in node.geometry?.materials ?? [] {
        switch material.name {
        case "Hull": material.diffuse.contents = UIColor(unlocked ? 0xd4d2bd : 0xd0cfdc)
        case "Window": material.diffuse.contents = UIColor(0x242429)
        case "Fins": material.diffuse.contents = UIColor(unlocked ? 0x0edbde : 0xea2332)
        default: continue
        }
        material.lightingModel = .blinn
        material.specular.contents = UIColor(white: 0.6, alpha: 1)
        material.shininess = 0.55
      }
    }
    plume.firstMaterial?.diffuse.contents = UIColor(unlocked ? 0x2275ef : 0xf48b20)
    core.firstMaterial?.diffuse.contents = UIColor(unlocked ? 0x55e7ff : 0xffde48)
  }
}
