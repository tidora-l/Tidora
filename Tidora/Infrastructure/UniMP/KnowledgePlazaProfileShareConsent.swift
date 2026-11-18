import Foundation

/// Host-side consent for sharing Tidora profile identity with Knowledge Plaza (UniMP).
enum KnowledgePlazaProfileShareConsent {
    private static let key = "tidora.knowledgePlaza.profileShareAuthorized"

    /// `nil` means the user has not been asked yet.
    static var authorized: Bool? {
        get {
            guard UserDefaults.standard.object(forKey: key) != nil else { return nil }
            return UserDefaults.standard.bool(forKey: key)
        }
        set {
            if let newValue {
                UserDefaults.standard.set(newValue, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
    }

    static var hasDecided: Bool {
        authorized != nil
    }

    static var isAuthorized: Bool {
        authorized == true
    }
}
