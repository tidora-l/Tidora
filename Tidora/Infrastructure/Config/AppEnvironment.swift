import Foundation

nonisolated enum AppEnvironment {
    nonisolated static var apiBaseURL: URL {
        guard
            let rawValue = Bundle.main.object(forInfoDictionaryKey: "APIBaseURL") as? String,
            let url = URL(string: rawValue),
            !rawValue.isEmpty
        else {
            fatalError("APIBaseURL is missing or invalid in Info.plist")
        }
        return url
    }

    nonisolated static var termsOfServiceURL: URL {
        url(forInfoKey: "TermsOfServiceURL")
    }

    nonisolated static var privacyPolicyURL: URL {
        url(forInfoKey: "PrivacyPolicyURL")
    }

    nonisolated static var supportURL: URL {
        url(forInfoKey: "SupportURL")
    }

    nonisolated private static func url(forInfoKey key: String) -> URL {
        guard
            let rawValue = Bundle.main.object(forInfoDictionaryKey: key) as? String,
            let url = URL(string: rawValue),
            !rawValue.isEmpty
        else {
            fatalError("\(key) is missing or invalid in Info.plist")
        }
        return url
    }
}
