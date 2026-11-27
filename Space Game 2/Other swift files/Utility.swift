import UIKit

func setView(view: UIView, hide: Bool) {
    guard view.isHidden != hide else { return }
    UIView.transition(with: view, duration: 0.5, options: .transitionCrossDissolve) {
        view.isHidden = hide
    }
}

func formatDistance(_ kilometers: Double) -> String {
    if kilometers >= 1e12 {
        return String(format: "%.1f light years", kilometers / 9.461e12)
    }
    return formatKilometers(kilometers)
}

func formatSpeed(_ kilometersPerHour: Double) -> String {
    if kilometersPerHour >= 1.079e8 {
        return String(format: "%.1f times light speed", kilometersPerHour / 1.079e9)
    }
    return "\(formatKilometers(kilometersPerHour)) / hour"
}

private func formatKilometers(_ kilometers: Double) -> String {
    if kilometers >= 1e9 {
        return String(format: "%.1f billion km", kilometers / 1e9)
    }
    if kilometers >= 1e6 {
        return String(format: "%.1f million km", kilometers / 1e6)
    }
    return "\(Int(kilometers).formatted()) km"
}

func formatTime(_ seconds: Int) -> String {
    guard seconds >= 60 else { return "< 1 minute" }
    let totalDays = seconds / 86_400
    let parts = [(totalDays / 36_500, "c"), (totalDays / 365 % 100, "y"), (totalDays % 365, "d"),
                 (seconds / 3_600 % 24, "h"), (seconds / 60 % 60, "m")]
    return parts.drop(while: { $0.0 == 0 }).map { "\($0.0)\($0.1)" }.joined(separator: " ")
}
