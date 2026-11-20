//
//  MQTTPluginService.swift
//  Tidora
//
//  Swift-facing MQTT API aligned with KFMqttModule (connection, chat sync, APNs).
//

import Foundation
import UIKit
import UserNotifications

final class MQTTPluginService {
    static let shared = MQTTPluginService()

    /// Same key as Sheep `kUDRemoteNotificationKey` so WGT APIs stay compatible.
    static let remoteNotificationDefaultsKey = "kUDRemoteAPNsKey"

    private(set) var apnsToken: String?
    private var apnsTokenCallback: (([String: Any]) -> Void)?
    private var apnsNotificationCallback: (([String: Any]) -> Void)?

    private init() {}

    func connect(options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        guard let options = options as? [String: Any], let callback else {
            AppLogger.error("MqttModule connect option is error!", category: .network)
            return
        }
        let manager = MQTTConnectionManager.shared
        manager.callback = { result in
            let payload: Any = result.map { $0 as Any } ?? ""
            callback(["res": payload], true)
        }
        manager.connect(options)
    }

    func disconnect() {
        MQTTConnectionManager.shared.disconnect()
    }

    func checkStatusSync() -> Bool {
        MQTTConnectionManager.shared.status == .connected
    }

    func subscribe(options: [String: Any], callback: WXModuleKeepAliveCallback?) {
        MQTTConnectionManager.shared.subscribe(options) { error in
            callback?(["error": Self.describe(error)], false)
        }
    }

    func unsubscribe(options: [String: Any], callback: WXModuleKeepAliveCallback?) {
        MQTTConnectionManager.shared.unsubscribe(options) { error in
            callback?(["error": Self.describe(error)], false)
        }
    }

    func sendMsg(options: [String: Any], callback: WXModuleKeepAliveCallback?) {
        MQTTConnectionManager.shared.send(options) { error in
            callback?(["error": Self.describe(error)], false)
        }
    }

    private static func describe(_ error: Error?) -> String {
        guard let error else { return "" }
        return (error as NSError).description
    }

    // MARK: - Chat sync (KFMqttModule syncMessage / syncMessageCh / syncClubMember)

    func syncMessage(options: NSDictionary?, variant: MessageSyncStore.Variant, callback: WXModuleKeepAliveCallback?) {
        guard let options = options as? [String: Any] else {
            callback?(["status": 0, "message": ["error param:options"]], false)
            return
        }
        let lastSyncTime = options["last_sync_mtime"].map { "\($0)" } ?? ""
        guard !lastSyncTime.isEmpty else {
            callback?(["status": 0, "message": ["error param:last_sync_mtime"]], false)
            return
        }
        guard let list = options["list"] as? [Any] else {
            callback?(["status": 0, "message": ["error param:list"]], false)
            return
        }
        let tables = options["tbName"] as? [String: Any] ?? [:]
        let coins = options["income_coins_list"] as? [Any]
        MessageSyncStore.shared.syncMessages(
            list.compactMap { $0 as? [String: Any] },
            incomingCoins: coins?.compactMap { $0 as? [String: Any] },
            tables: tables,
            variant: variant
        ) { success, messages in
            callback?([
                "status": success ? 1 : 0,
                "last_sync_mtime": lastSyncTime,
                "message": messages.joined(separator: "|")
            ], false)
        }
    }

    func syncClubMember(options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        guard let options = options as? [String: Any] else {
            callback?(["status": 0, "message": ["error param:options"]], false)
            return
        }
        let clubId = options["club_id"].map { ("\($0)" as NSString).integerValue } ?? 0
        let syncTime = options["sync_time"].map { "\($0)" }
        let syncType = options["sync_type"].map { ("\($0)" as NSString).integerValue } ?? -1
        guard clubId != 0, let syncTime, syncType != -1 else {
            callback?(["status": 0, "message": ["error params"]], false)
            return
        }
        if let clubInfo = options["club_info"] as? [String: Any] {
            MessageSyncStore.shared.syncClubInfo(clubInfo)
        }
        guard let list = options["list"] as? [Any] else {
            callback?(["status": 0, "message": ["error param:list"]], false)
            return
        }
        MessageSyncStore.shared.syncClubMembers(list.compactMap { $0 as? [String: Any] }, clubId: clubId, syncType: syncType) { success, messages in
            if success {
                callback?(["status": 1, "syncTime": syncTime], false)
            } else {
                callback?(["status": 0, "message": messages], false)
            }
        }
    }

    func setAppBadgeNumber(_ options: [String: Any]) {
        let number = options["badge"].map { ("\($0)" as NSString).integerValue } ?? 0
        DispatchQueue.main.async {
            UIApplication.shared.applicationIconBadgeNumber = number
        }
    }

    // MARK: - APNs (logic aligned with Sheep KFMqttModule / KFMqttManager)

    func requestAPNSToken(callback: WXModuleKeepAliveCallback?) {
        if let token = apnsToken, !token.isEmpty {
            callback?(["token": token, "type": "APNS"], false)
            return
        }

        let authorizationOptions: UNAuthorizationOptions = [.badge, .sound, .alert]
        let center = UNUserNotificationCenter.current()
        center.getNotificationSettings { [weak self] settings in
            switch settings.authorizationStatus {
            case .notDetermined:
                center.requestAuthorization(options: authorizationOptions) { granted, _ in
                    guard granted else { return }
                    DispatchQueue.main.async {
                        self?.beginRemoteNotificationRegistration(callback: callback)
                    }
                }
            case .authorized, .provisional, .ephemeral:
                DispatchQueue.main.async {
                    self?.beginRemoteNotificationRegistration(callback: callback)
                }
            case .denied:
                break
            @unknown default:
                break
            }
        }
    }

    func registerRemoteAPNS(callback: WXModuleKeepAliveCallback?) {
        apnsNotificationCallback = { payload in
            callback?(payload, true)
        }
    }

    func getRemoteAPNSInfo(callback: WXModuleKeepAliveCallback?) {
        let stored = UserDefaults.standard.dictionary(forKey: Self.remoteNotificationDefaultsKey)
        if let stored {
            callback?(["apns": stored], false)
        } else {
            callback?([:], false)
        }
    }

    func deleteRemoteAPNSInfo(callback: WXModuleKeepAliveCallback?) {
        UserDefaults.standard.removeObject(forKey: Self.remoteNotificationDefaultsKey)
        let ok = UserDefaults.standard.synchronize()
        callback?(["state": ok], false)
    }

    /// Called from AppDelegate when system delivers a device token.
    func handleDeviceToken(_ deviceToken: Data) {
        let token = Self.hexString(from: deviceToken)
        guard !token.isEmpty else { return }
        apnsToken = token
        let message: [String: Any] = [
            "token": token,
            "type": "APNS"
        ]
        if let apnsTokenCallback {
            apnsTokenCallback(message)
            self.apnsTokenCallback = nil
        }
        AppLogger.info("APNs device token registered length=\(token.count)")
    }

    /// Called when user taps a remote notification.
    func handleRemoteNotificationTap(title: String, body: String, subtitle: String, userInfo: [AnyHashable: Any]) {
        let payload: [String: Any] = [
            "title": title,
            "body": body,
            "subTitle": subtitle,
            "userInfo": userInfo
        ]
        UserDefaults.standard.set(payload, forKey: Self.remoteNotificationDefaultsKey)
        UserDefaults.standard.synchronize()
        apnsNotificationCallback?(payload)
    }

    private func beginRemoteNotificationRegistration(callback: WXModuleKeepAliveCallback?) {
        apnsTokenCallback = { result in
            callback?(result, false)
        }
        UIApplication.shared.registerForRemoteNotifications()
    }

    private static func hexString(from deviceToken: Data) -> String {
        deviceToken.map { String(format: "%02x", $0) }.joined()
    }
}
