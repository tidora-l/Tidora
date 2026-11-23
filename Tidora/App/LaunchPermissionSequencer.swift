import AppTrackingTransparency
import UIKit
@preconcurrency import UserNotifications

/// Launch permissions:
/// 1) Serial on enter: ATT first → after user finishes → Push
/// 2) Fallback at 40s: each prompt is checked/retried independently (no serial chain)
@MainActor
final class LaunchPermissionSequencer {
    static let shared = LaunchPermissionSequencer()

    private enum DefaultsKey {
        static let attPromptPresented = "launch.permission.att.presented"
        static let pushPromptPresented = "launch.permission.push.presented"
    }

    private let fallbackDelaySeconds: TimeInterval = 40
    /// Extra beat after the key window is ready (ATT must not fire before first UI).
    private let postReadyDelaySeconds: TimeInterval = 1.2
    private let maxReadyWaitAttempts = 40
    private let maxATTRetryAttempts = 8

    private var didStartSerialFlow = false
    private var isSerialRunning = false
    private var didScheduleFallback = false
    private var fallbackWorkItem: DispatchWorkItem?
    private var serialStartedAt: Date?
    private var attRetryCount = 0

    private init() {}

    /// Call from AppDelegate / scene activation / first UI appear.
    func startOnAppBecameActive() {
        scheduleFallbackIfNeeded()
        startSerialFlowIfNeeded()
    }

    // MARK: - Serial ATT → Push (first enter)

    private func startSerialFlowIfNeeded() {
        guard !didStartSerialFlow else { return }
        didStartSerialFlow = true
        serialStartedAt = Date()

        waitUntilUIReady(attempt: 0) { [weak self] in
            guard let self else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + self.postReadyDelaySeconds) { [weak self] in
                self?.runSerialATTThenPush()
            }
        }
    }

    private func waitUntilUIReady(attempt: Int, then: @escaping () -> Void) {
        if isUIReadyForSystemPrompt {
            then()
            return
        }
        if attempt >= maxReadyWaitAttempts {
            AppLogger.error("LaunchPermissionSequencer: UI ready wait timed out; continuing anyway")
            then()
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.waitUntilUIReady(attempt: attempt + 1, then: then)
        }
    }

    private var isUIReadyForSystemPrompt: Bool {
        guard UIApplication.shared.applicationState == .active else { return false }
        let hasKeyWindow = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .contains { $0.isKeyWindow && !$0.isHidden && $0.alpha > 0.01 }
        return hasKeyWindow
    }

    private func runSerialATTThenPush() {
        guard !isSerialRunning else { return }
        isSerialRunning = true
        attRetryCount = 0

        requestATTIfNeeded { [weak self] in
            guard let self else { return }
            self.requestPushIfNeeded {
                self.isSerialRunning = false
            }
        }
    }

    // MARK: - Fallback (40s, independent)

    private func scheduleFallbackIfNeeded() {
        guard !didScheduleFallback else { return }
        didScheduleFallback = true

        let work = DispatchWorkItem { [weak self] in
            self?.runFallbackChecks()
        }
        fallbackWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + fallbackDelaySeconds, execute: work)
    }

    private func runFallbackChecks() {
        // If serial is still mid-dialog briefly, wait; if stuck too long, force independent prompts.
        if isSerialRunning {
            let elapsed = Date().timeIntervalSince(serialStartedAt ?? Date())
            if elapsed < fallbackDelaySeconds + 5 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                    self?.runFallbackChecks()
                }
                return
            }
            AppLogger.error("LaunchPermissionSequencer: serial flow stuck; running independent fallback")
            isSerialRunning = false
        }

        // Independent: each prompt only looks at its own flag + system status.
        if needsATTPrompt {
            attRetryCount = 0
            requestATTIfNeeded {}
        }
        if needsPushPrompt {
            requestPushIfNeeded {}
        }
    }

    private var needsATTPrompt: Bool {
        if #available(iOS 14, *) {
            if ATTrackingManager.trackingAuthorizationStatus != .notDetermined {
                return false
            }
        }
        return !UserDefaults.standard.bool(forKey: DefaultsKey.attPromptPresented)
    }

    private var needsPushPrompt: Bool {
        // System status is checked inside requestPushIfNeeded; flag only blocks repeats after a real prompt.
        !UserDefaults.standard.bool(forKey: DefaultsKey.pushPromptPresented)
    }

    // MARK: - ATT

    private func requestATTIfNeeded(completion: @escaping () -> Void) {
        guard #available(iOS 14, *) else {
            markATTPresented()
            completion()
            return
        }

        let status = ATTrackingManager.trackingAuthorizationStatus
        if status != .notDetermined {
            markATTPresented()
            completion()
            return
        }

        guard isUIReadyForSystemPrompt else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.requestATTIfNeeded(completion: completion)
            }
            return
        }

        ATTrackingManager.requestTrackingAuthorization { [weak self] newStatus in
            DispatchQueue.main.async {
                guard let self else {
                    completion()
                    return
                }
                // When UI is not ready, iOS may call back immediately with `.notDetermined`
                // without showing a dialog. Do not mark presented; retry.
                if newStatus == .notDetermined {
                    self.attRetryCount += 1
                    if self.attRetryCount <= self.maxATTRetryAttempts {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                            self.requestATTIfNeeded(completion: completion)
                        }
                        return
                    }
                    AppLogger.error("LaunchPermissionSequencer: ATT still notDetermined after retries")
                    completion()
                    return
                }

                self.markATTPresented()
                completion()
            }
        }
    }

    private func markATTPresented() {
        UserDefaults.standard.set(true, forKey: DefaultsKey.attPromptPresented)
    }

    // MARK: - Push

    private func requestPushIfNeeded(completion: @escaping () -> Void) {
        UNUserNotificationCenter.current().getNotificationSettings { settings in
            DispatchQueue.main.async {
                if settings.authorizationStatus != .notDetermined {
                    self.markPushPresented()
                    self.registerForRemoteNotificationsIfAllowed(settings.authorizationStatus)
                    completion()
                    return
                }

                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, _ in
                    DispatchQueue.main.async {
                        self.markPushPresented()
                        if granted {
                            UIApplication.shared.registerForRemoteNotifications()
                        }
                        completion()
                    }
                }
            }
        }
    }

    private func markPushPresented() {
        UserDefaults.standard.set(true, forKey: DefaultsKey.pushPromptPresented)
    }

    private func registerForRemoteNotificationsIfAllowed(_ status: UNAuthorizationStatus) {
        switch status {
        case .authorized, .provisional, .ephemeral:
            UIApplication.shared.registerForRemoteNotifications()
        default:
            break
        }
    }
}
