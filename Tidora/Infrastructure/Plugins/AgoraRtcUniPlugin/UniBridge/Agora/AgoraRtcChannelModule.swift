//
//  AgoraRtcChannelModule.swift
//  Tidora
//
//  Channel APIs were removed in Agora RTC 4.x in favor of Engine Ex connections.
//  Keep the module registered for reference-style WGT compatibility.
//

import Foundation

public extension AgoraRtcChannelModule {
    @objc
    func initManager() {}

    @objc
    func callMethod(_ params: NSDictionary, _ callback: @escaping WXModuleCallback) {
        let methodName = (params["method"] as? String) ?? "unknown"
        callback([
            "code": "2",
            "message": "Agora-RTC-ChannelModule is deprecated. Use Agora-RTC-EngineModule Ex APIs instead of \(methodName)."
        ])
    }
}
