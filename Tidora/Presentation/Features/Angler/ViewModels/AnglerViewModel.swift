import Foundation
import Observation

@Observable
@MainActor
final class AnglerViewModel {
    private(set) var pulsePhase: ScreenPhase<ServicePulse> = .idle
    private(set) var termsURL: URL
    private(set) var privacyURL: URL
    private(set) var supportURL: URL

    private let checkServicePulse: CheckServicePulseWorkflow

    init(
        checkServicePulse: CheckServicePulseWorkflow,
        termsURL: URL = AppEnvironment.termsOfServiceURL,
        privacyURL: URL = AppEnvironment.privacyPolicyURL,
        supportURL: URL = AppEnvironment.supportURL
    ) {
        self.checkServicePulse = checkServicePulse
        self.termsURL = termsURL
        self.privacyURL = privacyURL
        self.supportURL = supportURL
    }

    func onAppear() {
        guard case .idle = pulsePhase else { return }
        Task { await checkPulse() }
    }

    func retryPulse() {
        Task { await checkPulse() }
    }

    private func checkPulse() async {
        pulsePhase = .loading

        do {
            let pulse = try await checkServicePulse.run()
            pulsePhase = .ready(pulse)
        } catch {
            pulsePhase = .failed(error.localizedDescription)
        }
    }
}
