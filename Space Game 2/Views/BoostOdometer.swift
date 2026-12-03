import UIKit

enum BoostTickerTiming {
    static let duration: TimeInterval = 2
    // Higher exponents make the ticker linger longer at the corresponding end.
    static let startExponent = 2.5
    static let endExponent = 10.0
    // Fraction of the average rate at both ends. 0 starts and ends at rest, 1 is linear.
    static let endpointRate = 0.0

    static func progress(at elapsed: TimeInterval) -> Double {
        let t = min(1, max(0, elapsed / duration))
        let startWeight = pow(t, startExponent)
        let endWeight = pow(1 - t, endExponent)
        let eased = startWeight / (startWeight + endWeight)
        return endpointRate * t + (1 - endpointRate) * eased
    }
}

struct OdometerReading {
    struct Wheel {
        let turns: Double
        let stop: Int
        let cycle: Int
        let zero: UInt32

        func position(from first: Self, progress: Double) -> Double {
            let steps = (turns - first.turns) * Double(cycle) + Double(stop - first.stop)
            // Anchor each half at its nearest endpoint, even for very large countdowns.
            return progress < 0.5 ? Double(first.stop) + steps * progress : Double(stop) - steps * (1 - progress)
        }

        func digit(at step: Double) -> String {
            let remainder = Int(step.truncatingRemainder(dividingBy: Double(cycle)))
            let index = ((remainder + cycle) % cycle) % 10
            return String(UnicodeScalar(zero + UInt32(index))!)
        }
    }

    struct Glyph {
        let key: String
        let text: String
        let wheel: Wheel?
    }

    private(set) var glyphs: [Glyph] = []
    var text: String { glyphs.map(\.text).joined() }

    init(_ caption: String) { appendLiteral(caption, key: "caption") }

    static func speed(_ value: Double) -> Self {
        var reading = Self("Speed: ")
        let speed = FormattedMeasurement.speed(value)
        reading.appendNumber(speed.number, key: "speed", lastPlace: speed.lastPlace)
        for word in speed.unit.split(separator: " ") {
            reading.appendLiteral(" " + word, key: String(word))
        }
        return reading
    }

    static func countdown(_ caption: String, seconds: Int) -> Self {
        var reading = Self(caption)
        for (index, part) in TimePart.visible(in: seconds, includingSeconds: true).enumerated() {
            if index > 0 { reading.appendLiteral(" ", key: "space" + part.unit) }
            let value = String(part.value)
            // Keep lower-place wheels present when a unit rolls through zero.
            let width = part.radix.map { String($0 - 1).count } ?? 1
            let padding = index > 0 || part.unit == "s" ? max(0, width - value.count) : 0
            let digits = String(repeating: "0", count: padding) + value
            reading.appendNumber(digits, key: part.unit, total: part.total, radix: part.radix)
            reading.appendLiteral(part.unit, key: part.unit)
        }
        return reading
    }

    private mutating func appendLiteral(_ text: String, key: String) {
        for (index, character) in text.enumerated() {
            glyphs.append(Glyph(key: "\(key).text\(index)", text: String(character), wheel: nil))
        }
    }

    private mutating func appendNumber(_ text: String, key: String, lastPlace: Int = 0, total: Int = 0, radix: Int? = nil) {
        var places = text.filter(\.isNumber).count
        var prefix = 0.0
        for character in text {
            if let digit = character.wholeNumberValue {
                places -= 1
                let higherDigits = prefix
                prefix = prefix * 10 + Double(digit)
                let place = pow(10, Double(places))
                // A tens-of-hours wheel has three stops (0, 1, 2) before the next day.
                let cycle = radix.map { Int(ceil(Double($0) / place)) } ?? 10
                let turns = radix.map { Double(total / $0) } ?? higherDigits
                let zero = character.unicodeScalars.first!.value - UInt32(digit)
                let wheel = Wheel(turns: turns, stop: radix == nil ? digit : Int(prefix), cycle: cycle, zero: zero)
                glyphs.append(Glyph(key: "\(key).digit\(places + lastPlace).\(zero)", text: String(character), wheel: wheel))
            } else {
                glyphs.append(Glyph(key: "\(key).\(character)\(places + lastPlace)", text: String(character), wheel: nil))
            }
        }
    }
}

// Both resting and rolling text use the same glyph positions, including on wrapped lines.
final class OdometerLabel: UIView {
    private struct PlacedGlyph {
        let glyph: OdometerReading.Glyph
        let origin: CGPoint
    }

    private struct Layout {
        let glyphs: [PlacedGlyph]
        let height: CGFloat

        init(_ reading: OdometerReading, font: UIFont, width: CGFloat) {
            let storage = NSTextStorage(string: reading.text, attributes: [.font: font, .ligature: 0])
            let manager = NSLayoutManager()
            let container = NSTextContainer(size: CGSize(width: width, height: .greatestFiniteMagnitude))
            container.lineFragmentPadding = 0
            manager.addTextContainer(container)
            storage.addLayoutManager(manager)
            manager.ensureLayout(for: container)
            var offset = 0
            glyphs = reading.glyphs.map { glyph in
                let index = manager.glyphIndexForCharacter(at: offset)
                offset += glyph.text.utf16.count
                let line = manager.lineFragmentRect(forGlyphAt: index, effectiveRange: nil)
                let origin = CGPoint(x: line.minX + manager.location(forGlyphAt: index).x, y: line.minY)
                return PlacedGlyph(glyph: glyph, origin: origin)
            }
            height = ceil(manager.usedRect(for: container).height)
        }
    }

    private static let font = UIFont.monospacedSystemFont(ofSize: 14, weight: .regular)
    private let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.white]
    private var previous: OdometerReading?
    private var reading = OdometerReading("")
    private var tracks: [(from: PlacedGlyph?, to: PlacedGlyph?)] = []
    private var measuredWidth: CGFloat = -1
    private var startHeight: CGFloat = 0
    private var endHeight: CGFloat = 0
    private var progress: CGFloat = 1
    private var direction: CGFloat = 1
    private var countdown: (deadline: Date, caption: String, seconds: Int)?
    private var countdownRollStartedAt: TimeInterval?

    init() {
        super.init(frame: .zero)
        isOpaque = false
        isAccessibilityElement = true
        accessibilityTraits = .staticText
        contentMode = .redraw
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    func display(_ value: OdometerReading, rollingFrom old: OdometerReading? = nil, increasing: Bool = true) {
        countdown = nil
        countdownRollStartedAt = nil
        let text = value.text
        guard old != nil || previous != nil || accessibilityLabel != text else { return }
        accessibilityLabel = text
        reading = value
        previous = old
        direction = increasing ? 1 : -1
        progress = old == nil ? 1 : 0
        rebuildLayout()
    }

    func displayCountdown(until deadline: Date, at now: Date, caption: String) {
        let seconds = Int(ceil(max(0, deadline.timeIntervalSince(now))))
        let sameCountdown = countdown?.deadline == deadline && countdown?.caption == caption
        if !sameCountdown || countdown?.seconds != seconds {
            let rolls = sameCountdown && countdown?.seconds == seconds + 1 && !UIAccessibility.isReduceMotionEnabled
            display(.countdown(caption, seconds: seconds), rollingFrom: rolls ? reading : nil, increasing: false)
            countdown = (deadline, caption, seconds)
            if rolls { countdownRollStartedAt = CACurrentMediaTime() }
        }
        if let start = countdownRollStartedAt {
            let fraction = UIAccessibility.isReduceMotionEnabled ? 1 : min(1, (CACurrentMediaTime() - start) / 0.25)
            advance(to: fraction * (2 - fraction))
            if fraction == 1 { countdownRollStartedAt = nil }
        }
    }

    func advance(to fraction: Double) {
        guard previous != nil else { return }
        progress = CGFloat(fraction)
        if startHeight != endHeight { invalidateIntrinsicContentSize() }
        setNeedsDisplay()
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: startHeight + progress * (endHeight - startHeight))
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if bounds.width != measuredWidth { rebuildLayout() }
    }

    private func rebuildLayout() {
        measuredWidth = bounds.width
        guard measuredWidth > 0 else { return }
        let end = Layout(reading, font: Self.font, width: measuredWidth)
        endHeight = end.height
        if let previous {
            let start = Layout(previous, font: Self.font, width: measuredWidth)
            startHeight = start.height
            var old = Dictionary(uniqueKeysWithValues: start.glyphs.map { ($0.glyph.key, $0) })
            tracks = end.glyphs.map { (old.removeValue(forKey: $0.glyph.key), $0) }
            tracks += start.glyphs.filter { old[$0.glyph.key] != nil }.map { ($0, nil) }
        } else {
            startHeight = endHeight
            tracks = end.glyphs.map { (nil, $0) }
        }
        invalidateIntrinsicContentSize()
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let height = Self.font.lineHeight.rounded(.up)
        func drawGlyph(_ text: String, at origin: CGPoint, offset: CGFloat = 0, alpha: CGFloat = 1) {
            guard alpha > 0, text != " " else { return }
            context.saveGState()
            context.setAlpha(alpha)
            context.clip(to: CGRect(x: 0, y: origin.y, width: bounds.width, height: height))
            (text as NSString).draw(at: CGPoint(x: origin.x, y: origin.y + offset * height), withAttributes: attributes)
            context.restoreGState()
        }

        for (from, to) in tracks {
            if progress == 1 {
                if let to { drawGlyph(to.glyph.text, at: to.origin) }
            } else if let from, let to {
                let origin = CGPoint(x: from.origin.x + (to.origin.x - from.origin.x) * progress,
                                     y: from.origin.y + (to.origin.y - from.origin.y) * progress)
                if let first = from.glyph.wheel, let last = to.glyph.wheel {
                    let position = last.position(from: first, progress: progress)
                    let lower = floor(position)
                    let fraction = position - lower
                    drawGlyph(last.digit(at: lower), at: origin, offset: -fraction)
                    if fraction > 0 { drawGlyph(last.digit(at: lower + 1), at: origin, offset: 1 - fraction) }
                } else {
                    drawGlyph(to.glyph.text, at: origin)
                }
            } else if let from {
                drawGlyph(from.glyph.text, at: from.origin, offset: -direction * progress, alpha: 1 - progress)
            } else if let to {
                drawGlyph(to.glyph.text, at: to.origin, offset: direction * (1 - progress), alpha: progress)
            }
        }
    }
}
