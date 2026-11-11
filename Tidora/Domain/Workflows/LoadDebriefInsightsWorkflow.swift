import Foundation

struct LoadDebriefInsightsWorkflow {
    private let debriefPort: DebriefPort

    init(debriefPort: DebriefPort) {
        self.debriefPort = debriefPort
    }

    func run() async throws -> [DebriefInsight] {
        try await debriefPort.fetchInsights()
    }
}
