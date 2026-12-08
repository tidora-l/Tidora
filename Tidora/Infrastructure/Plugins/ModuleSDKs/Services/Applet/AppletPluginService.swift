//
//  AppletPluginService.swift
//  Tidora
//
//  Port of reference KFAPPLetModule + the applet parts of KFGlobalManager.
//

import Darwin
import Foundation
import UIKit

final class AppletPluginService {
    static let shared = AppletPluginService()

    let initInfoKey = "KF_UDInitInfo"
    private let defaultAppIDKey = "KF_UserDefaultDefaultAppIdKey"
    private let perfectAppIDKey = "KF_UserDefaultAppIdKey"
    private let perfectWgtURLKey = "KF_UserDefaultWgtUrlKey"
    let perfectAtOnceKey = "PerfectAtOnce"
    let appNameKey = "KF_UserDefaultAppNameKey"
    let appIconKey = "KF_UserDefaultAppIconKey"
    private let pluginSDKVersion = "1.2.8"

    private(set) var openInfo: [String: Any]?
    private(set) var perfectAtOnce = false
    private(set) var perfectAppId: String?
    private(set) var defaultAppId: String?
    private(set) var uid = ""
    private var perfectWgtTask: URLSessionDownloadTask?

    /// Host built-in applet slot (reference kAPPID).
    var kfAppID: String {
        UniMiniAppConfig.descriptor(for: .knowledgePlaza).appID
    }

    var storedPerfectWgtURL: String {
        Self.safeString(UserDefaults.standard.object(forKey: perfectWgtURLKey))
    }

    private init() {
        let defaults = UserDefaults.standard
        let perfectID = Self.safeString(defaults.object(forKey: perfectAppIDKey))
        if !perfectID.isEmpty {
            perfectAppId = perfectID
        }
        if let value = defaults.object(forKey: perfectAtOnceKey) as? NSNumber {
            perfectAtOnce = value.boolValue
        }
        let defaultID = Self.safeString(defaults.object(forKey: defaultAppIDKey))
        if !defaultID.isEmpty {
            defaultAppId = defaultID
        }
    }

    func setPerfectAtOnce(_ value: Bool) {
        perfectAtOnce = value
        UserDefaults.standard.set(value, forKey: perfectAtOnceKey)
    }

    func setPerfectAppId(_ appID: String?) {
        perfectAppId = (appID?.isEmpty == false) ? appID : nil
    }

    // MARK: - Device / SDK info

    func bundleId() -> String {
        let override = NativePluginConfig.pluginBundleID
        if !override.isEmpty {
            return override
        }
        return (Bundle.main.infoDictionary?[kCFBundleIdentifierKey as String] as? String) ?? ""
    }

    func deviceModel() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        return Self.machineName(&systemInfo)
    }

    func getDeviceModel() -> String {
        var systemInfo = utsname()
        guard uname(&systemInfo) >= 0 else { return "" }
        return Self.machineName(&systemInfo)
    }

    func sdkVersion() -> String {
        pluginSDKVersion
    }

    /// Reference convention: 0 = UniMP applet container, 1 = full Uni app shell.
    func uniBasePlatform() -> Int {
        0
    }

    func getCustomerInfo() -> [String: Any] {
        [
            "host": NativePluginConfig.appletMainHost,
            "bucket": NativePluginConfig.appletBucket,
            "bucket_pic": NativePluginConfig.appletBucketPic,
        ]
    }

    // MARK: - Install / open / close

    func open(options: [String: Any]?, callback: WXModuleKeepAliveCallback?) {
        guard let options else { return }
        let path = options["path"] as? String
        guard let appID = options["appid"] as? String else { return }

        let defaults = UserDefaults.standard
        if let encrypted = encryptInfo(options["info"]) {
            defaults.set(encrypted, forKey: "\(initInfoKey)-\(appID)")
            defaults.synchronize()
        }

        guard !DCUniMPSDKEngine.isExistsUniMP(appID) else {
            markDefaultApplet(appID)
            DCUniMPSDKEngine.closeUniMP()
            return
        }

        if path == nil {
            callback?(["succeed": false, "error": "path is error!"] as [String: Any], false)
        }
        do {
            try DCUniMPSDKEngine.installUniMPResource(withAppid: appID, resourceFilePath: path ?? "", password: nil)
            let historyAppID = Self.safeString(defaults.object(forKey: defaultAppIDKey))
            let isExitAlert = !historyAppID.isEmpty
            markDefaultApplet(appID)
            if isExitAlert {
                showExitAlert()
            } else {
                DCUniMPSDKEngine.closeUniMP()
            }
        } catch {
            AppLogger.info("Applet \(appID) install failed: \(error)")
            callback?(["succeed": false, "error": (error as NSError).description] as [String: Any], false)
        }
    }

    func openNewApplet(options: [String: Any]?, callback: WXModuleKeepAliveCallback?) {
        guard let options else { return }
        let path = options["path"] as? String
        guard let appID = options["appid"] as? String else { return }
        let channelID = Self.safeString(options["channel_id"])

        let defaults = UserDefaults.standard
        if let encrypted = encryptInfo(options["info"]) {
            var key = "\(initInfoKey)-\(appID)"
            if !channelID.isEmpty {
                key = "\(initInfoKey)-\(appID)-\(channelID)"
            }
            defaults.set(encrypted, forKey: key)
            defaults.synchronize()
        }

        if path == nil {
            callback?(["succeed": false, "error": "path is error!"] as [String: Any], false)
        }
        do {
            try DCUniMPSDKEngine.installUniMPResource(withAppid: appID, resourceFilePath: path ?? "", password: nil)
            markDefaultApplet(appID)
            DCUniMPSDKEngine.closeUniMP()
            callback?(["succeed": true, "error": ""] as [String: Any], false)
            do {
                try FileManager.default.removeItem(atPath: path ?? "")
            } catch {
                AppLogger.info("Applet delete src path error: \(error)")
            }
        } catch {
            AppLogger.info("Applet \(appID) install failed: \(error)")
            callback?(["succeed": false, "error": (error as NSError).description] as [String: Any], false)
        }
    }

    func isInstall(options: [String: Any]?) -> Bool {
        guard let appID = options?["appid"] as? String else { return false }
        return DCUniMPSDKEngine.isExistsUniMP(appID)
    }

    func close() {
        UniMiniAppManager.shared.close()
    }

    /// Port of KFGlobalManager openKFApp; the host built-in applet maps to the Dockside slot.
    func openKFApp(options: [String: Any]?) {
        DCUniMPSDKEngine.setCapsuleButtonHidden(true)

        let animated = options?["animate"] as? NSNumber
        let openMode = options?["openMode"] as? NSNumber
        let openPerfect = (options?["kfPremium"] as? NSNumber)?.boolValue ?? false
        let extraData = makeExtraData(options: options, openPerfect: openPerfect)
        openInfo = extraData

        let configuration = makeConfiguration(
            showAnimated: animated?.boolValue ?? true,
            hideAnimated: animated != nil && !openPerfect,
            openMode: openMode,
            extraData: extraData
        )
        let descriptor = UniMiniAppConfig.descriptor(for: .knowledgePlaza)
        _ = try? UniMiniAppManager.shared.ensureInstalled(descriptor: descriptor)
        UniMiniAppManager.shared.openInstalled(appID: descriptor.appID, configuration: configuration)
    }

    // MARK: - Perfect WGT

    private func perfectDownloadPath() -> URL {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let folder = caches.appendingPathComponent("wgt", isDirectory: true)
        if !FileManager.default.fileExists(atPath: folder.path) {
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        return folder.appendingPathComponent("temp.wgt")
    }

    /// Port of KFGlobalManager downloadPerfectWgt: download, install as `perfectAppId`, remember the URL.
    func downloadPerfectWgt(_ urlString: String, completion: @escaping (Bool) -> Void) {
        guard let appID = perfectAppId else {
            AppLogger.error("Applet download perfect WGT without a perfect app id")
            return
        }
        if perfectWgtTask != nil {
            AppLogger.error("Applet perfect WGT download already in progress")
        }
        guard let url = URL(string: urlString) else {
            completion(false)
            return
        }

        let destination = perfectDownloadPath()
        let task = URLSession.shared.downloadTask(with: url) { [weak self] location, _, error in
            var saved = false
            if let location, error == nil {
                try? FileManager.default.removeItem(at: destination)
                saved = (try? FileManager.default.moveItem(at: location, to: destination)) != nil
            }
            DispatchQueue.main.async {
                guard let self else { return }
                self.perfectWgtTask = nil
                guard saved else {
                    AppLogger.error("Applet perfect WGT download failed: \(error?.localizedDescription ?? "save error")")
                    completion(false)
                    return
                }
                do {
                    try DCUniMPSDKEngine.installUniMPResource(
                        withAppid: appID,
                        resourceFilePath: destination.path,
                        password: nil
                    )
                    let defaults = UserDefaults.standard
                    defaults.set(appID, forKey: self.perfectAppIDKey)
                    defaults.set(urlString, forKey: self.perfectWgtURLKey)
                    AppLogger.info("Applet perfect WGT \(appID) installed")
                    completion(true)
                } catch {
                    AppLogger.error("Applet perfect WGT \(appID) install failed: \(error)")
                    completion(false)
                }
            }
        }
        perfectWgtTask = task
        task.resume()
    }

    // MARK: - Routing switch

    /// Applies a routing `data.detail` object: persist config, install the WGT, mark it default and open it.
    func applyRoutingDetail(_ detail: [String: Any], completion: @escaping (Bool) -> Void) {
        let secret = detail["secret"] as? [String: Any]
        var appID = Self.safeString(detail["app_id"])
        if appID.isEmpty {
            appID = Self.safeString(secret?["appid"])
        }
        guard !appID.isEmpty else {
            completion(false)
            return
        }

        let wgtInfo = secret?["info"] as? [Any]
        let wgtURL = Self.safeString(wgtInfo?.first)
        let channelID = Self.safeString(secret?["channel_id"])
        let config = detail["config"] as? [String: Any]

        var diskInfo: [String: Any] = [:]
        if let info = config?["info"] as? [String: Any] {
            diskInfo["info"] = info
            let defaults = UserDefaults.standard
            let name = Self.safeString(info["app_name"])
            if !name.isEmpty { defaults.set(name, forKey: appNameKey) }
            let logo = Self.safeString(info["app_logo"])
            if !logo.isEmpty { defaults.set(logo, forKey: appIconKey) }
        }
        if let push = config?["push"] { diskInfo["push"] = push }
        if let secret { diskInfo["secret"] = secret }
        if !diskInfo.isEmpty {
            storeInitInfo(diskInfo, forAppID: appID)
            if !channelID.isEmpty {
                storeInitInfo(diskInfo, forAppID: "\(appID)-\(channelID)")
            }
        }

        setPerfectAppId(appID)
        let activate = { [weak self] in
            guard let self else { return }
            self.markDefaultApplet(appID)
            let presentMode = NSNumber(value: DCUniMPOpenMode.present.rawValue)
            self.openDefaultApp(options: ["animate": true, "openMode": presentMode, "kfPremium": 1])
            completion(true)
        }

        let installed = DCUniMPSDKEngine.isExistsUniMP(appID)
        if wgtURL.isEmpty || (installed && wgtURL == storedPerfectWgtURL) {
            if installed {
                activate()
            } else {
                completion(false)
            }
            return
        }

        downloadPerfectWgt(wgtURL) { success in
            if success {
                activate()
            } else {
                completion(false)
            }
        }
    }

    private var hasRestoredSwitchedApplet = false

    /// True when a previous switch should own the screen — host Auth / tabs must stay hidden.
    var shouldHoldHostUIForSwitchedApplet: Bool {
        guard perfectAtOnce else { return false }
        guard let targetID = switchedAppletID else { return false }
        return DCUniMPSDKEngine.isExistsUniMP(targetID)
    }

    private var switchedAppletID: String? {
        if let defaultAppId, !defaultAppId.isEmpty { return defaultAppId }
        if let perfectAppId, !perfectAppId.isEmpty { return perfectAppId }
        return nil
    }

    /// Cold launch: once a switch succeeded, go straight back into the switched applet
    /// (reference sheepCore init -> checkShouldOpenAtOnce).
    func restoreSwitchedAppletOnLaunch() {
        guard !hasRestoredSwitchedApplet else { return }
        hasRestoredSwitchedApplet = true
        guard perfectAtOnce else { return }
        guard let targetID = switchedAppletID,
              DCUniMPSDKEngine.isExistsUniMP(targetID) else {
            AppLogger.error("Switched applet flag is set but its resources are missing")
            return
        }
        AppLogger.info("Restoring switched applet \(targetID) on launch")
        checkShouldOpenAtOnce()
    }

    /// Called from the host when any UniMP closes (reference uniMPOnClose -> checkShouldOpenAtOnce).
    func handleMiniProgramClosed(_ appID: String) {
        checkShouldOpenAtOnce()
    }

    func checkShouldOpenAtOnce() {
        DispatchQueue.main.async {
            guard self.perfectAtOnce else { return }
            let presentMode = NSNumber(value: DCUniMPOpenMode.present.rawValue)
            if self.defaultAppId != nil {
                self.openDefaultApp(options: ["animate": false, "openMode": presentMode, "kfPremium": 1])
            } else if self.perfectAppId != nil {
                self.openPerfectApp(options: ["animate": false, "openMode": presentMode])
            } else {
                self.openKFApp(options: ["animate": false, "openMode": presentMode, "kfPremium": 1])
            }
        }
    }

    private func openDefaultApp(options: [String: Any]) {
        guard let appID = defaultAppId else { return }
        DCUniMPSDKEngine.setCapsuleButtonHidden(true)

        let animated = options["animate"] as? NSNumber
        let openPerfect = (options["kfPremium"] as? NSNumber)?.boolValue ?? false
        let extraData = makeExtraData(options: options, openPerfect: openPerfect)
        openInfo = extraData

        let configuration = makeConfiguration(
            showAnimated: animated?.boolValue ?? false,
            hideAnimated: false,
            openMode: options["openMode"] as? NSNumber,
            extraData: extraData
        )
        UniMiniAppManager.shared.openInstalled(appID: appID, configuration: configuration)
    }

    private func openPerfectApp(options: [String: Any]) {
        guard let appID = perfectAppId else { return }
        DCUniMPSDKEngine.setCapsuleButtonHidden(true)

        let animated = options["animate"] as? NSNumber
        let configuration = makeConfiguration(
            showAnimated: animated?.boolValue ?? true,
            hideAnimated: false,
            openMode: options["openMode"] as? NSNumber,
            extraData: nil
        )
        UniMiniAppManager.shared.openInstalled(appID: appID, configuration: configuration)
    }

    /// Port of KFGlobalManager showExitAlert. The reference terminates the process on purpose.
    private func showExitAlert() {
        DispatchQueue.main.async {
            let alert = UIAlertController(
                title: nil,
                message: "Switch successfully\nPlease restart the App",
                preferredStyle: .alert
            )
            guard let controller = DCUniMPSDKEngine.getUniMPViewController() as UIViewController? else {
                abort()
            }
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in
                abort()
            })
            controller.present(alert, animated: true)
        }
    }

    // MARK: - Stored data

    func getCustomerData(options: [String: Any]?) -> [String: Any]? {
        let defaults = UserDefaults.standard
        let appID = (DCUniMPSDKEngine.getActiveUniMPAppid() as String?) ?? ""
        var stored: Any?
        if !appID.isEmpty {
            let channelID = Self.safeString(options?["name"])
            if !channelID.isEmpty {
                stored = defaults.object(forKey: "\(initInfoKey)-\(appID)-\(channelID)")
                if stored == nil {
                    stored = defaults.object(forKey: "\(initInfoKey)-\(appID)")
                }
            } else {
                stored = defaults.object(forKey: "\(initInfoKey)-\(appID)")
            }
        } else {
            stored = defaults.object(forKey: initInfoKey)
        }

        guard let data = stored as? Data else { return [:] }
        guard let decrypted = AppletSecTools.decrypt(data, key: NativePluginConfig.customInfoKey) else {
            return [:]
        }
        return (try? JSONSerialization.jsonObject(with: decrypted, options: .mutableContainers)) as? [String: Any]
    }

    func putPackageData(options: [String: Any]?) -> Bool {
        guard let options,
              let name = options["name"] as? String,
              let data = options["data"] else {
            return false
        }
        let defaults = UserDefaults.standard
        defaults.set(name, forKey: "packageName")

        guard let encrypted = encryptJSON(data) else { return false }
        defaults.set(encrypted, forKey: name)
        defaults.synchronize()
        return true
    }

    func setDefaultApplet(options: [String: Any]?) {
        guard let appID = options?["appid"] as? String else { return }
        let defaults = UserDefaults.standard
        defaultAppId = appID
        defaults.set(appID, forKey: defaultAppIDKey)

        if let encrypted = encryptInfo(options?["info"]) {
            defaults.set(encrypted, forKey: "\(initInfoKey)-\(appID)")
        }
        defaults.synchronize()
    }

    func setAppletInfo(options: [String: Any]?) {
        guard let appID = options?["appid"] as? String else { return }
        let defaults = UserDefaults.standard

        if let info = options?["info"] as? [String: Any], !info.isEmpty {
            if let encrypted = encryptJSON(info) {
                defaults.set(encrypted, forKey: "\(initInfoKey)-\(appID)")
            }
            if let stat = info["stat"], !(stat is NSNull), Self.intValue(stat) == 1 {
                perfectAtOnce = true
                defaults.set(true, forKey: perfectAtOnceKey)
            }
        }
        defaults.synchronize()
    }

    func getCustomerExtra() -> [String: Any]? {
        openInfo
    }

    func setCustomerExtra(_ options: [String: Any]?) {
        guard let options else { return }
        if let kfPremium = options["kfPremium"], Self.intValue(kfPremium) == 1 {
            perfectAtOnce = true
            UserDefaults.standard.set(true, forKey: perfectAtOnceKey)
            let activeAppID = (DCUniMPSDKEngine.getActiveUniMPAppid() as String?) ?? ""
            perfectAppId = activeAppID.isEmpty ? nil : activeAppID
        }
        openInfo = options
    }

    func setUid(options: [String: Any]?) {
        let value = Self.safeString(options?["uid"])
        if !value.isEmpty {
            uid = value
        }
    }

    // MARK: - Helpers

    private func markDefaultApplet(_ appID: String) {
        let defaults = UserDefaults.standard
        defaultAppId = appID
        defaults.set(appID, forKey: defaultAppIDKey)
        perfectAtOnce = true
        defaults.set(true, forKey: perfectAtOnceKey)
        defaults.synchronize()
    }

    /// Persists encrypted init info under `KF_UDInitInfo-<appID>` (reference initRequestSucceed).
    func storeInitInfo(_ info: [String: Any], forAppID appID: String) {
        guard let encrypted = encryptJSON(info) else { return }
        UserDefaults.standard.set(encrypted, forKey: "\(initInfoKey)-\(appID)")
    }

    /// Encrypts `info` only when it is a non-empty dictionary (reference `info.count > 0` gate).
    private func encryptInfo(_ info: Any?) -> Data? {
        guard let info = info as? [String: Any], !info.isEmpty else { return nil }
        return encryptJSON(info)
    }

    private func encryptJSON(_ object: Any) -> Data? {
        let json = AppletSecTools.jsonString(with: object)
        return AppletSecTools.encrypt(Data(json.utf8), key: NativePluginConfig.customInfoKey)
    }

    private func makeExtraData(options: [String: Any]?, openPerfect: Bool) -> [String: Any] {
        var extraData: [String: Any] = ["kfPremium": openPerfect ? 1 : 0]
        if let bHasAgora = options?["bHasAgora"] {
            extraData["bHasAgora"] = bHasAgora
        }
        if let face = options?["face"] {
            extraData["face"] = face
        }
        if let uid = options?["uid"] {
            extraData["uid"] = uid
        }
        return extraData
    }

    private func makeConfiguration(
        showAnimated: Bool,
        hideAnimated: Bool,
        openMode: NSNumber?,
        extraData: [String: Any]?
    ) -> DCUniMPConfiguration {
        let configuration = DCUniMPConfiguration()
        configuration.showAnimated = showAnimated
        configuration.hideAnimated = hideAnimated
        configuration.openMode = openMode.flatMap { DCUniMPOpenMode(rawValue: $0.uintValue) } ?? .push
        configuration.extraData = extraData
        configuration.enableBackground = false
        return configuration
    }

    /// Port of SAFESTRING: nil / NSNull -> "", otherwise "%@" formatting.
    private static func safeString(_ value: Any?) -> String {
        guard let value, !(value is NSNull) else { return "" }
        return "\(value)"
    }

    /// Mirrors ObjC `intValue` on NSNumber / NSString.
    private static func intValue(_ value: Any) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        if let string = value as? NSString { return Int(string.intValue) }
        return nil
    }

    private static func machineName(_ systemInfo: inout utsname) -> String {
        withUnsafeBytes(of: &systemInfo.machine) { buffer in
            let bytes = buffer.prefix { $0 != 0 }
            return String(bytes: bytes, encoding: .utf8) ?? ""
        }
    }
}
