import UIKit

/// UIKit app delegate bridge for UniMP SDK lifecycle (SwiftUI `App` cannot replace these hooks).
final class TidoraAppDelegate: NSObject, UIApplicationDelegate {
    /// Required by UniMP (`dc_getKeyWindow`); SwiftUI Scene apps do not create this by default.
    var window: UIWindow?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UniMiniAppManager.shared.initializeSDK(launchOptions: launchOptions)
        return true
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        syncKeyWindowIfNeeded()
        UniMiniAppManager.shared.applicationDidBecomeActive(application)
    }

    private func syncKeyWindowIfNeeded() {
        guard window == nil else { return }
        window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)
            ?? UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first
    }

    func applicationWillResignActive(_ application: UIApplication) {
        UniMiniAppManager.shared.applicationWillResignActive(application)
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        UniMiniAppManager.shared.applicationDidEnterBackground(application)
    }

    func applicationWillEnterForeground(_ application: UIApplication) {
        UniMiniAppManager.shared.applicationWillEnterForeground(application)
    }

    func applicationWillTerminate(_ application: UIApplication) {
        UniMiniAppManager.shared.applicationWillTerminate(application)
    }

    func application(
        _ app: UIApplication,
        open url: URL,
        options: [UIApplication.OpenURLOptionsKey: Any] = [:]
    ) -> Bool {
        UniMiniAppManager.shared.application(app, open: url, options: options)
        return true
    }

    func application(
        _ application: UIApplication,
        continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([UIUserActivityRestoring]?) -> Void
    ) -> Bool {
        UniMiniAppManager.shared.application(application, continue: userActivity)
        return true
    }
}
