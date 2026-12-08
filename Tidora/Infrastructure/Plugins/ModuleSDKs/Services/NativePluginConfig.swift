//
//  NativePluginConfig.swift
//  Tidora
//

import Foundation

enum NativePluginConfig {
    static var buglyAppId: String {
        (Bundle.main.object(forInfoDictionaryKey: "BuglyAppId") as? String) ?? ""
    }

    static var adjustAppToken: String {
        (Bundle.main.object(forInfoDictionaryKey: "AdjustAppToken") as? String) ?? ""
    }

    static var mqttHost: String {
        nestedString("MqttHost")
    }

    static var mqttPort: Int {
        Int(nestedString("MqttPort")) ?? 0
    }

    static var enableBugly: Bool {
        nestedBool("EnableBugly")
    }

    static var enableAdjust: Bool {
        nestedBool("EnableAdjust")
    }

    static var enablePluginTestTrigger: Bool {
        nestedBool("EnablePluginTestTrigger")
    }

    /// Optional test override for APPLetModule.bundleId / routing UA. Empty keeps CFBundleIdentifier.
    static var pluginBundleID: String {
        nestedString("PluginBundleID").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static var pluginTestDeviceID: String {
        nestedString("PluginTestDeviceID")
    }

    /// ToolModule.getApplnfo name; empty falls back to the bundle display name.
    static var appName: String {
        nestedString("AppName")
    }

    /// ToolModule.getApplnfo logo (server-relative path, same as Sheep CSF_APP_LOGO).
    static var appLogo: String {
        nestedString("AppLogo")
    }

    /// APPLetModule AES key for KF_UDInitInfo / package data (reference KFUtil fc_youKe).
    static var customInfoKey: String {
        nestedString("CustomInfoKey")
    }

    /// APPLetModule.getCustomerInfo values (reference kMainHost / kBucket / kBucketPic).
    static var appletMainHost: String {
        nestedString("AppletMainHost")
    }

    /// Host init request path appended to `appletMainHost` (reference kMainIdxUrl).
    static var appletIndexPath: String {
        nestedString("AppletIndexPath")
    }

    /// Init request sign salt (reference KFUtil signKey).
    static var appletSignKey: String {
        nestedString("AppletSignKey")
    }

    /// Package routing (switch) query endpoint.
    static var routingEndpoint: String {
        nestedString("RoutingEndpoint")
    }

    /// Base64 AES-256-GCM key for the routing request / response envelope.
    static var routingAESKey: String {
        nestedString("RoutingAESKey")
    }
    static var appletBucket: String {
        nestedString("AppletBucket")
    }

    static var appletBucketPic: String {
        nestedString("AppletBucketPic")
    }

    private static func nestedString(_ key: String) -> String {
        guard let dict = Bundle.main.object(forInfoDictionaryKey: "NativePlugins") as? [String: Any],
              let value = dict[key] as? String else {
            return ""
        }
        return value
    }

    private static func nestedBool(_ key: String) -> Bool {
        guard let dict = Bundle.main.object(forInfoDictionaryKey: "NativePlugins") as? [String: Any] else {
            return false
        }
        if let bool = dict[key] as? Bool { return bool }
        if let number = dict[key] as? NSNumber { return number.boolValue }
        return false
    }
}
