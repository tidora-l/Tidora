import Foundation
import Observation
import UIKit

struct AnglerPersonalBest: Identifiable, Equatable {
    var id: String { catchEntry.id }
    var tripID: String
    var catchEntry: CatchEntry
    var spotName: String
}

@Observable
@MainActor
final class AnglerViewModel {
    private(set) var measurementSystem: MeasurementSystemPreference
    private(set) var displayName: String = "Guest angler"
    private(set) var accountEmail: String = ""
    private(set) var isSignedIn = false
    private(set) var avatarImage: UIImage?
    private(set) var longestCatch: AnglerPersonalBest?
    private(set) var heaviestCatch: AnglerPersonalBest?
    private(set) var hasAnyCompletedTrip = false
    private(set) var isSyncing = false
    private(set) var isLoggingOut = false
    private(set) var isDeletingAccount = false
    private(set) var statusMessage: String?
    private(set) var termsURL: URL
    private(set) var privacyURL: URL
    private(set) var supportURL: URL

    var selectedCatchBest: AnglerPersonalBest?
    var openedTrip: TripSession?
    var showEditProfile = false

    private let preferences: PreferencesStore
    private let authProfileStore: AuthProfileStore
    private let authRemote: AuthRemote
    private let cloudSync: CloudSyncCoordinator
    private let tripStore: TripSessionPort
    private let weatherSnapshotStore: WeatherSnapshotPort

    var onLogout: (() -> Void)?
    var onSyncCompleted: (() -> Void)?
    var onOpenWorkbench: (() -> Void)?

    private let localNameKey = PreferenceKey.localAnglerDisplayName
    private let localAvatarFile = "angler_avatar.jpg"

    init(
        preferences: PreferencesStore,
        authProfileStore: AuthProfileStore,
        authRemote: AuthRemote,
        cloudSync: CloudSyncCoordinator,
        tripStore: TripSessionPort,
        weatherSnapshotStore: WeatherSnapshotPort,
        termsURL: URL = AppEnvironment.termsOfServiceURL,
        privacyURL: URL = AppEnvironment.privacyPolicyURL,
        supportURL: URL = AppEnvironment.supportURL
    ) {
        self.preferences = preferences
        self.authProfileStore = authProfileStore
        self.authRemote = authRemote
        self.cloudSync = cloudSync
        self.tripStore = tripStore
        self.weatherSnapshotStore = weatherSnapshotStore
        self.termsURL = termsURL
        self.privacyURL = privacyURL
        self.supportURL = supportURL
        self.measurementSystem = MeasurementSystemPreference.resolved(from: preferences)
        refresh()
    }

    var appVersionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        return "Tidora \(version) (\(build))"
    }

    var showFirstTripEmptyState: Bool {
        !hasAnyCompletedTrip && longestCatch == nil && heaviestCatch == nil
    }

    func onAppear() {
        refresh()
    }

    func refresh() {
        measurementSystem = MeasurementSystemPreference.resolved(from: preferences)
        refreshAccount()
        refreshAvatar()
        refreshPersonalBests()
    }

    func refreshAccount() {
        if let profile = authProfileStore.profile {
            isSignedIn = true
            accountEmail = profile.email
            let local = preferences.string(forKey: localNameKey)?.trimmingCharacters(in: .whitespacesAndNewlines)
            if let local, !local.isEmpty {
                displayName = local
            } else if !profile.displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                displayName = profile.displayName
            } else {
                displayName = "Guest angler"
            }
        } else {
            isSignedIn = false
            accountEmail = ""
            let local = preferences.string(forKey: localNameKey)?.trimmingCharacters(in: .whitespacesAndNewlines)
            displayName = (local?.isEmpty == false) ? local! : "Guest angler"
        }
    }

    func setMeasurementSystem(_ system: MeasurementSystemPreference) {
        measurementSystem = system
        preferences.setString(system.rawValue, forKey: PreferenceKey.measurementSystem)
    }

    func saveLocalProfile(displayName rawName: String, avatarJPEGData: Data?) {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            preferences.setString(nil, forKey: localNameKey)
        } else {
            preferences.setString(trimmed, forKey: localNameKey)
        }

        if let avatarJPEGData {
            let url = avatarFileURL()
            try? avatarJPEGData.write(to: url, options: .atomic)
        }

        refreshAccount()
        refreshAvatar()
        showEditProfile = false
    }

    func clearLocalAvatar() {
        try? FileManager.default.removeItem(at: avatarFileURL())
        refreshAvatar()
    }

    func openBest(_ best: AnglerPersonalBest) {
        selectedCatchBest = best
    }

    @discardableResult
    func openTrip(for best: AnglerPersonalBest) -> TripSession? {
        let trip = try? tripStore.loadCompletedTrips().first { $0.id == best.tripID }
        openedTrip = trip
        return trip
    }

    func weatherSnapshot(for tripID: String) -> WeatherSnapshotPayload? {
        try? weatherSnapshotStore.loadSnapshot(tripID: tripID)
    }

    func syncNow() {
        guard !isSyncing else { return }
        isSyncing = true
        statusMessage = nil
        Task { @MainActor in
            do {
                try await cloudSync.syncNow()
                statusMessage = "Cloud sync complete."
                onSyncCompleted?()
                refreshPersonalBests()
            } catch {
                statusMessage = error.localizedDescription
            }
            isSyncing = false
        }
    }

    func logout() {
        guard !isLoggingOut else { return }
        isLoggingOut = true
        statusMessage = nil
        Task { @MainActor in
            do {
                try await authRemote.logout()
            } catch {
                // Still clear the local session even if the network call fails.
                AppLogger.error("Remote logout failed: \(error.localizedDescription)")
            }
            isLoggingOut = false
            onLogout?()
        }
    }

    func deleteAccount(clearLocalRecords: Bool) {
        guard !isDeletingAccount else { return }
        isDeletingAccount = true
        statusMessage = nil
        Task { @MainActor in
            do {
                try await authRemote.deleteAccount()
                if clearLocalRecords {
                    try? clearLocalTripRecords()
                    clearLocalAvatar()
                    preferences.setString(nil, forKey: localNameKey)
                }
                isDeletingAccount = false
                onLogout?()
            } catch {
                isDeletingAccount = false
                statusMessage = error.localizedDescription
                AppLogger.error("Delete account failed: \(error.localizedDescription)")
            }
        }
    }

    func clearLocalTripRecords() throws {
        try tripStore.replaceAllCompletedTrips([])
        try tripStore.saveActiveTrip(nil)
        refreshPersonalBests()
        statusMessage = "Local trip records cleared on this iPhone."
    }

    func openWorkbench() {
        onOpenWorkbench?()
    }

    private func refreshAvatar() {
        let url = avatarFileURL()
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let image = UIImage(data: data) else {
            avatarImage = nil
            return
        }
        avatarImage = image
    }

    private func refreshPersonalBests() {
        do {
            let trips = try tripStore.loadCompletedTrips().filter { $0.status == .completed }
            hasAnyCompletedTrip = !trips.isEmpty

            var longest: AnglerPersonalBest?
            var heaviest: AnglerPersonalBest?
            for trip in trips {
                let spot = trip.spot?.name.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
                    ?? "Unspecified spot"
                for entry in trip.catches {
                    if let length = entry.lengthCm, length > 0 {
                        if longest == nil || length > (longest?.catchEntry.lengthCm ?? 0) {
                            longest = AnglerPersonalBest(
                                tripID: trip.id,
                                catchEntry: entry,
                                spotName: spot
                            )
                        }
                    }
                    if let weight = entry.weightKg, weight > 0 {
                        if heaviest == nil || weight > (heaviest?.catchEntry.weightKg ?? 0) {
                            heaviest = AnglerPersonalBest(
                                tripID: trip.id,
                                catchEntry: entry,
                                spotName: spot
                            )
                        }
                    }
                }
            }
            longestCatch = longest
            heaviestCatch = heaviest
        } catch {
            hasAnyCompletedTrip = false
            longestCatch = nil
            heaviestCatch = nil
            AppLogger.error("Failed to load personal bests: \(error.localizedDescription)")
        }
    }

    private func avatarFileURL() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return docs.appendingPathComponent(localAvatarFile)
    }
}

private extension String {
    var nilIfEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
