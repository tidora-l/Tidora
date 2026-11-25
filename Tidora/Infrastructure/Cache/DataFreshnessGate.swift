import Foundation

/// Shared stale-while-revalidate gate for native app modules.
/// Tab switches call `onAppear` often; this keeps cache-first UX and only
/// re-fetches when TTL expired, data is empty, or the caller forces refresh.
@MainActor
final class DataFreshnessGate {
    static let shared = DataFreshnessGate()

    enum Key: String {
        case challengesList
        case spotsTrips
        case insightsTrips
        case stories
        case anglerBlockedUsers
        case anglerCoverHydrate
        case anglerProfile
        case workbenchWeather
        case workbenchCatalog
    }

    enum TTL {
        /// Remote challenge lists (create / join / poll).
        static let challengesList: TimeInterval = 60
        /// Local trip indexes used by Spots / Insights.
        static let localTrips: TimeInterval = 20
        static let stories: TimeInterval = 30
        /// Remote angler extras (blocks, cover hydrate).
        static let anglerRemote: TimeInterval = 300
        /// Nickname / signature from /api/auth/me.
        static let anglerProfile: TimeInterval = 60
        /// Homepage weather board.
        static let workbenchWeather: TimeInterval = 600
        static let workbenchCatalog: TimeInterval = 120
        /// Cloud trips / spots / lures / stories bundle. Revalidated in the background
        /// on launch, foreground, and tab entry once older than this.
        static let cloudBundle: TimeInterval = 90
        /// Wait before auto-retrying a failed cloud sync (pull-to-refresh ignores this).
        static let cloudBundleFailureBackoff: TimeInterval = 30
    }

    private var lastSuccessAt: [String: Date] = [:]
    private var inFlight: Set<String> = []

    private init() {}

    func isFresh(_ key: Key, ttl: TimeInterval) -> Bool {
        guard let last = lastSuccessAt[key.rawValue] else { return false }
        return Date().timeIntervalSince(last) < ttl
    }

    func markSuccess(_ key: Key) {
        lastSuccessAt[key.rawValue] = Date()
    }

    func invalidate(_ key: Key) {
        lastSuccessAt[key.rawValue] = nil
    }

    func invalidate(_ keys: Key...) {
        keys.forEach(invalidate)
    }

    func invalidateAll() {
        lastSuccessAt.removeAll()
        inFlight.removeAll()
    }

    /// Returns `true` when the caller should start a refresh.
    /// Deduplicates concurrent refreshes for the same key.
    @discardableResult
    func begin(_ key: Key, ttl: TimeInterval, force: Bool = false) -> Bool {
        if inFlight.contains(key.rawValue) { return false }
        if !force, isFresh(key, ttl: ttl) { return false }
        inFlight.insert(key.rawValue)
        return true
    }

    func end(_ key: Key, success: Bool) {
        inFlight.remove(key.rawValue)
        if success {
            markSuccess(key)
        }
    }
}
