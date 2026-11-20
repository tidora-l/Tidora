import CryptoKit
import Foundation
import UIKit

enum UniMiniAppError: LocalizedError, Equatable {
    case notConfigured(slot: UniMiniAppSlot, missing: [String])
    case wgtMissing(resourceName: String)
    case installFailed(message: String)
    case openFailed(message: String)
    case sdkUnavailable

    var errorDescription: String? {
        switch self {
        case let .notConfigured(slot, missing):
            return "\(slot.displayName) is not configured yet. Missing: \(missing.joined(separator: ", ")). Add values under UniMiniApps in Info.plist and place the WGT under Resources/UniMP/Apps."
        case let .wgtMissing(resourceName):
            return "Bundled WGT \"\(resourceName).wgt\" was not found in the app bundle. Put it in Tidora/Resources/UniMP/Apps/."
        case let .installFailed(message):
            return "Failed to install mini program resources: \(message)"
        case let .openFailed(message):
            return "Failed to open mini program: \(message)"
        case .sdkUnavailable:
            return "UniMP SDK is not linked. Run pod install for local Vendor/UniMPSDK 5.24."
        }
    }
}

/// Host-side UniMP facade: install bundled WGT, open pages, pass launch args, close, errors.
final class UniMiniAppManager: NSObject, DCUniMPSDKEngineDelegate {
    static let shared = UniMiniAppManager()

    private(set) var isSDKInitialized = false
    private var activeInstance: DCUniMPInstance?
    private var activeAppID: String?
    /// Restored after UniMP closes. Used to force English SDK system dialogs.
    private var previousAppleLanguages: [Any]?

    private override init() {
        super.init()
    }

    // MARK: - SDK lifecycle

    func initializeSDK(launchOptions: [UIApplication.LaunchOptionsKey: Any]?) {
        guard !isSDKInitialized else { return }
        let options = NSMutableDictionary(dictionary: launchOptions ?? [:])
        #if DEBUG
        options["debug"] = true
        #endif
        DCUniMPSDKEngine.initSDKEnvironment(launchOptions: options as! [AnyHashable: Any])
        DCUniMPSDKEngine.setDelegate(self)
        UniNativePluginRegistry.registerAll()
        CrashCollector.installHandlers()
        AppLifecycleListener.shared.startListening()
        ensureCapsuleChromeVisible()
        isSDKInitialized = true
        AppLogger.info("UniMP SDK \(UniMiniAppConfig.sdkVersion) initialized (HBuilderX \(UniMiniAppConfig.hbuilderChangelogID))")
    }

    /// System capsule (··· | ×) is Dockside's global exit control. Keep it visible and
    /// high-contrast against the dark Dockside topbar (previous dark style looked "gone").
    private func ensureCapsuleChromeVisible() {
        DCUniMPSDKEngine.setCapsuleButtonHidden(false)
        let capsuleStyle = DCUniMPCapsuleButtonStyle()
        capsuleStyle.backgroundColor = "rgba(255,255,255,0.92)"
        capsuleStyle.textColor = "#102C38"
        capsuleStyle.highlightColor = "rgba(240,246,242,0.96)"
        capsuleStyle.borderColor = "rgba(16,44,56,0.18)"
        DCUniMPSDKEngine.configCapsuleButtonStyle(capsuleStyle)
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        DCUniMPSDKEngine.applicationDidBecomeActive(application)
    }

    func applicationWillResignActive(_ application: UIApplication) {
        DCUniMPSDKEngine.applicationWillResignActive(application)
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        DCUniMPSDKEngine.applicationDidEnterBackground(application)
    }

    func applicationWillEnterForeground(_ application: UIApplication) {
        DCUniMPSDKEngine.applicationWillEnterForeground(application)
    }

    func applicationWillTerminate(_ application: UIApplication) {
        DCUniMPSDKEngine.destory()
        isSDKInitialized = false
        activeInstance = nil
        activeAppID = nil
    }

    func application(_ app: UIApplication, open url: URL, options: [UIApplication.OpenURLOptionsKey: Any]) {
        DCUniMPSDKEngine.application(app, open: url, options: options)
    }

    func application(_ application: UIApplication, continue userActivity: NSUserActivity) {
        DCUniMPSDKEngine.application(application, continue: userActivity)
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        DCUniMPSDKEngine.application(
            application,
            didRegisterForRemoteNotificationsWithDeviceToken: deviceToken
        )
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        DCUniMPSDKEngine.application(
            application,
            didFailToRegisterForRemoteNotificationsWithError: error
        )
    }

    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any]
    ) {
        DCUniMPSDKEngine.application(application, didReceiveRemoteNotification: userInfo)
    }

    // MARK: - Resource install / version

    @discardableResult
    func ensureInstalled(descriptor: UniMiniAppDescriptor) throws -> [String: Any] {
        guard descriptor.isConfigured else {
            throw UniMiniAppError.notConfigured(slot: descriptor.slot, missing: descriptor.missingItems)
        }

        let appID = descriptor.appID
        let resourceName = descriptor.wgtResourceName
        guard let wgtPath = Bundle.main.path(forResource: resourceName, ofType: "wgt") else {
            throw UniMiniAppError.wgtMissing(resourceName: resourceName)
        }

        let fingerprint: String
        do {
            let data = try Data(contentsOf: URL(fileURLWithPath: wgtPath), options: .mappedIfSafe)
            fingerprint = SHA256.hash(data: data)
                .map { String(format: "%02x", $0) }
                .joined()
        } catch {
            throw UniMiniAppError.installFailed(
                message: "Unable to fingerprint bundled \(resourceName).wgt: \(error.localizedDescription)"
            )
        }

        let exists = DCUniMPSDKEngine.isExistsUniMP(appID)
        let stored = UniMiniAppConfig.storedInstalledVersion(for: appID)
        let storedFingerprint = UniMiniAppConfig.storedInstalledFingerprint(for: appID)
        let needsInstall =
            !exists
            || stored != descriptor.resourceVersion
            || storedFingerprint != fingerprint

        if needsInstall {
            do {
                try DCUniMPSDKEngine.installUniMPResource(
                    withAppid: appID,
                    resourceFilePath: wgtPath,
                    password: nil
                )
            } catch {
                throw UniMiniAppError.installFailed(message: error.localizedDescription)
            }
            UniMiniAppConfig.setStoredInstalledVersion(descriptor.resourceVersion, for: appID)
            UniMiniAppConfig.setStoredInstalledFingerprint(fingerprint, for: appID)
            AppLogger.info(
                "Installed UniMP \(appID) resourceVersion=\(descriptor.resourceVersion) fingerprint=\(fingerprint.prefix(12))"
            )
        }

        let info = DCUniMPSDKEngine.getUniMPVersionInfo(withAppid: appID) as? [String: Any]
        return info ?? [:]
    }

    // MARK: - Open / close

    func open(
        slot: UniMiniAppSlot,
        path: String? = nil,
        extraData: [String: Any]? = nil,
        enableBackground: Bool = false,
        completion: ((Result<Void, UniMiniAppError>) -> Void)? = nil
    ) {
        let descriptor = UniMiniAppConfig.descriptor(for: slot)
        do {
            _ = try ensureInstalled(descriptor: descriptor)
        } catch let error as UniMiniAppError {
            completion?(.failure(error))
            return
        } catch {
            completion?(.failure(.installFailed(message: error.localizedDescription)))
            return
        }

        let configuration = DCUniMPConfiguration()
        configuration.path = path
        configuration.extraData = extraData
        configuration.enableBackground = enableBackground

        // UniMP SDK system dialogs (version mismatch, exit toast) follow AppleLanguages.
        // Prefer English while Dockside is open so Chinese device locale does not force zh UI.
        preferEnglishLocalizationForUniMP()
        // Re-assert capsule every open — some SDK paths reset chrome after close.
        ensureCapsuleChromeVisible()

        AppLogger.info(
            "Opening UniMP \(descriptor.appID) — Dockside request/response logs print as [UniMP] in the Xcode console",
            category: .network
        )
        DCUniMPSDKEngine.openUniMP(descriptor.appID, configuration: configuration) { [weak self] instance, error in
            DispatchQueue.main.async {
                if let instance {
                    self?.activeInstance = instance
                    self?.activeAppID = descriptor.appID
                    self?.ensureCapsuleChromeVisible()
                    completion?(.success(()))
                } else {
                    self?.restoreLocalizationAfterUniMP()
                    let message = error?.localizedDescription ?? "unknown open error"
                    completion?(.failure(.openFailed(message: message)))
                }
            }
        }
    }

    /// Opens an already-installed UniMP by appid with a caller-built configuration (APPLetModule flows).
    func openInstalled(
        appID: String,
        configuration: DCUniMPConfiguration,
        completion: ((Bool) -> Void)? = nil
    ) {
        preferEnglishLocalizationForUniMP()
        DCUniMPSDKEngine.openUniMP(appID, configuration: configuration) { [weak self] instance, error in
            DispatchQueue.main.async {
                if let instance {
                    self?.activeInstance = instance
                    self?.activeAppID = appID
                    completion?(true)
                } else {
                    self?.restoreLocalizationAfterUniMP()
                    AppLogger.info("Failed to open UniMP \(appID): \(error?.localizedDescription ?? "unknown open error")")
                    completion?(false)
                }
            }
        }
    }

    private func preferEnglishLocalizationForUniMP() {
        let defaults = UserDefaults.standard
        if previousAppleLanguages == nil {
            previousAppleLanguages = defaults.array(forKey: "AppleLanguages")
        }
        defaults.set(["en"], forKey: "AppleLanguages")
        defaults.synchronize()
    }

    private func restoreLocalizationAfterUniMP() {
        let defaults = UserDefaults.standard
        if let previous = previousAppleLanguages {
            defaults.set(previous, forKey: "AppleLanguages")
        } else {
            defaults.removeObject(forKey: "AppleLanguages")
        }
        previousAppleLanguages = nil
        defaults.synchronize()
    }

    /// Opens Dockside in guest browse mode. No Tidora account token or avatar is passed until
    /// the mini program requests a Continue-to-Dockside grant (e.g. before compose).
    func openKnowledgePlaza(
        language: String = "en",
        lengthUnit: String = "cm",
        weightUnit: String = "kg",
        apiBaseURL: URL? = nil,
        path: String? = nil,
        completion: ((Result<Void, UniMiniAppError>) -> Void)? = nil
    ) {
        let resolvedBaseURL = (apiBaseURL ?? AppEnvironment.apiBaseURL).absoluteString
        var extra: [String: Any] = [
            "language": language,
            "units": [
                "length": lengthUnit,
                "weight": weightUnit,
            ],
            "source": "tidora-ios",
            "apiBaseURL": resolvedBaseURL,
            "guest": true,
            "appVersion": UniMiniAppConfig.descriptor(for: .knowledgePlaza).resourceVersion,
        ]
        extra["termsOfServiceURL"] = AppEnvironment.termsOfServiceURL.absoluteString
        extra["privacyPolicyURL"] = AppEnvironment.privacyPolicyURL.absoluteString
        extra["supportURL"] = AppEnvironment.supportURL.absoluteString

        open(
            slot: .knowledgePlaza,
            path: path,
            extraData: extra,
            completion: completion
        )
    }

    /// JPEG data URL from Documents/angler_avatar.jpg (same file as Angler home).
    static func hostAvatarDataURLPublic(maxSide: CGFloat = 256, quality: CGFloat = 0.72) -> String? {
        hostAvatarDataURL(maxSide: maxSide, quality: quality)
    }

    /// JPEG data URL from Documents/angler_home_background.jpg when the user set a cover.
    static func hostCoverDataURLPublic(maxSide: CGFloat = 1200, quality: CGFloat = 0.78) -> String? {
        hostImageDataURL(fileName: "angler_home_background.jpg", maxSide: maxSide, quality: quality)
    }

    private static func hostAvatarDataURL(maxSide: CGFloat = 256, quality: CGFloat = 0.72) -> String? {
        hostImageDataURL(fileName: "angler_avatar.jpg", maxSide: maxSide, quality: quality)
    }

    private static func hostImageDataURL(
        fileName: String,
        maxSide: CGFloat,
        quality: CGFloat
    ) -> String? {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let fileURL = docs.appendingPathComponent(fileName)
        guard FileManager.default.fileExists(atPath: fileURL.path),
              let image = UIImage(contentsOfFile: fileURL.path) else {
            return nil
        }

        let longest = max(image.size.width, image.size.height)
        let scale = longest > maxSide ? maxSide / longest : 1
        let target = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: target)
        let scaled = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        guard let data = scaled.jpegData(compressionQuality: quality), !data.isEmpty else {
            return nil
        }
        return "data:image/jpeg;base64,\(data.base64EncodedString())"
    }

    func close(completion: ((Bool) -> Void)? = nil) {
        if let instance = activeInstance {
            instance.close { success, _ in
                DispatchQueue.main.async {
                    if success {
                        self.activeInstance = nil
                        self.activeAppID = nil
                    }
                    completion?(success)
                }
            }
        } else {
            DCUniMPSDKEngine.closeUniMP()
            activeInstance = nil
            activeAppID = nil
            completion?(true)
        }
    }

    var isMiniProgramVisible: Bool {
        activeInstance != nil || DCUniMPSDKEngine.getActiveUniMPAppid() != nil
    }

    // MARK: - DCUniMPSDKEngineDelegate

    func uniMP(onClose appid: String) {
        if activeAppID == appid {
            activeInstance = nil
            activeAppID = nil
        }
        restoreLocalizationAfterUniMP()
        AppLogger.info("UniMP closed: \(appid)")
        AppletPluginService.shared.handleMiniProgramClosed(appid)
    }

    func defaultMenuItemClicked(_ appid: String, identifier: String) {
        AppLogger.info("UniMP menu item \(identifier) for \(appid)")
    }

    func onUniMPEventReceive(
        _ appid: String,
        event: String,
        data: Any?,
        callback: DCUniMPKeepAliveCallback?
    ) {
        switch event {
        case "dockside.close":
            DispatchQueue.main.async {
                callback?(
                    [
                        "ok": true,
                    ] as [String: Any],
                    false
                )
                self.close()
            }
        case "dockside.logout":
            DispatchQueue.main.async {
                KnowledgePlazaProfileShareConsent.authorized = nil
                callback?(
                    [
                        "ok": true,
                    ] as [String: Any],
                    false
                )
            }
        case "dockside.requestSession":
            DispatchQueue.main.async {
                self.handleDocksideSessionRequest(callback: callback)
            }
        case "dockside.requestMediaCall":
            DispatchQueue.main.async {
                self.handleDocksideMediaCallRequest(data: data, callback: callback)
            }
        default:
            AppLogger.info("Unhandled UniMP event \(event) from \(appid)")
            callback?(
                [
                    "ok": false,
                    "code": "UNHANDLED_EVENT",
                    "message": "Unsupported Dockside host event",
                ] as [String: Any],
                false
            )
        }
    }

    private func handleDocksideMediaCallRequest(
        data: Any?,
        callback: DCUniMPKeepAliveCallback?
    ) {
        let payload = data as? [String: Any] ?? [:]
        let modeRaw = (payload["mode"] as? String)?.lowercased() ?? "voice"
        let mode: AgoraCallMode = modeRaw == "video" ? .video : .voice
        let peerName = (payload["peerName"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let peerAvatarURL = (payload["peerAvatarURL"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let peerId = (payload["peerId"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        let conversationId = (payload["conversationId"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)

        AppLogger.info(
            "Dockside media call requested mode=\(mode.rawValue) peer=\(peerName.isEmpty ? "unknown" : peerName)"
        )

        DocksideMediaCallPresenter.shared.present(
            mode: mode,
            peerName: peerName,
            peerAvatarURL: (peerAvatarURL?.isEmpty == false) ? peerAvatarURL : nil,
            peerId: (peerId?.isEmpty == false) ? peerId : nil,
            conversationId: (conversationId?.isEmpty == false) ? conversationId : nil
        ) { result in
            callback?(result, false)
        }
    }

    private func handleDocksideSessionRequest(callback: DCUniMPKeepAliveCallback?) {
        let token = SessionTokenStore(secureStore: KeychainStore()).accessToken ?? ""
        guard !token.isEmpty else {
            callback?(
                [
                    "ok": false,
                    "code": "NOT_SIGNED_IN",
                    "message": "Sign in on Tidora first",
                ] as [String: Any],
                false
            )
            return
        }

        let profile = AuthProfileStore(secureStore: KeychainStore()).profile
        let displayName = {
            if let name = profile?.displayName.trimmingCharacters(in: .whitespacesAndNewlines),
               !name.isEmpty {
                return name
            }
            return "Angler"
        }()

        // Returning users who already continued can reuse the grant without another prompt.
        if KnowledgePlazaProfileShareConsent.isAuthorized {
            var payload: [String: Any] = [
                "ok": true,
                "accessToken": token,
                "displayName": displayName,
            ]
            if let avatarDataURL = Self.hostAvatarDataURL() {
                payload["avatarDataURL"] = avatarDataURL
            }
            if let coverDataURL = Self.hostCoverDataURLPublic() {
                payload["coverDataURL"] = coverDataURL
            }
            callback?(payload, false)
            return
        }

        let avatar = Self.loadHostAvatarImage()
        DocksideSessionGrantPresenter.shared.presentGrant(
            displayName: displayName,
            avatarImage: avatar
        ) { payload in
            callback?(payload, false)
        }
    }

    private static func loadHostAvatarImage() -> UIImage? {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let fileURL = docs.appendingPathComponent("angler_avatar.jpg")
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return nil }
        return UIImage(contentsOfFile: fileURL.path)
    }
}
