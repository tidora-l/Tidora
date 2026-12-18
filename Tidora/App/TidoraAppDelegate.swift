import UIKit
import UserNotifications

/// UIKit app delegate bridge for UniMP SDK lifecycle (SwiftUI `App` cannot replace these hooks).
final class TidoraAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    /// Required by UniMP (`dc_getKeyWindow`); SwiftUI Scene apps do not create this by default.
    var window: UIWindow?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        UniMiniAppManager.shared.initializeSDK(launchOptions: launchOptions)
        // Scene-based SwiftUI apps never receive `applicationDidBecomeActive`; the notification still fires.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDidBecomeActive),
            name: UIApplication.didBecomeActiveNotification,
            object: nil
        )
        DispatchQueue.main.async { [weak self] in
            self?.syncKeyWindowIfNeeded()
        }
        return true
    }

    @objc private func handleDidBecomeActive() {
        syncKeyWindowIfNeeded()
        UniMiniAppManager.shared.applicationDidBecomeActive(UIApplication.shared)
        // ATT -> Push serial on first activation; 40s independent fallback is scheduled inside.
        LaunchPermissionSequencer.shared.startOnAppBecameActive()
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

    // MARK: - Remote notifications

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        UniMiniAppManager.shared.application(
            application,
            didRegisterForRemoteNotificationsWithDeviceToken: deviceToken
        )
    }

    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        UniMiniAppManager.shared.application(
            application,
            didFailToRegisterForRemoteNotificationsWithError: error
        )
        AppLogger.error("APNs registration failed: \(error.localizedDescription)")
    }

    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        UniMiniAppManager.shared.application(application, didReceiveRemoteNotification: userInfo)
        completionHandler(.noData)
    }

    // MARK: - UNUserNotificationCenterDelegate

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        completionHandler()
    }
}
