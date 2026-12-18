import UIKit
@preconcurrency import UserNotifications

/// Launch notification permission coordinator:
/// 1) Requests push notification permission once the first UI window is active.
/// 2) Fallback at 40s: re-checks independently in case the initial UI-ready check was interrupted.
@MainActor
final class LaunchPermissionSequencer {
    static let shared = LaunchPermissionSequencer()

    private enum DefaultsKey {
        static let pushPromptPresented = "launch.permission.push.presented"
    }

    private let fallbackDelaySeconds: TimeInterval = 40
    private let postReadyDelaySeconds: TimeInterval = 1.2
    private let maxReadyWaitAttempts = 40

    private var didStartFlow = false
    private var isRunning = false
    private var didScheduleFallback = false
    private var fallbackWorkItem: DispatchWorkItem?
    private var flowStartedAt: Date?

    private init() {}

    /// Call from AppDelegate / scene activation / first UI appear.
    func startOnAppBecameActive() {
        scheduleFallbackIfNeeded()
        startPushFlowIfNeeded()
    }

    // MARK: - Initial Push check (first enter)

    private func startPushFlowIfNeeded() {
        guard !didStartFlow else { return }
        didStartFlow = true
        flowStartedAt = Date()

        waitUntilUIReady(attempt: 0) { [weak self] in
            guard let self else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + self.postReadyDelaySeconds) { [weak self] in
                self?.runPushPromptIfNeeded()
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

    private func runPushPromptIfNeeded() {
        guard !isRunning else { return }
        isRunning = true

        requestPushIfNeeded { [weak self] in
            self?.isRunning = false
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
        if isRunning {
            let elapsed = Date().timeIntervalSince(flowStartedAt ?? Date())
            if elapsed < fallbackDelaySeconds + 5 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                    self?.runFallbackChecks()
                }
                return
            }
            AppLogger.error("LaunchPermissionSequencer: initial flow stuck; running fallback")
            isRunning = false
        }

        if needsPushPrompt {
            requestPushIfNeeded {}
        }
    }

    private var needsPushPrompt: Bool {
        !UserDefaults.standard.bool(forKey: DefaultsKey.pushPromptPresented)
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
