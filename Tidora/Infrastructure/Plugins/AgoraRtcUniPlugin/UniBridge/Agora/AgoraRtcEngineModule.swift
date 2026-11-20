//
//  AgoraRtcEngineModule.swift
//  AgoraRtcUniPlugin
//
//  Created by LXH on 2020/12/14.
//

import Foundation

fileprivate struct AssociatedKeys {
    static var manager: UInt8 = 0
}

public extension AgoraRtcEngineModule {
    private var manager: RtcEngineManager? {
        get {
            return objc_getAssociatedObject(self, &AssociatedKeys.manager) as? RtcEngineManager
        }
        set {
            objc_setAssociatedObject(self, &AssociatedKeys.manager, newValue, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
    }
    
    @objc
    func initManager() {
        manager = RtcEngineManager() { [weak self] methodName, data in
            self?.emit(methodName, data)
        }
    }

    private func emit(_ methodName: String, _ data: Dictionary<String, Any?>?) {
        weexInstance?.fireGlobalEvent("\(RtcEngineEventHandler.PREFIX)\(methodName)", params: data)
    }
    
    weak var engine: AgoraRtcEngineKit? {
        return manager?.engine
    }

    /// Direct module entry, same as Android: getCapabilities(callback).
    /// Old bases do not export this selector, so JS can test typeof first.
    @objc
    func getCapabilities(_ callback: WXModuleCallback?) {
        callback?(RtcEngineManager.capabilityMap())
    }

    /// Must match `detectPersonPresenceFromFrame:callback:`. A `_ callback` label
    /// exports `::`, Weex never calls it, and the JS callback is dropped.
    @objc(detectPersonPresenceFromFrame:callback:)
    func detectPersonPresenceFromFrame(_ params: NSDictionary, callback: WXModuleKeepAliveCallback?) {
        let uniCallback = UniCallback { result in
            DispatchQueue.main.async {
                callback?(result, false)
            }
        }
        PersonPresenceFrameCoordinator.shared.detectPersonPresenceFromFrame(params, uniCallback)
    }

    @objc
    func cancelPersonPresenceFromFrame(_ callback: WXModuleCallback?) {
        PersonPresenceFrameCoordinator.shared.cancelPersonPresenceFromFrame(UniCallback(callback))
    }

    @objc
    func releasePersonDetector(_ callback: WXModuleCallback?) {
        PersonPresenceFrameCoordinator.shared.releaseDetector(UniCallback(callback))
    }

    @objc
    func callMethod(_ params: NSDictionary, _ callback: @escaping WXModuleCallback) {
        guard let methodName = params["method"] as? String, !methodName.isEmpty else {
            callback(["code": "2", "message": "invalid method"])
            return
        }
        guard let manager = manager else {
            callback(["code": "2", "message": "engine not initialized"])
            return
        }
        let uniCallback = UniCallback(callback)
        // `callRtc` always sends args, even `{}`. No-arg methods only export `name:`.
        if let args = params["args"] as? NSDictionary {
            let selector = NSSelectorFromString(methodName + "::")
            if manager.responds(to: selector) {
                manager.perform(selector, with: args, with: uniCallback)
                return
            }
        }
        let selector = NSSelectorFromString(methodName + ":")
        if manager.responds(to: selector) {
            manager.perform(selector, with: uniCallback)
            return
        }
        callback(["code": "2", "message": "method not found: \(methodName)"])
    }
}
