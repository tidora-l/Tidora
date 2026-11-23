import Foundation

protocol PreferencesStore: Sendable {
    nonisolated func string(forKey key: String) -> String?
    nonisolated func setString(_ value: String?, forKey key: String)
    nonisolated func bool(forKey key: String) -> Bool
    nonisolated func setBool(_ value: Bool, forKey key: String)
}

final class UserDefaultsPreferencesStore: PreferencesStore, @unchecked Sendable {
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    nonisolated func string(forKey key: String) -> String? {
        defaults.string(forKey: key)
    }

    nonisolated func setString(_ value: String?, forKey key: String) {
        defaults.set(value, forKey: key)
    }

    nonisolated func bool(forKey key: String) -> Bool {
        defaults.bool(forKey: key)
    }

    nonisolated func setBool(_ value: Bool, forKey key: String) {
        defaults.set(value, forKey: key)
    }
}
