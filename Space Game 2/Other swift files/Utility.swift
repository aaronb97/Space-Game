import Foundation

func formatDistance(_ kilometers: Double, useFractionalMillions: Bool = false) -> String {
  if kilometers >= 1e12 {
    return String(format: "%.1f light years", kilometers / 9.461e12)
  }
  return FormattedMeasurement.kilometers(kilometers, useFractionalMillions: useFractionalMillions)
    .text
}

func formatSpeed(_ kilometersPerHour: Double) -> String {
  FormattedMeasurement.speed(kilometersPerHour).text
}

struct FormattedMeasurement {
  let number: String
  let unit: String
  // Order of magnitude of the last displayed digit, for aligning wheels when units change.
  let lastPlace: Int
  var text: String { number + " " + unit }

  static func speed(_ value: Double) -> Self {
    let percent = 100 * (value / Flight.lightSpeed)
    if percent >= 10 {
      let number: String
      if percent > 99.99 {
        number = ">99.99%"
      } else {
        number = String(format: percent >= 99.9 ? "%.2f%%" : "%.1f%%", percent)
      }
      return Self(number: number, unit: "of light speed", lastPlace: percent >= 99.9 ? 5 : 6)
    }

    let km = kilometers(value)
    return Self(number: km.number, unit: km.unit + " / hour", lastPlace: km.lastPlace)
  }

  static func kilometers(_ value: Double, useFractionalMillions: Bool = false) -> Self {
    if value >= 1e9 {
      return Self(number: String(format: "%.1f", value / 1e9), unit: "billion km", lastPlace: 8)
    }
    if value >= 1e6 || useFractionalMillions {
      return Self(number: String(format: "%.1f", value / 1e6), unit: "million km", lastPlace: 5)
    }
    return Self(number: Int(value).formatted(), unit: "km", lastPlace: 0)
  }
}

struct TimePart {
  let unit: String
  let total: Int
  let radix: Int?
  var value: Int { radix.map { total % $0 } ?? total }

  static func visible(in seconds: Int, includingSeconds: Bool = false) -> ArraySlice<Self> {
    guard seconds >= 60 || includingSeconds else { return [] }
    let days = seconds / 86_400
    var parts = [
      Self(unit: "c", total: days / 36_500, radix: nil),
      Self(unit: "y", total: days / 365, radix: 100),
      Self(unit: "d", total: days, radix: 365),
      Self(unit: "h", total: seconds / 3_600, radix: 24),
      Self(unit: "m", total: seconds / 60, radix: 60),
    ].drop(while: { $0.value == 0 })
    if includingSeconds { parts.append(Self(unit: "s", total: seconds, radix: 60)) }
    return parts
  }
}

func formatTime(_ seconds: Int) -> String {
  let parts = TimePart.visible(in: seconds)
  return parts.isEmpty ? "< 1 minute" : parts.map { "\($0.value)\($0.unit)" }.joined(separator: " ")
}

func solarSystemLeadText(_ lead: TimeInterval) -> String? {
  guard lead >= 1 else { return nil }
  let seconds = Int(lead)
  let elapsed = formatFlightInterval(TimeInterval(seconds))
  return "Solar system is \(elapsed) ahead"
}

func formatFlightInterval(_ duration: TimeInterval) -> String {
  let seconds = Int(ceil(duration))
  return seconds < 60 ? "\(seconds)s" : formatTime(seconds)
}
