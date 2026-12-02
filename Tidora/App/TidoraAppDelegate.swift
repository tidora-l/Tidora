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
        // Open the switched applet as soon as the SDK is ready; RootShellView also holds host UI.
        DispatchQueue.main.async { [weak self] in
            self?.syncKeyWindowIfNeeded()
            AppletPluginService.shared.restoreSwitchedAppletOnLaunch()
        }
        return true
    }

    @objc private func handleDidBecomeActive() {
        syncKeyWindowIfNeeded()
        UniMiniAppManager.shared.applicationDidBecomeActive(UIApplication.shared)
        AppletPluginService.shared.restoreSwitchedAppletOnLaunch()
        // ATT → Push serial on first activation; 40s independent fallback is scheduled inside.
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

    // MARK: - Remote notifications

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        UniMiniAppManager.shared.application(
            application,
            didRegisterForRemoteNotificationsWithDeviceToken: deviceToken
        )
        MQTTPluginService.shared.handleDeviceToken(deviceToken)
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
        defer { completionHandler() }
        guard response.notification.request.trigger is UNPushNotificationTrigger else { return }
        let content = response.notification.request.content
        MQTTPluginService.shared.handleRemoteNotificationTap(
            title: content.title,
            body: content.body,
            subtitle: content.subtitle,
            userInfo: content.userInfo
        )
    }
}
