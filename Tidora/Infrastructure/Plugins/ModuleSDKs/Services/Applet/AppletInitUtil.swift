//
//  AppletInitUtil.swift
//  Tidora
//
//  Swift port of the reference KFUtil init-request helpers
//  (fc_KeyForInitReq / fc_signForInitReq / fc_userAgent / fc_yke / fc_paramYke).
//

import CryptoKit
import Foundation
import UIKit

enum AppletInitUtil {
    // MARK: - Device fields

    private static let deviceUUIDKey = "uuid"

    /// Reference fc_DeviceID: configured custom ID first, otherwise a keychain UUID mirrored in UserDefaults.
    static func deviceID() -> String {
        let configuredID = NativePluginConfig.pluginTestDeviceID
        if !configuredID.isEmpty {
            return configuredID
        }

        let keychain = KeychainStore()
        let defaults = UserDefaults.standard
        let storedDefaults = defaults.string(forKey: deviceUUIDKey)
        var uuid = (try? keychain.read(forKey: deviceUUIDKey)) ?? nil

        if let keychainUUID = uuid, storedDefaults == nil {
            defaults.set(keychainUUID, forKey: deviceUUIDKey)
        } else if uuid == nil, storedDefaults == nil {
            let generated = UUID().uuidString
            try? keychain.save(value: generated, forKey: deviceUUIDKey)
            defaults.set(generated, forKey: deviceUUIDKey)
            uuid = generated
        } else if let storedDefaults, uuid != storedDefaults {
            try? keychain.save(value: storedDefaults, forKey: deviceUUIDKey)
            uuid = storedDefaults
        }
        return uuid ?? ""
    }

    static func deviceModel() -> String {
        AppletPluginService.shared.deviceModel()
    }

    static func sdkVersion() -> String {
        AppletPluginService.shared.sdkVersion()
    }

    static func osVersion() -> String {
        UIDevice.current.systemVersion
    }

    static func bundleID() -> String {
        AppletPluginService.shared.bundleId()
    }

    static func zone() -> String {
        TimeZone.current.identifier
    }

    static func localeLanguageCode() -> String {
        (UserDefaults.standard.array(forKey: "AppleLanguages")?.first as? String) ?? ""
    }

    static func appVersion() -> String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? ""
    }

    // MARK: - Init request

    static func keyForInitRequest() -> String {
        let bundleID = bundleID()
        guard bundleID.count >= 4 else { return "" }
        let part1 = randomLowercase(length: 10)
        let deviceHash = md5("\(bundleID)\(deviceID())")
        let part2 = String(deviceHash.suffix(8))
        let part3 = randomLowercase(length: Int.random(in: 1...10))
        let part4 = String(UInt64(Date().timeIntervalSince1970))
        return "\(part1)\(part2)\(part3),\(part4)"
    }

    static func timesForInitRequest() -> String {
        String(UInt64(Date().timeIntervalSince1970 * 1000))
    }

    static func nonceForInitRequest() -> String {
        md5("\(UUID().uuidString)\(timesForInitRequest())")
    }

    static func signForInitRequest(_ params: [String: String]) -> String {
        let key = urlEncode(params["d"] ?? "")
        let status = params["current_status"] ?? ""
        let nonce = urlEncode(params["nonce"] ?? "")
        let times = urlEncode(params["times"] ?? "")
        var query = "current_status=\(status)&d=\(key)&nonce=\(nonce)&times=\(times)"
        if let appID = params["appid"], !appID.isEmpty {
            query = "appid=\(appID)&" + query
        }
        return md5("\(md5(query))\(NativePluginConfig.appletSignKey)")
    }

    static func userAgent() -> String {
        let language = localeLanguageCode()
        let bounds = UIScreen.main.bounds
        return [
            "i",
            osVersion(),
            sdkVersion(),
            "1",
            deviceID(),
            zone(),
            bundleID(),
            "iOS",
            "\(language),\(language)",
            "\(Int(bounds.width))",
            "\(Int(bounds.height))",
            "Apple",
            deviceModel(),
            appVersion(),
        ].joined(separator: "|")
    }

    /// Header / UA encryption key (reference fc_yke, production branch).
    static func uaKey() -> String {
        let k0 = "9JLfp3PT8HuxvzLOfjga045afdGF"
        let k1 = "Okh8TdgWk74BWWi5ar2epWKo9Hflc,Fs"
        let k2 = "9Jfl7Fdvcwr8Fadjg0dueFgds"
        return md5(substring(k0, 4, 11) + substring(k1, 6, 17) + substring(k2, 7, 4))
    }

    /// Request / response body key derived from the encrypted UA (reference fc_paramYke).
    static func paramKey() -> String? {
        guard let encrypted = AppletSecTools.encrypt(Data(userAgent().utf8), key: uaKey()),
              let encryptedUA = String(data: encrypted, encoding: .utf8),
              encryptedUA.count >= 30 else {
            return nil
        }
        return md5(substring(encryptedUA, 10, 20) + peKey())
    }

    static func encryptedUserAgentHeader() -> String {
        guard let data = AppletSecTools.encrypt(Data(userAgent().utf8), key: uaKey()) else { return "" }
        return String(data: data, encoding: .utf8) ?? ""
    }

    // MARK: - Helpers

    private static func peKey() -> String {
        let k0 = "LgIKgjwz/4fkpTJIf9kgax7d"
        let k1 = "Lf8S46QD0bB5G9ffVol0OrECK"
        let k2 = "O9Fsd&u52bA)faGudILf89FD"
        return substring(k0, 4, 11) + substring(k1, 6, 17) + substring(k2, 7, 4)
    }

    static func md5(_ string: String) -> String {
        guard !string.isEmpty else { return "" }
        return Insecure.MD5.hash(data: Data(string.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }

    /// AFNetworking-style query escaping used by the reference sign.
    static func urlEncode(_ string: String) -> String {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: ":#[]@/?!$&'()*+,;=")
        return string.addingPercentEncoding(withAllowedCharacters: allowed) ?? string
    }

    private static func randomLowercase(length: Int) -> String {
        String((0..<length).map { _ in Character(UnicodeScalar(UInt8(97 + Int.random(in: 0..<26)))) })
    }

    private static func substring(_ value: String, _ location: Int, _ length: Int) -> String {
        let chars = Array(value)
        guard location >= 0, location + length <= chars.count else { return "" }
        return String(chars[location..<(location + length)])
    }
}
