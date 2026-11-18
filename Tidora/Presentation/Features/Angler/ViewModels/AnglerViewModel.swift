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
    private(set) var isChangingPassword = false
    private(set) var isLoadingBlockedUsers = false
    private(set) var blockedUsers: [BlockedUserItem] = []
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
    private let socialRemote: SocialRemote?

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
        socialRemote: SocialRemote? = nil,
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
        self.socialRemote = socialRemote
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
        Task {
            await loadBlockedUsers()
            await hydrateCoverFromServerIfNeeded()
        }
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
        Task { await uploadHomeBackgroundToServer(jpegData) }
    }

    func clearHomeBackground() {
        try? FileManager.default.removeItem(at: homeBackgroundFileURL())
        refreshHomeBackground()
        Task { await clearHomeBackgroundOnServer() }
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

    /// Returns `nil` on success, otherwise an error message for the sheet.
    func changePassword(currentPassword: String, newPassword: String) async -> String? {
        guard !isChangingPassword else { return "Password update already in progress." }
        isChangingPassword = true
        statusMessage = nil
        defer { isChangingPassword = false }
        do {
            try await authRemote.changePassword(
                currentPassword: currentPassword,
                newPassword: newPassword
            )
            statusMessage = "Password updated."
            return nil
        } catch {
            AppLogger.error("Change password failed: \(error.localizedDescription)")
            return error.localizedDescription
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

    func loadBlockedUsers() async {
        guard isSignedIn else {
            blockedUsers = []
            return
        }
        guard let socialRemote else {
            statusMessage = "Blocked list is unavailable."
            return
        }
        guard !isLoadingBlockedUsers else { return }
        isLoadingBlockedUsers = true
        defer { isLoadingBlockedUsers = false }
        do {
            blockedUsers = try await socialRemote.listBlocks()
                .sorted {
                    ($0.user.displayName.localizedCaseInsensitiveCompare($1.user.displayName))
                        == .orderedAscending
                }
        } catch {
            statusMessage = error.localizedDescription
            AppLogger.error("Load blocked users failed: \(error.localizedDescription)")
        }
    }

    func unblockUser(userID: String) async {
        guard let socialRemote else {
            statusMessage = "Blocked list is unavailable."
            return
        }
        do {
            blockedUsers = try await socialRemote.unblock(userID: userID)
                .sorted {
                    ($0.user.displayName.localizedCaseInsensitiveCompare($1.user.displayName))
                        == .orderedAscending
                }
            statusMessage = "User unblocked."
        } catch {
            statusMessage = error.localizedDescription
            AppLogger.error("Unblock user failed: \(error.localizedDescription)")
        }
    }

    func deleteTripRecord(id: String) async {
        do {
            try await cloudSync.deleteTrip(id: id)
            if openedTrip?.id == id {
                openedTrip = nil
            }
            refreshAtlas()
            statusMessage = "Trip record deleted."
        } catch {
            statusMessage = error.localizedDescription
            AppLogger.error("Delete trip failed: \(error.localizedDescription)")
        }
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

    private func uploadHomeBackgroundToServer(_ jpegData: Data) async {
        guard isSignedIn else { return }
        do {
            let objectPath = try await SupabaseStorageClient.shared.uploadJPEG(
                jpegData,
                folder: .images,
                fileName: "cover_\(UUID().uuidString).jpg"
            )
            let publicURL = SupabaseStorageClient.shared.publicURL(for: objectPath)?.absoluteString
            _ = try await authRemote.updateCover(objectPath: objectPath, publicURL: publicURL)
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func clearHomeBackgroundOnServer() async {
        guard isSignedIn else { return }
        do {
            _ = try await authRemote.updateCover(objectPath: nil, publicURL: nil)
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    /// When this device has no local cover cache, pull the account cover from the server.
    private func hydrateCoverFromServerIfNeeded() async {
        guard isSignedIn else { return }
        if FileManager.default.fileExists(atPath: homeBackgroundFileURL().path) {
            return
        }
        do {
            let user = try await authRemote.me()
            guard
                let urlString = user.coverPublicURL,
                let url = URL(string: urlString)
            else {
                return
            }
            // Prefer Kingfisher disk/memory cache keyed by the Supabase public URL.
            let image = try await KingfisherImageCacheBootstrap.retrieveImage(from: url)
            guard let jpeg = ImageCompressor.jpegData(from: image, options: .cover) else {
                return
            }
            try? jpeg.write(to: homeBackgroundFileURL(), options: .atomic)
            refreshHomeBackground()
        } catch {
            // Soft failure — cover is optional chrome.
        }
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
