import Foundation

/// Temporary local stub until debrief APIs are available.
final class LocalDebriefStore: DebriefPort {
    func fetchInsights() async throws -> [DebriefInsight] {
        [
            DebriefInsight(
                id: "insight-001",
                tripID: "trip-001",
                headline: "Sunrise window worked",
                summary: "Most strikes happened in the first 40 minutes after sunrise.",
                createdAt: Date().addingTimeInterval(-80_000)
            ),
            DebriefInsight(
                id: "insight-002",
                tripID: "trip-002",
                headline: "Lure contrast was too low",
                summary: "Darker water called for a higher-contrast soft bait.",
                createdAt: Date().addingTimeInterval(-160_000)
            )
        ]
    }
}
