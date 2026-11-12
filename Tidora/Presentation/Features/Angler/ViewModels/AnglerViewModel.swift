import Foundation
import Observation

@Observable
@MainActor
final class AnglerViewModel {
    private(set) var pulsePhase: ScreenPhase<ServicePulse> = .idle
    private(set) var termsURL: URL
    private(set) var privacyURL: URL
    private(set) var supportURL: URL
    private(set) var measurementSystem: MeasurementSystemPreference

    private let checkServicePulse: CheckServicePulseWorkflow
    private let preferences: PreferencesStore

    init(
        checkServicePulse: CheckServicePulseWorkflow,
        preferences: PreferencesStore,
        termsURL: URL = AppEnvironment.termsOfServiceURL,
        privacyURL: URL = AppEnvironment.privacyPolicyURL,
        supportURL: URL = AppEnvironment.supportURL
    ) {
        self.checkServicePulse = checkServicePulse
        self.preferences = preferences
        self.termsURL = termsURL
        self.privacyURL = privacyURL
        self.supportURL = supportURL
        self.measurementSystem = MeasurementSystemPreference.resolved(from: preferences)
    }

    func onAppear() {
        measurementSystem = MeasurementSystemPreference.resolved(from: preferences)
        guard case .idle = pulsePhase else { return }
        Task { await checkPulse() }
    }

    func setMeasurementSystem(_ system: MeasurementSystemPreference) {
        measurementSystem = system
        preferences.setString(system.rawValue, forKey: PreferenceKey.measurementSystem)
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
