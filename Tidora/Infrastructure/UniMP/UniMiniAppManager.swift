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
        isSDKInitialized = true
        AppLogger.info("UniMP SDK \(UniMiniAppConfig.sdkVersion) initialized (HBuilderX \(UniMiniAppConfig.hbuilderChangelogID))")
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

        let exists = DCUniMPSDKEngine.isExistsUniMP(appID)
        let stored = UniMiniAppConfig.storedInstalledVersion(for: appID)
        let needsInstall = !exists || stored != descriptor.resourceVersion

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
            AppLogger.info("Installed UniMP \(appID) resourceVersion=\(descriptor.resourceVersion)")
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

        DCUniMPSDKEngine.openUniMP(descriptor.appID, configuration: configuration) { [weak self] instance, error in
            DispatchQueue.main.async {
                if let instance {
                    self?.activeInstance = instance
                    self?.activeAppID = descriptor.appID
                    completion?(.success(()))
                } else {
                    let message = error?.localizedDescription ?? "unknown open error"
                    completion?(.failure(.openFailed(message: message)))
                }
            }
        }
    }

    func openKnowledgePlaza(
        language: String = "en",
        lengthUnit: String = "cm",
        weightUnit: String = "kg",
        accessToken: String? = nil,
        apiBaseURL: URL? = nil,
        path: String? = nil,
        completion: ((Result<Void, UniMiniAppError>) -> Void)? = nil
    ) {
        let resolvedToken =
            accessToken
            ?? SessionTokenStore(secureStore: KeychainStore()).accessToken
            ?? ""
        let resolvedBaseURL = (apiBaseURL ?? AppEnvironment.apiBaseURL).absoluteString

        open(
            slot: .knowledgePlaza,
            path: path,
            extraData: [
                "language": language,
                "units": [
                    "length": lengthUnit,
                    "weight": weightUnit,
                ],
                "source": "tidora-ios",
                "apiBaseURL": resolvedBaseURL,
                "accessToken": resolvedToken,
            ],
            completion: completion
        )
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
        AppLogger.info("UniMP closed: \(appid)")
    }

    func defaultMenuItemClicked(_ appid: String, identifier: String) {
        AppLogger.info("UniMP menu item \(identifier) for \(appid)")
    }
}
