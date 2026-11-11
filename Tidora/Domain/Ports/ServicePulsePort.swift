import Foundation

protocol ServicePulsePort {
    func fetchPulse() async throws -> ServicePulse
}
