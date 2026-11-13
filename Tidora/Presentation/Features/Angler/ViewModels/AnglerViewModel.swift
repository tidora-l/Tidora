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
    private(set) var accountName: String = "Angler"
    private(set) var accountEmail: String = ""
    private(set) var isSyncing = false
    private(set) var syncMessage: String?

    private let checkServicePulse: CheckServicePulseWorkflow
    private let preferences: PreferencesStore
    private let authProfileStore: AuthProfileStore
    private let cloudSync: CloudSyncCoordinator
    var onLogout: (() -> Void)?
    var onSyncCompleted: (() -> Void)?

    init(
        checkServicePulse: CheckServicePulseWorkflow,
        preferences: PreferencesStore,
        authProfileStore: AuthProfileStore,
        cloudSync: CloudSyncCoordinator,
        termsURL: URL = AppEnvironment.termsOfServiceURL,
        privacyURL: URL = AppEnvironment.privacyPolicyURL,
        supportURL: URL = AppEnvironment.supportURL
    ) {
        self.checkServicePulse = checkServicePulse
        self.preferences = preferences
        self.authProfileStore = authProfileStore
        self.cloudSync = cloudSync
        self.termsURL = termsURL
        self.privacyURL = privacyURL
        self.supportURL = supportURL
        self.measurementSystem = MeasurementSystemPreference.resolved(from: preferences)
        refreshAccount()
    }

    func onAppear() {
        measurementSystem = MeasurementSystemPreference.resolved(from: preferences)
        refreshAccount()
        guard case .idle = pulsePhase else { return }
        Task { await checkPulse() }
    }

    func refreshAccount() {
        if let profile = authProfileStore.profile {
            accountName = profile.displayName.isEmpty ? "Angler" : profile.displayName
            accountEmail = profile.email
        } else {
            accountName = "Angler"
            accountEmail = ""
        }
    }

    func setMeasurementSystem(_ system: MeasurementSystemPreference) {
        measurementSystem = system
        preferences.setString(system.rawValue, forKey: PreferenceKey.measurementSystem)
    }

    func retryPulse() {
        Task { await checkPulse() }
    }

    func syncNow() {
        guard !isSyncing else { return }
        isSyncing = true
        syncMessage = nil
        Task { @MainActor in
            do {
                try await cloudSync.syncNow()
                syncMessage = "Cloud sync complete."
                onSyncCompleted?()
            } catch {
                syncMessage = error.localizedDescription
            }
            isSyncing = false
        }
    }

    func logout() {
        onLogout?()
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
