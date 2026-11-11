import Foundation

struct CheckServicePulseWorkflow {
    private let servicePulsePort: ServicePulsePort

    init(servicePulsePort: ServicePulsePort) {
        self.servicePulsePort = servicePulsePort
    }

    func run() async throws -> ServicePulse {
        try await servicePulsePort.fetchPulse()
    }
}
