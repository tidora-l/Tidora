//
//  AgoraRtcService.swift
//  Tidora
//
//  Native Swift facade over RtcEngineManager for app features (Call, etc.).
//  Uni WGT continues to use AgoraRtcEngineModule.callMethod against the same manager types.
//

import AgoraRtcKit
import Combine
import Foundation
import UIKit

/// Shared RTC capability surface for native Swift callers.
@MainActor
final class AgoraRtcService: ObservableObject {
    static let shared = AgoraRtcService()

    @Published private(set) var lastEventName: String?
    @Published private(set) var lastEventPayload: [String: Any]?

    private var manager: RtcEngineManager?
    private let eventSubject = PassthroughSubject<(String, [String: Any?]?), Never>()

    var eventPublisher: AnyPublisher<(String, [String: Any?]?), Never> {
        eventSubject.eraseToAnyPublisher()
    }

    var engine: AgoraRtcEngineKit? {
        manager?.engine
    }

    private init() {}

    /// Ensures an engine manager exists and is bound to the event hub.
    @discardableResult
    func ensureManager() -> RtcEngineManager {
        if let manager {
            return manager
        }
        let created = RtcEngineManager { [weak self] name, data in
            Task { @MainActor in
                self?.lastEventName = name
                self?.lastEventPayload = data?.compactMapValues { $0 }
                self?.eventSubject.send((name, data))
            }
        }
        manager = created
        return created
    }

    func createEngine(appId: String) {
        let mgr = ensureManager()
        let callback = NativePluginCallback()
        let config: [String: Any] = [
            "appId": appId
        ]
        mgr.create(["config": config] as NSDictionary, callback)
    }

    func destroyEngine() {
        guard let manager else { return }
        let callback = NativePluginCallback()
        manager.destroy(callback)
        self.manager = nil
    }

    /// Dynamic dispatch compatible with Uni `callMethod({ method, args })`.
    func callMethod(_ method: String, args: [String: Any]? = nil, completion: ((Any?) -> Void)? = nil) {
        let mgr = ensureManager()
        let callback = NativePluginCallback(completion)
        if let args {
            let selector = NSSelectorFromString(method + "::")
            if mgr.responds(to: selector) {
                mgr.perform(selector, with: args as NSDictionary, with: callback)
                return
            }
        }
        let selector = NSSelectorFromString(method + ":")
        if mgr.responds(to: selector) {
            mgr.perform(selector, with: callback)
            return
        }
        completion?(["code": "2", "message": "method not found: \(method)"])
    }

    static var capabilities: [String: Any] {
        RtcEngineManager.capabilityMap() as? [String: Any] ?? [:]
    }
}

/// Minimal Callback adapter for native Swift call sites.
final class NativePluginCallback: NSObject, Callback {
    private let completion: ((Any?) -> Void)?

    init(_ completion: ((Any?) -> Void)? = nil) {
        self.completion = completion
    }

    func success(_ data: Any?) {
        completion?(data)
    }

    func failure(_ code: String, _ message: String) {
        completion?(["code": code, "message": message])
    }
}
