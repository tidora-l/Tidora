import Foundation

enum AppEnvironment {
    static var apiBaseURL: URL {
        guard
            let rawValue = Bundle.main.object(forInfoDictionaryKey: "APIBaseURL") as? String,
            let url = URL(string: rawValue),
            !rawValue.isEmpty
        else {
            fatalError("APIBaseURL is missing or invalid in Info.plist")
        }
        return url
    }

    static var termsOfServiceURL: URL {
        url(forInfoKey: "TermsOfServiceURL")
    }

    static var privacyPolicyURL: URL {
        url(forInfoKey: "PrivacyPolicyURL")
    }

    static var supportURL: URL {
        url(forInfoKey: "SupportURL")
    }

    private static func url(forInfoKey key: String) -> URL {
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
