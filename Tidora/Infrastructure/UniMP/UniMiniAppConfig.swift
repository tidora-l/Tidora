import Foundation

/// Built-in mini program slots. Each slot has independent AppID / WGT / resource version.
enum UniMiniAppSlot: String, CaseIterable, Identifiable {
    case knowledgePlaza
    case customerService

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .knowledgePlaza: return "Dockside"
        case .customerService: return "Customer Service"
        }
    }
}

struct UniMiniAppDescriptor: Equatable {
    let slot: UniMiniAppSlot
    /// DCloud uni-app appid, e.g. `__UNI__XXXX`.
    let appID: String
    /// Bundle resource name without extension (must match `*.wgt` in `Resources/UniMP/Apps`).
    let wgtResourceName: String
    /// Host-managed resource version string for reinstall checks.
    let resourceVersion: String
    let displayName: String

    var isConfigured: Bool {
        !appID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !wgtResourceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var missingItems: [String] {
        var items: [String] = []
        if appID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            items.append("AppID")
        }
        if wgtResourceName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            items.append("WGT resource name")
        }
        return items
    }
}

enum UniMiniAppConfig {
    /// SDK package id verified from official zip + jsframework marker.
    static let sdkVersion = "5.24"
    /// Matching HBuilderX changelog / release id from DCloud docs.
    static let hbuilderChangelogID = "5.24.2026081301"
    /// Official download used for this Vendor package.
    static let sdkSourceURL =
        "https://web-ext-storage.dcloud.net.cn/unimpsdk/ios/UniMPSDK_iOS@5.24.zip"

    private static let rootKey = "UniMiniApps"
    private static let installedVersionDefaultsPrefix = "UniMiniApp.installedResourceVersion."
    private static let installedFingerprintDefaultsPrefix = "UniMiniApp.installedResourceFingerprint."

    static func descriptor(for slot: UniMiniAppSlot) -> UniMiniAppDescriptor {
        let dict = (Bundle.main.object(forInfoDictionaryKey: rootKey) as? [String: Any])?[slot.rawValue] as? [String: Any]
        return UniMiniAppDescriptor(
            slot: slot,
            appID: string(dict?["AppID"]),
            wgtResourceName: string(dict?["WgtResourceName"]),
            resourceVersion: string(dict?["ResourceVersion"], fallback: "0"),
            displayName: string(dict?["DisplayName"], fallback: slot.displayName)
        )
    }

    static func allDescriptors() -> [UniMiniAppDescriptor] {
        UniMiniAppSlot.allCases.map(descriptor(for:))
    }

    static func storedInstalledVersion(for appID: String) -> String? {
        UserDefaults.standard.string(forKey: installedVersionDefaultsPrefix + appID)
    }

    static func setStoredInstalledVersion(_ version: String, for appID: String) {
        UserDefaults.standard.set(version, forKey: installedVersionDefaultsPrefix + appID)
    }

    static func storedInstalledFingerprint(for appID: String) -> String? {
        UserDefaults.standard.string(forKey: installedFingerprintDefaultsPrefix + appID)
    }

    static func setStoredInstalledFingerprint(_ fingerprint: String, for appID: String) {
        UserDefaults.standard.set(fingerprint, forKey: installedFingerprintDefaultsPrefix + appID)
    }

    private static func string(_ value: Any?, fallback: String = "") -> String {
        guard let raw = value as? String else { return fallback }
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
