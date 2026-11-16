import Foundation

enum ChallengeFormatting {
    static func localRange(startsAt: Date, endsAt: Date) -> String {
        "\(localDateTime(startsAt)) – \(localDateTime(endsAt))"
    }

    static func localDateTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d · h:mm a"
        formatter.timeZone = .current
        return formatter.string(from: date)
    }

    static func blurredArea(_ label: String) -> String {
        let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 4 else { return "Area nearby" }
        return String(trimmed.prefix(3)) + "···"
    }

    static func catchLabel(_ count: Int?) -> String {
        guard let count else { return "Not submitted" }
        return count == 1 ? "1 recorded catch" : "\(count) recorded catches"
    }

    static func hours(_ seconds: TimeInterval?) -> String {
        guard let seconds else { return "—" }
        let hours = seconds / 3600.0
        if hours < 0.1 {
            return String(format: "%.0f min", max(0, seconds / 60.0).rounded())
        }
        return String(format: "%.2f h", hours)
    }

    static func rate(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.2f /h", value)
    }

    static func length(_ cm: Double?) -> String {
        guard let cm else { return "—" }
        return String(format: "%.1f cm", cm)
    }
}
