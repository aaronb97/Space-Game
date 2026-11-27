import Foundation
import simd

// Kilometers in J2000 ecliptic coordinates.
struct SpacePoint: Codable {
    let vector: SIMD3<Double>
    static let zero = Self(0, 0, 0)

    init(_ x: Double, _ y: Double, _ z: Double) {
        vector = SIMD3(x, y, z)
    }

    private init(_ vector: SIMD3<Double>) {
        self.vector = vector
    }

    var length: Double { simd_length(vector) }

    static func + (lhs: Self, rhs: Self) -> Self { Self(lhs.vector + rhs.vector) }
    static func - (lhs: Self, rhs: Self) -> Self { Self(lhs.vector - rhs.vector) }
    static func * (point: Self, scale: Double) -> Self { Self(point.vector * scale) }
    static func / (point: Self, scale: Double) -> Self { Self(point.vector / scale) }

    init(from decoder: Decoder) throws {
        var coordinates = try decoder.unkeyedContainer()
        let x = try coordinates.decode(Double.self)
        let y = try coordinates.decode(Double.self)
        // Saves from the 2D map encoded only x and y.
        let z = coordinates.isAtEnd ? 0 : try coordinates.decode(Double.self)
        self.init(x, y, z)
    }

    func encode(to encoder: Encoder) throws {
        var coordinates = encoder.unkeyedContainer()
        try coordinates.encode(vector.x)
        try coordinates.encode(vector.y)
        try coordinates.encode(vector.z)
    }
}

let AU = 149_597_871.0

enum OrbitCatalog {
    struct Destination {
        let name: String
        let radius: Double
        let type: String
        let color: Int

        fileprivate let orbit: Orbit

        fileprivate init(_ name: String, _ radius: Double, _ type: String, _ color: Int, _ orbit: Orbit) {
            self.name = name
            self.radius = radius
            self.type = type
            self.color = color
            self.orbit = orbit
        }
    }

    struct Trail {
        let destination: Destination
        let points: [SpacePoint] // From the current center back through the orbit.
        let extent: Double
    }

    fileprivate enum Orbit {
        case fixed(SpacePoint)
        case solar(Elements, rates: Elements, correction: AnomalyCorrection? = nil)
        case minor(Elements, period: Double)
        case moon(parent: String, period: Double, cosine: SpacePoint, sine: SpacePoint)
        case satellite(parent: String, radius: Double, period: Double, inclination: Double, phase: Double)

        var parent: String? {
            switch self {
            case let .moon(parent, _, _, _), let .satellite(parent, _, _, _, _): return parent
            default: return nil
            }
        }

        var period: Double? {
            switch self {
            case .fixed: return nil
            case let .solar(_, rates, _): return 360 * 36_525 / abs(rates.longitude - rates.perihelion)
            case let .minor(_, period), let .moon(_, period, _, _), let .satellite(_, _, period, _, _): return period
            }
        }

        func position(on day: Double) -> SpacePoint {
            let daysFrom2022 = day - 18_993
            switch self {
            case let .fixed(point):
                return point
            case let .solar(epoch, rates, correction):
                let t = (day - 10_957.5) / 36_525 // Julian centuries from J2000
                let elements = epoch.advanced(by: rates, centuries: t)
                return elements.position(meanAnomaly: elements.longitude - elements.perihelion + (correction?.degrees(at: t) ?? 0))
            case let .minor(elements, period):
                return elements.position(meanAnomaly: elements.longitude - elements.perihelion + daysFrom2022 / period * 360)
            case let .moon(_, period, cosine, sine):
                let phase = daysFrom2022.truncatingRemainder(dividingBy: period) / period * 2 * .pi
                return cosine * cos(phase) + sine * sin(phase)
            case let .satellite(_, radius, period, inclination, phase):
                let angle = (daysFrom2022.truncatingRemainder(dividingBy: period) / period * 360 + phase).radians
                let y = radius * sin(angle)
                return SpacePoint(radius * cos(angle), y * cos(inclination.radians), y * sin(inclination.radians))
            }
        }
    }

    fileprivate struct Elements {
        let axis: Double
        let eccentricity: Double
        let inclination: Double
        let longitude: Double
        let perihelion: Double
        let node: Double

        init(_ axis: Double, _ eccentricity: Double, _ inclination: Double, _ longitude: Double, _ perihelion: Double, _ node: Double) {
            self.axis = axis
            self.eccentricity = eccentricity
            self.inclination = inclination
            self.longitude = longitude
            self.perihelion = perihelion
            self.node = node
        }

        func advanced(by rates: Elements, centuries: Double) -> Elements {
            Elements(axis + rates.axis * centuries, eccentricity + rates.eccentricity * centuries,
                     inclination + rates.inclination * centuries, longitude + rates.longitude * centuries,
                     perihelion + rates.perihelion * centuries, node + rates.node * centuries)
        }

        func position(meanAnomaly: Double) -> SpacePoint {
            // Bound the eccentricity in case the secular rates are extrapolated well beyond their fit.
            let e = min(max(eccentricity, 0), 0.99)
            let m = meanAnomaly.radians.remainder(dividingBy: 2 * .pi)
            var anomaly = m + e * sin(m)
            for _ in 0..<16 {
                let step = (anomaly - e * sin(anomaly) - m) / (1 - e * cos(anomaly))
                anomaly -= step
                if abs(step) < 1e-12 { break }
            }

            let a = max(axis, 0.01) * AU
            let x = a * (cos(anomaly) - e)
            let y = a * sqrt(1 - e * e) * sin(anomaly)

            let argument = (perihelion - node).radians
            let xRotated = x * cos(argument) - y * sin(argument)
            let yInOrbit = x * sin(argument) + y * cos(argument)
            let yRotated = yInOrbit * cos(inclination.radians)
            return SpacePoint(xRotated * cos(node.radians) - yRotated * sin(node.radians),
                              xRotated * sin(node.radians) + yRotated * cos(node.radians),
                              yInOrbit * sin(inclination.radians))
        }
    }

    fileprivate struct AnomalyCorrection {
        let quadratic: Double
        let cosine: Double
        let sine: Double
        let frequency: Double

        init(_ quadratic: Double, _ cosine: Double, _ sine: Double, _ frequency: Double) {
            self.quadratic = quadratic
            self.cosine = cosine
            self.sine = sine
            self.frequency = frequency
        }

        func degrees(at t: Double) -> Double {
            let angle = (frequency * t).radians
            return quadratic * t * t + cosine * cos(angle) + sine * sin(angle)
        }
    }

    static let startingDestination = "Earth"

    static func day(containing date: Date, in timeZone: TimeZone = .autoupdatingCurrent) -> Int {
        Int(floor((date.timeIntervalSince1970 + Double(timeZone.secondsFromGMT(for: date))) / 86_400))
    }

    static func positions(on day: Int) -> [String: SpacePoint] {
        var centers = [String: SpacePoint]()
        for destination in destinations {
            let parent = destination.orbit.parent.map { centers[$0]! } ?? .zero
            centers[destination.name] = parent + destination.orbit.position(on: Double(day))
        }
        // The heliocentric elements for these pairs describe their barycenters.
        for (parent, moon, massFraction) in [("Earth", "The Moon", 0.01215), ("Pluto", "Charon", 0.10854)] {
            let offset = (centers[moon]! - centers[parent]!) * massFraction
            centers[parent] = centers[parent]! - offset
            centers[moon] = centers[moon]! - offset
        }
        return centers
    }

    static func trails(on day: Int, centers: [String: SpacePoint]) -> [Trail] {
        let sampleCount = 64
        return destinations.compactMap { destination in
            let orbit = destination.orbit
            guard let period = orbit.period, let center = centers[destination.name] else { return nil }
            let now = Double(day)
            let current = orbit.position(on: now)
            // Anchor satellite trails to the current parent so they show the local orbit.
            // This also connects barycentric orbits to the exact displayed center.
            var points = [center]
            points.reserveCapacity(sampleCount + 1)
            var extent = 0.0
            for sample in 1...sampleCount {
                let offset = orbit.position(on: now - Double(sample) * period / (4 * Double(sampleCount))) - current
                points.append(center + offset)
                extent = max(extent, offset.length)
            }
            return Trail(destination: destination, points: points, extent: extent)
        }
    }

    // Keep the parent before its satellites. The large planets use JPL Tables 2a/2b (3000 BC–3000 AD).
    // The dwarf planets, Vesta and moon ellipses derive from the historical Horizons vectors.
    // https://ssd.jpl.nasa.gov/planets/approx_pos.html
    static let destinations: [Destination] = [
        Destination("The Sun", 696340, "Star", 0xffdc66, .fixed(.zero)),
        Destination("Mercury", 2439.7, "Planet", 0xc0c0c0,
                    .solar(Elements(0.38709843, 0.20563661, 7.00559432, 252.25166724, 77.45771895, 48.33961819),
                           rates: Elements(0, 0.00002123, -0.00590158, 149472.67486623, 0.15940013, -0.12214182))),
        Destination("Venus", 6051.8, "Planet", 0xffc649,
                    .solar(Elements(0.72332102, 0.00676399, 3.39777545, 181.97970850, 131.76755713, 76.67261496),
                           rates: Elements(-0.00000026, -0.00005107, 0.00043494, 58517.81560260, 0.05679648, -0.27274174))),
        Destination("Earth", 6371, "Planet", 0x6b93d6,
                    .solar(Elements(1.00000018, 0.01673163, -0.00054346, 100.46691572, 102.93005885, -5.11260389),
                           rates: Elements(-0.00000003, -0.00003661, -0.01337178, 35999.37306329, 0.31795260, -0.24123856))),
        Destination("The Moon", 1737.4, "Moon", 0xadadad,
                    .moon(parent: "Earth", period: 27.3217430, cosine: SpacePoint(-86527, -373554, -6822), sine: SpacePoint(372626, -86269, -29591))),
        Destination("Mars", 3389.5, "Planet", 0xcd5c5c,
                    .solar(Elements(1.52371243, 0.09336511, 1.85181869, -4.56813164, -23.91744784, 49.71320984),
                           rates: Elements(0.00000097, 0.00009149, -0.00724757, 19140.29934243, 0.45223625, -0.26852431))),
        Destination("Phobos", 11.267, "Moon", 0xc0c0c0,
                    .moon(parent: "Mars", period: 0.31891023, cosine: SpacePoint(-8235, 1531, 4206), sine: SpacePoint(-1610, -9231, 208))),
        Destination("Deimos", 6.2, "Moon", 0xc0c0c0,
                    .moon(parent: "Mars", period: 1.26244, cosine: SpacePoint(15851, -15098, -8427), sine: SpacePoint(14354, 17864, -5008))),
        Destination("Jupiter", 69911, "Planet", 0xfad5a5,
                    .solar(Elements(5.20248019, 0.04853590, 1.29861416, 34.33479152, 14.27495244, 100.29282654),
                           rates: Elements(-0.00002864, 0.00018026, -0.00322699, 3034.90371757, 0.18199196, 0.13024619),
                           correction: AnomalyCorrection(-0.00012452, 0.06064060, -0.35635438, 38.35125))),
        Destination("Io", 1821.6, "Moon", 0xc0c0c0,
                    .moon(parent: "Jupiter", period: 1.769138, cosine: SpacePoint(350774, 233783, 13658), sine: SpacePoint(-234094, 350715, 9085))),
        Destination("Europa", 1560.8, "Moon", 0xc0c0c0,
                    .moon(parent: "Jupiter", period: 3.551181, cosine: SpacePoint(-425382, 518863, 10235), sine: SpacePoint(-518756, -424757, -27488))),
        Destination("Ganymede", 2634.1, "Moon", 0xc0c0c0,
                    .moon(parent: "Jupiter", period: 7.154553, cosine: SpacePoint(-52814, -1068321, -41378), sine: SpacePoint(1069024, -53341, 12676))),
        Destination("Callisto", 2410.3, "Moon", 0xc0c0c0,
                    .moon(parent: "Jupiter", period: 16.689018, cosine: SpacePoint(-532143, -1804801, -64013), sine: SpacePoint(1805792, -532598, 7418))),
        Destination("Saturn", 58232, "Planet", 0xd8ca9d,
                    .solar(Elements(9.54149883, 0.05550825, 2.49424102, 50.07571329, 92.86136063, 113.63998702),
                           rates: Elements(-0.00003065, -0.00032044, 0.00451969, 1222.11494724, 0.54179478, -0.25015002),
                           correction: AnomalyCorrection(0.00025899, -0.13434469, 0.87320147, 38.35125))),
        Destination("Mimas", 198.2, "Moon", 0xc0c0c0,
                    .moon(parent: "Saturn", period: 0.94243048, cosine: SpacePoint(125763, 115299, -72692), sine: SpacePoint(-135386, 117241, -48232))),
        Destination("Tethys", 531.1, "Moon", 0xc0c0c0,
                    .moon(parent: "Saturn", period: 1.887802, cosine: SpacePoint(-264276, 124182, -39407), sine: SpacePoint(-127816, -229857, 132838))),
        Destination("Dione", 561.4, "Moon", 0xc0c0c0,
                    .moon(parent: "Saturn", period: 2.736915, cosine: SpacePoint(168435, -305615, 143774), sine: SpacePoint(336186, 136303, -104120))),
        Destination("Rhea", 763.5, "Moon", 0xc0c0c0,
                    .moon(parent: "Saturn", period: 4.5175072, cosine: SpacePoint(-21156, 467232, -242994), sine: SpacePoint(-524947, 789, 47221))),
        Destination("Titan", 2574.7, "Moon", 0xc0c0c0,
                    .moon(parent: "Saturn", period: 15.945421, cosine: SpacePoint(-525968, 1000175, -463277), sine: SpacePoint(-1097372, -424542, 328186))),
        Destination("Iapetus", 734.5, "Moon", 0xc0c0c0,
                    .moon(parent: "Saturn", period: 79.330067, cosine: SpacePoint(2804923, -2192316, -59661), sine: SpacePoint(2083254, 2690150, -1043140))),
        Destination("Enceladus", 252.1, "Moon", 0xc0c0c0,
                    .satellite(parent: "Saturn", radius: 237948, period: 1.370218, inclination: 26.7, phase: 0)),
        Destination("Uranus", 25362, "Planet", 0x4fd0e7,
                    .solar(Elements(19.18797948, 0.04685740, 0.77298127, 314.20276625, 172.43404441, 73.96250215),
                           rates: Elements(-0.00020455, -0.00001550, -0.00180155, 428.49512595, 0.09266985, 0.05739699),
                           correction: AnomalyCorrection(0.00058331, -0.97731848, 0.17689245, 7.67025))),
        Destination("Miranda", 235.8, "Moon", 0xc0c0c0,
                    .satellite(parent: "Uranus", radius: 129900, period: 1.4135, inclination: 97.8, phase: 0)),
        Destination("Ariel", 578.9, "Moon", 0xc0c0c0,
                    .satellite(parent: "Uranus", radius: 190900, period: 2.52, inclination: 97.8, phase: 0)),
        Destination("Umbriel", 584.7, "Moon", 0xc0c0c0,
                    .satellite(parent: "Uranus", radius: 266000, period: 4.144, inclination: 97.8, phase: 0)),
        Destination("Titania", 788.4, "Moon", 0xc0c0c0,
                    .satellite(parent: "Uranus", radius: 436300, period: 8.706, inclination: 97.8, phase: 0)),
        Destination("Oberon", 761.4, "Moon", 0xc0c0c0,
                    .satellite(parent: "Uranus", radius: 583500, period: 13.463, inclination: 97.8, phase: 0)),
        Destination("Neptune", 24622, "Planet", 0x4b70dd,
                    .solar(Elements(30.06952752, 0.00895439, 1.77005520, 304.22289287, 46.68158724, 131.78635853),
                           rates: Elements(0.00006447, 0.00000818, 0.00022400, 218.46515314, 0.01009938, -0.00606302),
                           correction: AnomalyCorrection(-0.00041348, 0.68346318, -0.10162547, 7.67025))),
        Destination("Triton", 1353.4, "Moon", 0xc0c0c0,
                    .moon(parent: "Neptune", period: 5.876854, cosine: SpacePoint(290619, 195380, -56723), sine: SpacePoint(90784, -213056, -268737))),
        Destination("Ceres", 473, "Dwarf Planet", 0x9ca3af,
                    .minor(Elements(2.766000912, 0.078486786, 10.5877605, 80.9949620, 153.9135003, 80.2685577), period: 1680.2616)),
        Destination("Vesta", 262.7, "Asteroid", 0xb0aaa5,
                    .minor(Elements(2.361260195, 0.088232152, 7.1417088, 256.4931160, 254.8914320, 103.8039548), period: 1325.3000)),
        Destination("Pluto", 1188.3, "Dwarf Planet", 0xa0522d,
                    .minor(Elements(39.744330756, 0.249934799, 17.1108264, 271.1008258, 225.5196852, 110.3008575), period: 91518.9881)),
        Destination("Charon", 606, "Moon", 0xc0c0c0,
                    .moon(parent: "Pluto", period: 6.38723, cosine: SpacePoint(-10938, -15311, -5473), sine: SpacePoint(-9370, 544, 17203))),
        Destination("Makemake", 715, "Dwarf Planet", 0xd4a373,
                    .minor(Elements(45.280224308, 0.165351954, 29.0013476, 181.6347868, 14.6579406, 79.4820296), period: 111291.3169)),
        Destination("Gonggong", 615, "Dwarf Planet", 0x7b5cff,
                    .minor(Elements(67.430546941, 0.497924283, 30.6048644, -67.9820146, -175.6118783, -23.1402607), period: 202247.6343)),
        Destination("Sedna", 500, "Dwarf Planet", 0x8b0000,
                    .minor(Elements(510.414082081, 0.850406595, 11.9311842, 93.5862890, 95.2605734, 144.2116106), period: 4211942.1600)),
        Destination("Haumea", 780, "Dwarf Planet", 0xcfa891,
                    .minor(Elements(42.995956775, 0.198861667, 28.2125163, -139.3384492, 1.8126317, 122.1294875), period: 102976.9094)),
        Destination("Eris", 1163, "Dwarf Planet", 0xd9dde5,
                    .minor(Elements(68.061671934, 0.432614879, 43.8493834, 34.7799014, 187.3393314, 36.0329839), period: 205093.7127)),
        Destination("Quaoar", 555, "Dwarf Planet", 0xb89478,
                    .minor(Elements(43.554053822, 0.041401733, 7.9909801, -80.2723213, -18.2780479, -170.9407335), period: 104988.3963)),
        Destination("Gǃkúnǁʼhòmdímà", 300, "Dwarf Planet", 0xbfd1df,
                    .minor(Elements(73.384035343, 0.487499244, 23.3867750, 103.4093986, 117.2325803, 131.0540393), period: 229615.2938)),
        // The fictional destination keeps its counter-Earth phase and 100 AU orbit from the local catalog.
        Destination("Brick World", 6371, "Brick World", 0xb55239,
                    .solar(Elements(100, 0.01671022, 0, 280.46435, 102.94719, 0),
                           rates: Elements(0, 0, 0, 35999.37244981, 0, 0))),
        Destination("Proxima Centauri", 107280, "Star", 0xffcccc,
                    .fixed(starPosition(raHours: 14, raMinutes: 29, raSeconds: 42.95, decDegrees: -62, decMinutes: 40, decSeconds: 46.1, distanceLightYears: 4.2465))),
        Destination("Alpha Centauri A", 854190, "Star", 0xfff5e0,
                    .fixed(starPosition(raHours: 14, raMinutes: 39, raSeconds: 36.49, decDegrees: -60, decMinutes: 50, decSeconds: 2.3, distanceLightYears: 4.37))),
        Destination("Alpha Centauri B", 602050, "Star", 0xffd699,
                    .fixed(starPosition(raHours: 14, raMinutes: 39, raSeconds: 35.06, decDegrees: -60, decMinutes: 50, decSeconds: 13.8, distanceLightYears: 4.37))),
        Destination("Barnard's Star", 136150, "Star", 0xffb3b3,
                    .fixed(starPosition(raHours: 17, raMinutes: 57, raSeconds: 48.5, decDegrees: 4, decMinutes: 41, decSeconds: 36.2, distanceLightYears: 5.96))),
        Destination("Wolf 359", 111410, "Star", 0xff9999,
                    .fixed(starPosition(raHours: 10, raMinutes: 56, raSeconds: 29.2, decDegrees: 7, decMinutes: 0, decSeconds: 52.8, distanceLightYears: 7.86))),
        Destination("Lalande 21185", 264690, "Star", 0xffb3b3,
                    .fixed(starPosition(raHours: 11, raMinutes: 3, raSeconds: 20.2, decDegrees: 35, decMinutes: 58, decSeconds: 11.5, distanceLightYears: 8.31))),
        Destination("Sirius", 1189340, "Star", 0xa8c8ff,
                    .fixed(starPosition(raHours: 6, raMinutes: 45, raSeconds: 8.9, decDegrees: -16, decMinutes: 42, decSeconds: 58.0, distanceLightYears: 8.6))),
        Destination("Ross 154", 146430, "Star", 0xffb3b3,
                    .fixed(starPosition(raHours: 18, raMinutes: 49, raSeconds: 49.4, decDegrees: -23, decMinutes: 50, decSeconds: 10.4, distanceLightYears: 9.69))),
        Destination("Ross 248", 111410, "Star", 0xff9999,
                    .fixed(starPosition(raHours: 23, raMinutes: 41, raSeconds: 54.7, decDegrees: 44, decMinutes: 10, decSeconds: 30.3, distanceLightYears: 10.3))),
        Destination("Gliese 65 A (BL Ceti)", 100490, "Star", 0xff8080,
                    .fixed(gliese65 - SpacePoint(2.725 * AU, 0, 0))),
        Destination("Gliese 65 B (UV Ceti)", 100490, "Star", 0xff8080,
                    .fixed(gliese65 + SpacePoint(2.725 * AU, 0, 0))),
        // V616 Monocerotis J2000 coordinates and parallax from SIMBAD.
        Destination("A0620-00", 20, "Black Hole", 0xc6b4e4,
                    .fixed(starPosition(raHours: 6, raMinutes: 22, raSeconds: 44.54, decDegrees: -0.345636,
                                        decMinutes: 0, decSeconds: 0, distanceLightYears: 4_680)))
    ]

    private static let gliese65 = starPosition(raHours: 1, raMinutes: 39, raSeconds: 1.3, decDegrees: -17,
                                               decMinutes: 57, decSeconds: 1.8, distanceLightYears: 8.73)

    private static func starPosition(raHours: Double, raMinutes: Double, raSeconds: Double, decDegrees: Double,
                                     decMinutes: Double, decSeconds: Double, distanceLightYears: Double) -> SpacePoint {
        let rightAscension = (15 * (raHours + raMinutes / 60 + raSeconds / 3_600)).radians
        let sign = decDegrees < 0 ? -1.0 : 1.0
        let declination = (sign * (abs(decDegrees) + decMinutes / 60 + decSeconds / 3_600)).radians
        let distance = distanceLightYears * 9.460730472581e12
        let obliquity = 23.43928.radians
        let y = cos(declination) * sin(rightAscension)
        let z = sin(declination)
        return SpacePoint(distance * cos(declination) * cos(rightAscension),
                          distance * (y * cos(obliquity) + z * sin(obliquity)),
                          distance * (z * cos(obliquity) - y * sin(obliquity)))
    }
}

private extension Double {
    var radians: Double { self * .pi / 180 }
}
