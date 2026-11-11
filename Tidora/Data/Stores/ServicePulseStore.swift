import Foundation

final class ServicePulseStore: ServicePulsePort {
    private let remote: ServicePulseRemote

    init(remote: ServicePulseRemote) {
        self.remote = remote
    }

    func fetchPulse() async throws -> ServicePulse {
        let dto = try await remote.fetchPulse()
        return ServicePulseMapper.map(dto)
    }
}
