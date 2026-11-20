//
//  BuglyPluginService.swift
//  Tidora
//
//  Swift facade for Bugly. Binary SDK is optional until `pod 'Bugly'` is installed.
//

import Foundation

#if canImport(Bugly)
import Bugly
#endif

final class BuglyPluginService {
    static let shared = BuglyPluginService()

    private(set) var isStarted = false

    private init() {}

    func start(options: [String: Any], completion: @escaping (Any?) -> Void) {
        let appId = (options["app_id"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            ?? NativePluginConfig.buglyAppId
        guard !appId.isEmpty else {
            completion("empty app_id")
            return
        }
#if canImport(Bugly)
        let config = BuglyConfig()
        if let channel = options["channel"] as? String {
            config.channel = channel
        }
        if let deviceIdentifier = options["device_id"] as? String {
            config.deviceIdentifier = deviceIdentifier
        }
        if let version = options["version"] as? String {
            config.version = version
        }
        if let crashServerUrl = options["crashServerUrl"] as? String {
            config.crashServerUrl = crashServerUrl
        }
        Bugly.start(withAppId: appId, config: config)
        if let uid = options["uid"] as? String, !uid.isEmpty {
            Bugly.setUserIdentifier(uid)
        }
#else
        completion("Bugly SDK unavailable")
        return
#endif
        isStarted = true
        AppLogger.info("BuglyPluginService started")
        completion("success")
    }

    func setUid(_ options: [String: Any], completion: @escaping (Any?) -> Void) {
        let uid = (options["uid"] as? String) ?? ""
#if canImport(Bugly)
        Bugly.setUserIdentifier(uid)
#endif
        AppLogger.info("BuglyPluginService user updated")
        completion("success")
    }

    func setTag(_ options: [String: Any], completion: @escaping (Any?) -> Void) {
#if canImport(Bugly)
        if let tag = options["tag_id"] as? NSNumber {
            Bugly.setTag(tag.uintValue)
        }
#endif
        AppLogger.info("BuglyPluginService tag updated")
        completion("success")
    }

    func setUserData(_ options: [String: Any], completion: @escaping (Any?) -> Void) {
#if canImport(Bugly)
        for (key, rawValue) in options {
            let value: String
            if let string = rawValue as? String {
                value = string
            } else if let number = rawValue as? NSNumber {
                value = number.stringValue
            } else {
                value = String(describing: rawValue)
            }
            Bugly.setUserValue(value, forKey: key)
        }
#endif
        AppLogger.info("BuglyPluginService user data updated")
        completion("success")
    }
}
