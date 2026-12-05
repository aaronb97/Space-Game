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

  static func surfaceTexture(for body: OrbitCatalog.Destination) -> (name: String, tint: UIColor) {
    let name = body.name.lowercased().replacingOccurrences(of: "the ", with: "")
    let file = name == "triton" ? "triton.png" : "\(name).jpg"
    if Bundle.main.url(forResource: file, withExtension: nil, subdirectory: "RadarAssets") != nil {
      return ("RadarAssets/\(file)", .white)
    }

    return ("RadarAssets/moon.jpg", UIColor(body.color).lighter() ?? .white)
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

  static func outlineMaterial(color: UIColor) -> SCNMaterial {
    let material = SCNMaterial()
    material.diffuse.contents = color
    material.lightingModel = .constant
    material.cullMode = .front
    material.transparency = 0.5
    material.writesToDepthBuffer = false
    // Expand the back faces in the view plane so the stroke keeps its width as the camera zooms.
    material.shaderModifiers = [
      .geometry: """
      #pragma body
      vec4 viewPosition = u_modelViewTransform * _geometry.position;
      vec3 viewNormal = (u_normalTransform * vec4(_geometry.normal, 0.0)).xyz;
      float depth = max(0.0, -viewPosition.z);
      vec2 direction = depth * viewNormal.xy + viewPosition.xy * viewNormal.z;
      float directionLength = length(direction);
      if (directionLength > 0.0) {
        float width = 0.004 * depth / u_projectionTransform[1][1];
        vec2 offset = width * direction / directionLength;
        _geometry.position += u_inverseModelViewTransform * vec4(offset, 0.0, 0.0);
      }
      """
    ]
    return material
  }

  static func addOutline(to node: SCNNode, material: SCNMaterial) {
    guard let geometry = node.geometry, let shell = geometry.copy() as? SCNGeometry else { return }

    shell.materials = Array(repeating: material, count: max(1, geometry.materials.count))
    let outline = SCNNode(geometry: shell)
    outline.name = "Silhouette outline"
    outline.renderingOrder = 1
    outline.castsShadow = false
    node.addChildNode(outline)
  }

  static func body(_ body: OrbitCatalog.Destination) -> SCNNode {
    let sphere = SCNSphere(radius: 1)
    sphere.segmentCount = 64
    let material = SCNMaterial()
    material.lightingModel = .lambert
    if body.type == "Star" {
      material.diffuse.contents = UIColor.white
      material.lightingModel = .constant
    } else {
      let surface = surfaceTexture(for: body)
      material.diffuse.contents = UIImage(named: surface.name)
      material.multiply.contents = surface.tint
    }
    sphere.materials = [material]
    let node = SCNNode(geometry: sphere)
    addOutline(to: node, material: outlineMaterial(color: UIColor(body.color)))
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
    if body.name == "Saturn" {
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

  static func trail(_ trail: OrbitCatalog.Trail, radius: Float) -> SCNGeometry? {
    guard let head = trail.points.first, trail.points.count > 1 else { return nil }
    let positions = trail.points.map { RadarView.vector($0 - head) }
    let fadeDistance = 4 * radius
    let color = trail.destination.color
    let rgb = SIMD3<Float>(Float(color >> 16), Float((color >> 8) & 255), Float(color & 255)) / 255
    let colors = zip(positions, OrbitCatalog.Trail.sampleFractions).map { position, fraction in
      let age = 1 - Float(fraction)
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
    return line
  }
}

final class RadarRocket: SCNNode {
  private static func hullColor(blue: Bool) -> UIColor {
    UIColor(blue ? 0xd4d2bd : 0xd0cfdc)
  }

  private let hullPivot = SCNNode()
  private let hullOutline = RadarArtwork.outlineMaterial(color: RadarRocket.hullColor(blue: false))
  private var spinAngle: Float = 0
  private let model: SCNNode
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
    let (low, high) = boundingBox
    let extent = SIMD3<Float>(high) - SIMD3<Float>(low)
    // Keep the original tail extent in the sprite fit so removing the flame
    // preserves the hull's scale and position during the transition.
    let spriteHeight = high.y - min(low.y, -0.51)
    let size = MapCamera.rocketSizeKilometers
    let width = Float(size.width) / Float(RadarView.kilometersPerUnit)
    let height = Float(size.height) / Float(RadarView.kilometersPerUnit)
    simdScale = SIMD3(width / extent.x, height / spriteHeight, width / extent.z)
    var meshes: [SCNNode] = []
    model.enumerateChildNodes { node, _ in
      if node.geometry != nil { meshes.append(node) }
    }
    hullOutline.transparency = 0
    for mesh in meshes { RadarArtwork.addOutline(to: mesh, material: hullOutline) }

    setBlue(false)
  }

  required init?(coder: NSCoder) { fatalError() }

  func updateOutline(zoomFactor: Float) {
    let fadeStart: Float = 1.25
    let fadeEnd: Float = 2.5
    let opacity = CGFloat(simd_clamp((zoomFactor - fadeStart) / (fadeEnd - fadeStart), 0, 1))
    guard hullOutline.transparency != opacity else { return }

    hullOutline.transparency = opacity
  }

  func updateSpin(inFlight: Bool, boost: Float, elapsed: TimeInterval) {
    if inFlight {
      let rate: Float = 1.8 * (1 + 9 * boost)
      spinAngle = (spinAngle + rate * Float(elapsed)).truncatingRemainder(dividingBy: 2 * .pi)
    }

    hullPivot.eulerAngles.y = inFlight ? spinAngle : 0
  }

  func setBlue(_ unlocked: Bool) {
    guard blue != unlocked else { return }
    blue = unlocked
    let hullColor = Self.hullColor(blue: unlocked)
    hullOutline.diffuse.contents = hullColor
    model.enumerateChildNodes { node, _ in
      for material in node.geometry?.materials ?? [] {
        switch material.name {
        case "Hull": material.diffuse.contents = hullColor
        case "Window": material.diffuse.contents = UIColor(0x242429)
        case "Fins": material.diffuse.contents = UIColor(unlocked ? 0x0edbde : 0xea2332)
        default: continue
        }
        material.lightingModel = .blinn
        material.specular.contents = UIColor(white: 0.6, alpha: 1)
        material.shininess = 0.55
      }
    }
  }
}
