import Foundation

enum DurationText {
    static func format(_ seconds: TimeInterval) -> String {
        TripTimelineCalculator.formatDuration(seconds)
    }

    static func rate(_ value: Double) -> String {
        String(format: "%.2f / hr", value)
    }
}
