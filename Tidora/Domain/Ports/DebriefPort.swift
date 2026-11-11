import Foundation

protocol DebriefPort {
    func fetchInsights() async throws -> [DebriefInsight]
}
