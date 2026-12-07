import Foundation
import Observation
import Photos
import UIKit

@Observable
@MainActor
final class AnglerViewModel {
    private(set) var measurementSystem: MeasurementSystemPreference
    private(set) var saveCatchPhotosToAlbum = false
    private(set) var displayName: String = "Guest angler"
    private(set) var signature: String = ""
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

    private let localNameKey = AppPreferenceKey.localAnglerDisplayName
    private let localSignatureKey = AppPreferenceKey.localAnglerSignature
    static let signatureMaxLength = 23
    private let localAvatarFile = "angler_avatar.jpg"
    /// Account that owns the cached avatar file, so a previous account's photo is never shown.
    private let avatarOwnerKey = "angler.avatarOwnerID"
    /// Server URL the cached avatar was downloaded from.
    private let avatarSourceURLKey = "angler.avatarSourceURL"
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
        self.saveCatchPhotosToAlbum = preferences.bool(forKey: AppPreferenceKey.saveCatchPhotosToAlbum)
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
        // Local chrome is cheap; remote extras are gated by TTL so tab switches stay snappy.
        refresh()
        Task {
            await refreshRemoteProfileFieldsIfNeeded(force: false)
            await loadBlockedUsers(force: false)
            await hydrateCoverFromServerIfNeeded(force: false)
        }
    }

    func refresh() {
        measurementSystem = MeasurementSystemPreference.resolved(from: preferences)
        saveCatchPhotosToAlbum = preferences.bool(forKey: AppPreferenceKey.saveCatchPhotosToAlbum)
        refreshAccount()
        refreshAvatar()
        refreshHomeBackground()
        refreshAtlas()
    }

    /// Pull-to-refresh: local profile plus the latest cloud trips, blocks, cover, and avatar.
    func refreshFromPull() async {
        refresh()
        guard isSignedIn else { return }
        do {
            try await cloudSync.syncNow()
            refreshAtlas()
        } catch {
            statusMessage = error.localizedDescription
        }
        await loadBlockedUsers(force: true)
        await refreshRemoteProfileAssets()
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
        // Signed-in accounts treat the auth profile (login /me) as source of truth so
        // seed/server signature updates are not stuck behind LocalAnglerSignature.
        let localSignature = Self.normalizedSignature(
            preferences.string(forKey: localSignatureKey)
        )
        if isSignedIn, let profile = authProfileStore.profile {
            let profileSignature = Self.normalizedSignature(profile.signature)
            signature = profileSignature.isEmpty ? localSignature : profileSignature
        } else if !localSignature.isEmpty {
            signature = localSignature
        } else {
            signature = ""
        }
    }

    func setMeasurementSystem(_ system: MeasurementSystemPreference) {
        measurementSystem = system
        preferences.setString(system.rawValue, forKey: AppPreferenceKey.measurementSystem)
    }

    func setSaveCatchPhotosToAlbum(_ enabled: Bool) {
        saveCatchPhotosToAlbum = enabled
        preferences.setBool(enabled, forKey: AppPreferenceKey.saveCatchPhotosToAlbum)
        guard enabled else { return }
        Task {
            _ = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        }
    }

    func saveLocalProfile(displayName rawName: String, signature rawSignature: String, avatarJPEGData: Data?) {
        let trimmed = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            preferences.setString(nil, forKey: localNameKey)
        } else {
            preferences.setString(trimmed, forKey: localNameKey)
        }

        let nextSignature = Self.normalizedSignature(rawSignature)
        if nextSignature.isEmpty {
            preferences.setString(nil, forKey: localSignatureKey)
        } else {
            preferences.setString(nextSignature, forKey: localSignatureKey)
        }

        if let profile = authProfileStore.profile {
            let nextName = trimmed.isEmpty ? profile.displayName : trimmed
            try? authProfileStore.save(
                AuthUserProfile(
                    id: profile.id,
                    email: profile.email,
                    displayName: nextName,
                    signature: nextSignature.isEmpty ? nil : nextSignature
                )
            )
        }

        if let avatarJPEGData {
            let url = avatarFileURL()
            try? avatarJPEGData.write(to: url, options: .atomic)
            markAvatarCache(sourceURL: nil)
            Task { await uploadAvatarToServer(avatarJPEGData) }
        }

        refreshAccount()
        refreshAvatar()
        showEditProfile = false

        if isSignedIn {
            Task {
                await uploadProfileToServer(
                    displayName: trimmed.isEmpty ? nil : trimmed,
                    signature: nextSignature
                )
            }
        }
    }

    static func normalizedSignature(_ raw: String?) -> String {
        let trimmed = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        if trimmed.count <= signatureMaxLength { return trimmed }
        return String(trimmed.prefix(signatureMaxLength))
    }

    func clearLocalAvatar() {
        removeCachedAvatar()
        refreshAvatar()
        Task { await clearAvatarOnServer() }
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
                DataFreshnessGate.shared.invalidate(
                    .spotsTrips,
                    .insightsTrips,
                    .challengesList,
                    .stories
                )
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

    func loadBlockedUsers(force: Bool = true) async {
        guard isSignedIn else {
            blockedUsers = []
            return
        }
        guard let socialRemote else {
            statusMessage = "Blocked list is unavailable."
            return
        }
        guard !isLoadingBlockedUsers else { return }
        let gate = DataFreshnessGate.shared
        guard gate.begin(
            .anglerBlockedUsers,
            ttl: DataFreshnessGate.TTL.anglerRemote,
            force: force || blockedUsers.isEmpty
        ) else {
            return
        }
        isLoadingBlockedUsers = true
        defer { isLoadingBlockedUsers = false }
        do {
            blockedUsers = try await socialRemote.listBlocks()
                .sorted {
                    ($0.user.displayName.localizedCaseInsensitiveCompare($1.user.displayName))
                        == .orderedAscending
                }
            gate.end(.anglerBlockedUsers, success: true)
        } catch {
            gate.end(.anglerBlockedUsers, success: false)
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
        if let owner = preferences.string(forKey: avatarOwnerKey),
           let currentID = authProfileStore.profile?.id,
           owner != currentID {
            avatarImage = nil
            return
        }
        avatarImage = loadImage(at: avatarFileURL())
    }

    /// Mirrors the account avatar from the server into the local cache file.
    private func syncAvatar(from user: AuthUserDTO) async {
        let remote = user.avatarPublicURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let ownedByUser = preferences.string(forKey: avatarOwnerKey) == user.id
        let hasFile = FileManager.default.fileExists(atPath: avatarFileURL().path)

        guard !remote.isEmpty, let url = URL(string: remote) else {
            if !ownedByUser {
                removeCachedAvatar()
                refreshAvatar()
            }
            return
        }

        let cachedSource = preferences.string(forKey: avatarSourceURLKey)
        if ownedByUser, hasFile, cachedSource == remote || cachedSource == nil {
            return
        }

        do {
            let image = try await KingfisherImageCacheBootstrap.retrieveImage(from: url)
            guard let jpeg = ImageCompressor.jpegData(from: image, options: .profile) else { return }
            try? jpeg.write(to: avatarFileURL(), options: .atomic)
            preferences.setString(user.id, forKey: avatarOwnerKey)
            preferences.setString(remote, forKey: avatarSourceURLKey)
            refreshAvatar()
        } catch {
            AppLogger.error("Avatar download failed: \(error.localizedDescription)")
        }
    }

    private func markAvatarCache(sourceURL: String?) {
        preferences.setString(authProfileStore.profile?.id, forKey: avatarOwnerKey)
        preferences.setString(sourceURL, forKey: avatarSourceURLKey)
    }

    private func removeCachedAvatar() {
        try? FileManager.default.removeItem(at: avatarFileURL())
        preferences.setString(nil, forKey: avatarOwnerKey)
        preferences.setString(nil, forKey: avatarSourceURLKey)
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

    private func uploadProfileToServer(displayName: String?, signature: String) async {
        guard isSignedIn else { return }
        do {
            let user = try await authRemote.updateProfile(
                displayName: displayName,
                signature: signature
            )
            applyRemoteProfileFields(user)
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func uploadAvatarToServer(_ jpegData: Data) async {
        guard isSignedIn else { return }
        do {
            let objectPath = try await SupabaseStorageClient.shared.uploadJPEG(
                jpegData,
                folder: .images,
                fileName: "avatar_\(UUID().uuidString).jpg"
            )
            let publicURL = SupabaseStorageClient.shared.publicURL(for: objectPath)?.absoluteString
            _ = try await authRemote.updateAvatar(objectPath: objectPath, publicURL: publicURL)
            markAvatarCache(sourceURL: publicURL)
            let fingerprint = "\(jpegData.count)-\(jpegData.prefix(32).map { String(format: "%02x", $0) }.joined())"
            preferences.setString(fingerprint, forKey: "challenge.localAvatarSyncedFingerprint")
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    private func applyRemoteProfileFields(_ user: AuthUserDTO) {
        let remoteSignature = Self.normalizedSignature(user.signature)
        if remoteSignature.isEmpty {
            preferences.setString(nil, forKey: localSignatureKey)
        } else {
            preferences.setString(remoteSignature, forKey: localSignatureKey)
        }
        try? authProfileStore.save(
            AuthUserProfile(
                id: user.id,
                email: user.email,
                displayName: user.displayName,
                signature: remoteSignature.isEmpty ? nil : remoteSignature
            )
        )
        refreshAccount()
    }

    private func clearAvatarOnServer() async {
        guard isSignedIn else { return }
        do {
            _ = try await authRemote.updateAvatar(objectPath: nil, publicURL: nil)
            preferences.setString(nil, forKey: "challenge.localAvatarSyncedFingerprint")
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    /// Pulls nickname / signature from the server when the local profile cache is stale.
    private func refreshRemoteProfileFieldsIfNeeded(force: Bool) async {
        guard isSignedIn else { return }
        let gate = DataFreshnessGate.shared
        guard gate.begin(
            .anglerProfile,
            ttl: DataFreshnessGate.TTL.anglerProfile,
            force: force
        ) else {
            return
        }
        do {
            let user = try await authRemote.me()
            applyRemoteProfileFields(user)
            gate.end(.anglerProfile, success: true)
            await syncAvatar(from: user)
        } catch {
            gate.end(.anglerProfile, success: false)
            AppLogger.error("Profile fields refresh failed: \(error.localizedDescription)")
        }
    }

    /// Pulls the saved cover and avatar URLs into the local cache.
    private func refreshRemoteProfileAssets() async {
        guard isSignedIn else { return }
        do {
            let user = try await authRemote.me()
            applyRemoteProfileFields(user)
            DataFreshnessGate.shared.markSuccess(.anglerProfile)
            await syncAvatar(from: user)
            if let urlString = user.coverPublicURL?.trimmingCharacters(in: .whitespacesAndNewlines),
               !urlString.isEmpty,
               let url = URL(string: urlString) {
                let image = try await KingfisherImageCacheBootstrap.retrieveImage(from: url)
                if let jpeg = ImageCompressor.jpegData(from: image, options: .cover) {
                    try? jpeg.write(to: homeBackgroundFileURL(), options: .atomic)
                    refreshHomeBackground()
                }
            }
        } catch {
            AppLogger.error("Profile refresh failed: \(error.localizedDescription)")
        }
    }

    /// When this device has no local cover cache, pull the account cover from the server.
    private func hydrateCoverFromServerIfNeeded(force: Bool = false) async {
        guard isSignedIn else { return }
        if FileManager.default.fileExists(atPath: homeBackgroundFileURL().path) {
            DataFreshnessGate.shared.markSuccess(.anglerCoverHydrate)
            return
        }
        let gate = DataFreshnessGate.shared
        guard gate.begin(
            .anglerCoverHydrate,
            ttl: DataFreshnessGate.TTL.anglerRemote,
            force: force
        ) else {
            return
        }
        do {
            let user = try await authRemote.me()
            guard
                let urlString = user.coverPublicURL,
                let url = URL(string: urlString)
            else {
                gate.end(.anglerCoverHydrate, success: true)
                return
            }
            // Prefer Kingfisher disk/memory cache keyed by the Supabase public URL.
            let image = try await KingfisherImageCacheBootstrap.retrieveImage(from: url)
            guard let jpeg = ImageCompressor.jpegData(from: image, options: .cover) else {
                gate.end(.anglerCoverHydrate, success: false)
                return
            }
            try? jpeg.write(to: homeBackgroundFileURL(), options: .atomic)
            refreshHomeBackground()
            gate.end(.anglerCoverHydrate, success: true)
        } catch {
            gate.end(.anglerCoverHydrate, success: false)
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
