//
//  AppLifecycleListener.swift
//  Tidora
//
//  Swift port of the KFGlobalManager lifecycle callback used by ToolModule.installAppListener.
//

import UIKit

final class AppLifecycleListener {
    static let shared = AppLifecycleListener()

    enum Event: Int {
        case willActive = 0
        case didActive
        case willResignActive
        case didEnterBackground
    }

    var callback: ((Event) -> Void)?
    private var observers: [NSObjectProtocol] = []

    private init() {}

    func startListening() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        let mapping: [(Notification.Name, Event)] = [
            (UIApplication.willEnterForegroundNotification, .willActive),
            (UIApplication.didBecomeActiveNotification, .didActive),
            (UIApplication.willResignActiveNotification, .willResignActive),
            (UIApplication.didEnterBackgroundNotification, .didEnterBackground)
        ]
        observers = mapping.map { name, event in
            center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.callback?(event)
            }
        }
    }

    /// The reference re-opens the default applet here, which only applies to applet-shell hosts.
    func onHide() {
        AppLogger.info("ToolModule.uniMpOnHide", category: .general)
    }
}
