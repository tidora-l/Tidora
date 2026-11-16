import Foundation

enum InsightsFormatting {
    static func rate(_ value: Double?) -> String {
        guard let value else { return "—" }
        return String(format: "%.2f /h", value)
    }

    static func percent(_ value: Double) -> String {
        String(format: "%.0f%%", value * 100)
    }

    static func activeHours(_ seconds: TimeInterval) -> String {
        let hours = seconds / 3600.0
        if hours < 0.1 {
            return String(format: "%.0f min", max(0, seconds / 60.0).rounded())
        }
        if hours < 10 {
            return String(format: "%.2f active h", hours)
        }
        return String(format: "%.1f active h", hours)
    }

    static func tripDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }

    static func tripDateTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d · h:mm a"
        return formatter.string(from: date)
    }

    static func catchLabel(_ count: Int) -> String {
        count == 1 ? "1 catch" : "\(count) catches"
    }

    static func tripLabel(_ count: Int) -> String {
        count == 1 ? "1 trip" : "\(count) trips"
    }
}
