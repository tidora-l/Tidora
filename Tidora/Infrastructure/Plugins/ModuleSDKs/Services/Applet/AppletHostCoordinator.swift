//
//  AppletHostCoordinator.swift
//  Tidora
//
//  Swift port of the reference host package-switch chain (sheepCore):
//  checkKFAppInstall -> firstRequest -> initRequestSucceed -> downloadPerfectWgt -> checkShouldOpenAtOnce.
//

import Foundation
import Network
import UIKit

final class AppletHostCoordinator {
    static let shared = AppletHostCoordinator()

    private let maxRetryTimes = 10
    private let reloadDelay: TimeInterval = 2

    private(set) var initSuccess = false
    private(set) var pageInfo: Any?
    private var isRequesting = false
    private var retryTimes = 0
    private var pathMonitor: NWPathMonitor?
    private var reloadWorkItem: DispatchWorkItem?
    private var foregroundObserver: NSObjectProtocol?

    private var applet: AppletPluginService { .shared }

    private init() {}

    // MARK: - Entry

    /// Reference checkKFAppInstall: ensure the built-in applet, open it unless the perfect app takes over, then run the init request.
    func checkKFAppInstall(openKFApp: Bool = true) {
        startObservers()
        let descriptor = UniMiniAppConfig.descriptor(for: .knowledgePlaza)
        let installed = (try? UniMiniAppManager.shared.ensureInstalled(descriptor: descriptor)) != nil
        if installed, openKFApp, !applet.perfectAtOnce {
            applet.openKFApp(options: ["animate": NSNumber(value: false)])
        }
        firstRequest()
    }

    /// Starts only the init request chain without opening the built-in applet.
    func start() {
        startObservers()
        firstRequest()
    }

    // MARK: - Init request

    func firstRequest() {
        guard retryTimes <= maxRetryTimes else {
            AppLogger.error("Applet init request tried more than \(maxRetryTimes) times")
            return
        }
        retryTimes += 1
        guard !isRequesting else {
            AppLogger.error("Applet init request already in flight")
            return
        }
        guard let url = initRequestURL() else {
            AppLogger.error("Applet init request URL is not configured")
            return
        }
        guard let bodyKey = AppletInitUtil.paramKey() else {
            AppLogger.error("Applet init request key generation failed")
            return
        }

        var params: [String: String] = [
            "d": AppletInitUtil.keyForInitRequest(),
            "current_status": applet.perfectAtOnce ? "2" : "1",
            "times": AppletInitUtil.timesForInitRequest(),
            "nonce": AppletInitUtil.nonceForInitRequest(),
        ]
        if let defaultAppId = applet.defaultAppId, !defaultAppId.isEmpty {
            params["appid"] = defaultAppId
        }
        params["sign"] = AppletInitUtil.signForInitRequest(params)

        let json = AppletSecTools.jsonString(with: params)
        guard let body = AppletSecTools.encrypt(Data(json.utf8), key: bodyKey) else {
            AppLogger.error("Applet init request body encryption failed")
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = body
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(AppletInitUtil.encryptedUserAgentHeader(), forHTTPHeaderField: "ua")

        isRequesting = true
        URLSession.shared.dataTask(with: request) { [weak self] data, _, error in
            DispatchQueue.main.async {
                guard let self else { return }
                self.isRequesting = false
                if let error {
                    AppLogger.error("Applet init request failed: \(error.localizedDescription)")
                    self.checkShouldReload()
                    return
                }
                guard let data,
                      let decrypted = AppletSecTools.decrypt(data, key: bodyKey) else {
                    AppLogger.error("Applet init request bad response or decrypt error")
                    return
                }
                let object = (try? JSONSerialization.jsonObject(with: decrypted)) as? [String: Any]
                self.initRequestSucceed(object)
            }
        }.resume()
    }

    private func initRequestURL() -> URL? {
        let host = NativePluginConfig.appletMainHost
        guard !host.isEmpty else { return nil }
        return URL(string: host + NativePluginConfig.appletIndexPath)
    }

    private func checkShouldReload() {
        reloadWorkItem?.cancel()
        let workItem = DispatchWorkItem { [weak self] in
            self?.firstRequest()
        }
        reloadWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + reloadDelay, execute: workItem)
    }

    // MARK: - Response

    private func initRequestSucceed(_ response: [String: Any]?) {
        initSuccess = true
        guard let response, Self.intValue(response["ok"]) == 1 else { return }

        guard let data = response["data"] as? [String: Any] else {
            applet.setPerfectAtOnce(false)
            return
        }

        if let page = data["page"] as? [String: Any] {
            if let p1 = page["p1"] as? [String: Any] {
                saveAppDisplayInfo(p1)
                applet.storeInitInfo(["info": p1], forAppID: applet.kfAppID)
            }
            pageInfo = page["p2"]
            return
        }

        applet.setPerfectAtOnce(Self.intValue(data["stat"]) == 1)

        let info = data["info"] as? [String: Any]
        var diskInfo: [String: Any] = [:]
        if let info {
            diskInfo["info"] = info
            saveAppDisplayInfo(info)
        }
        if let push = data["push"] {
            diskInfo["push"] = push
        }

        let wgt = info?["wgt"] as? [String: Any]
        let wgtURL = Self.string(wgt?["url"])
        let wgtAppID = Self.string(wgt?["appid"])
        let hasWgt = !wgtURL.isEmpty && !wgtAppID.isEmpty

        if !diskInfo.isEmpty {
            let targetAppID: String
            if let defaultAppId = applet.defaultAppId, !defaultAppId.isEmpty {
                targetAppID = defaultAppId
            } else if hasWgt {
                targetAppID = wgtAppID
            } else {
                targetAppID = applet.kfAppID
            }
            applet.storeInitInfo(diskInfo, forAppID: targetAppID)
        }

        if hasWgt {
            applet.setPerfectAppId(wgtAppID)
            if wgtURL != applet.storedPerfectWgtURL {
                applet.downloadPerfectWgt(wgtURL) { [weak self] success in
                    guard let self else { return }
                    if success {
                        self.applet.checkShouldOpenAtOnce()
                    } else {
                        self.checkShouldReload()
                    }
                }
                return
            }
        }

        applet.checkShouldOpenAtOnce()
    }

    private func saveAppDisplayInfo(_ info: [String: Any]) {
        let defaults = UserDefaults.standard
        let name = Self.string(info["app_name"])
        if !name.isEmpty {
            defaults.set(name, forKey: applet.appNameKey)
        }
        let logo = Self.string(info["app_logo"])
        if !logo.isEmpty {
            defaults.set(logo, forKey: applet.appIconKey)
        }
    }

    // MARK: - Observers

    private func startObservers() {
        if foregroundObserver == nil {
            foregroundObserver = NotificationCenter.default.addObserver(
                forName: UIApplication.willEnterForegroundNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                self?.applet.checkShouldOpenAtOnce()
            }
        }

        guard pathMonitor == nil else { return }
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            let satisfied = path.status == .satisfied
            DispatchQueue.main.async {
                guard let self, satisfied, !self.initSuccess else { return }
                self.retryTimes = 0
                self.firstRequest()
            }
        }
        monitor.start(queue: DispatchQueue(label: "com.tidora.applet.reachability"))
        pathMonitor = monitor
    }

    // MARK: - Helpers

    private static func string(_ value: Any?) -> String {
        guard let value, !(value is NSNull) else { return "" }
        return "\(value)"
    }

    private static func intValue(_ value: Any?) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        if let string = value as? String { return Int(string) }
        return nil
    }
}
