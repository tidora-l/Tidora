import Foundation
import Observation
import UIKit

@Observable
@MainActor
final class AnglerViewModel {
    private(set) var measurementSystem: MeasurementSystemPreference
    private(set) var displayName: String = "Guest angler"
    private(set) var accountEmail: String = ""
    private(set) var isSignedIn = false
    private(set) var avatarImage: UIImage?
    private(set) var homeBackgroundImage: UIImage?
    private(set) var hasAnyCompletedTrip = false
    private(set) var isSyncing = false
    private(set) var isLoggingOut = false
    private(set) var isDeletingAccount = false
    private(set) var atlasSpeciesStats: [InsightsSpeciesStat] = []
    private(set) var termsURL: URL
    private(set) var privacyURL: URL
    private(set) var supportURL: URL

    var statusMessage: String?
    var openedTrip: TripSession?
    var showEditProfile = false
    var showFishAtlas = false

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
    private let localHomeBackgroundFile = "angler_home_background.jpg"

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
        !hasAnyCompletedTrip
    }

    var unlockedAtlasCount: Int {
        atlasSpeciesStats.filter(\.isUnlocked).count
    }

    func onAppear() {
        refresh()
    }

    func refresh() {
        measurementSystem = MeasurementSystemPreference.resolved(from: preferences)
        refreshAccount()
        refreshAvatar()
        refreshHomeBackground()
        refreshAtlas()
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

    func setHomeBackground(_ jpegData: Data) {
        try? jpegData.write(to: homeBackgroundFileURL(), options: .atomic)
        refreshHomeBackground()
    }

    func clearHomeBackground() {
        try? FileManager.default.removeItem(at: homeBackgroundFileURL())
        refreshHomeBackground()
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
                refreshAtlas()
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
                    clearHomeBackground()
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
        refreshAtlas()
        statusMessage = "Local trip records cleared on this iPhone."
    }

    func openWorkbench() {
        onOpenWorkbench?()
    }

    private func refreshAvatar() {
        avatarImage = loadImage(at: avatarFileURL())
    }

    private func refreshAtlas() {
        do {
            let trips = try tripStore.loadCompletedTrips().filter { $0.status == .completed }
            hasAnyCompletedTrip = !trips.isEmpty
            var weatherByTrip: [String: WeatherSnapshotPayload] = [:]
            for trip in trips {
                if let snapshot = try? weatherSnapshotStore.loadSnapshot(tripID: trip.id) {
                    weatherByTrip[trip.id] = snapshot
                }
            }
            let report = InsightsStatsEngine.build(
                trips: trips,
                weatherByTripID: weatherByTrip,
                period: .allTime,
                spotFilter: .all
            )
            atlasSpeciesStats = report.speciesStats
        } catch {
            hasAnyCompletedTrip = false
            atlasSpeciesStats = []
            AppLogger.error("Failed to build fish atlas: \(error.localizedDescription)")
        }
    }

    private func refreshHomeBackground() {
        homeBackgroundImage = loadImage(at: homeBackgroundFileURL())
    }

    private func loadImage(at url: URL) -> UIImage? {
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let image = UIImage(data: data) else {
            return nil
        }
        return image
    }

    private func avatarFileURL() -> URL {
        documentFileURL(localAvatarFile)
    }

    private func homeBackgroundFileURL() -> URL {
        documentFileURL(localHomeBackgroundFile)
    }

    private func documentFileURL(_ name: String) -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return docs.appendingPathComponent(name)
    }
}
