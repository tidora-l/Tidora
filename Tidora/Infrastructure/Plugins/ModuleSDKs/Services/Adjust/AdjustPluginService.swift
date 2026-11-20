//
//  AdjustPluginService.swift
//  Tidora
//
//  Swift port of reference KFAdjustModule against Adjust SDK 5.x.
//

import AdjustSdk
import Foundation

final class AdjustPluginService: NSObject {
    static let shared = AdjustPluginService()

    private var keepAliveCallback: WXModuleKeepAliveCallback?
    private var sessionBack = false
    private var eventBack = false

    private override init() {
        super.init()
    }

    func initialize(options: [String: Any], callback: WXModuleKeepAliveCallback?) {
        guard let appToken = stringValue(options["appToken"]), !appToken.isEmpty else {
            callback?("empty appToken", false)
            return
        }

        let sandbox = intValue(options["sandbox"]) == 1
        let environment = sandbox ? ADJEnvironmentSandbox : ADJEnvironmentProduction
        sessionBack = boolValue(options["sessionBack"])
        eventBack = boolValue(options["eventBack"])
        keepAliveCallback = callback

        guard let config = ADJConfig(appToken: appToken, environment: environment) else {
            callback?("invalid adjust config", false)
            return
        }
        if let logLevel = options["log_level"] as? NSNumber {
            config.logLevel = ADJLogLevel(rawValue: logLevel.uintValue) ?? ADJLogLevel.info
        } else {
            config.logLevel = .info
        }
        if options["is_SKAd"] != nil {
            config.disableSkanAttribution()
        }
        if let deviceId = stringValue(options["device_id"]), !deviceId.isEmpty {
            config.externalDeviceId = deviceId
        }
        if boolValue(options["in_background"]) {
            config.enableSendingInBackground()
        }
        config.delegate = self
        Adjust.initSdk(config)
        callback?("success", false)
    }

    func trackEvent(options: [String: Any], callback: WXModuleKeepAliveCallback?) {
        guard let token = stringValue(options["token"]), !token.isEmpty else {
            callback?(false, false)
            return
        }
        guard let event = ADJEvent(eventToken: token) else {
            callback?(false, false)
            return
        }
        if let revenue = options["revenue"] as? NSNumber,
           let currency = stringValue(options["currency"]), !currency.isEmpty {
            event.setRevenue(revenue.doubleValue, currency: currency)
        }
        if let callbackId = stringValue(options["callbackId"]), !callbackId.isEmpty {
            event.setCallbackId(callbackId)
        }
        Adjust.trackEvent(event)
        callback?(true, false)
    }

    func attribution(callback: WXModuleCallback?) {
        Adjust.attribution { [weak self] attribution in
            callback?(self?.attributionDictionary(attribution) ?? [:])
        }
    }

    func adId(callback: WXModuleCallback?) {
        Adjust.adid { adid in
            callback?(adid ?? "")
        }
    }

    func idfa(callback: WXModuleCallback?) {
        Adjust.idfa { idfa in
            callback?(idfa ?? "")
        }
    }

    func setEnabled(_ enabled: Bool) {
        if enabled {
            Adjust.enable()
        } else {
            Adjust.disable()
        }
    }

    func sdkVersion(callback: WXModuleCallback?) {
        Adjust.sdkVersion { version in
            callback?(version ?? "")
        }
    }

    func requestTrackingAuthorization(callback: WXModuleCallback?) {
        Adjust.requestAppTrackingAuthorization { status in
            // Sheep KFAdjustModule returns `{ status: <UInt> }`.
            callback?(["status": status])
        }
    }

    func appTrackingAuthorizationStatus() -> Int {
        Int(Adjust.appTrackingAuthorizationStatus())
    }

    /// Adjust 5 removed `checkForNewAttStatus`; re-read ATT via the current request API.
    func checkForNewAttStatus() {
        Adjust.requestAppTrackingAuthorization { _ in }
    }

    private func attributionDictionary(_ attribution: ADJAttribution?) -> [String: Any] {
        guard let attribution else { return [:] }
        return [
            "trackerToken": attribution.trackerToken ?? "",
            "trackerName": attribution.trackerName ?? "",
            "network": attribution.network ?? "",
            "campaign": attribution.campaign ?? "",
            "adgroup": attribution.adgroup ?? "",
            "creative": attribution.creative ?? "",
            "clickLabel": attribution.clickLabel ?? "",
            "adid": attribution.jsonResponse?["adid"] as? String ?? ""
        ]
    }

    private func stringValue(_ value: Any?) -> String? {
        if let string = value as? String { return string }
        if let number = value as? NSNumber { return number.stringValue }
        return nil
    }

    private func intValue(_ value: Any?) -> Int {
        if let number = value as? NSNumber { return number.intValue }
        if let string = value as? String { return Int(string) ?? 0 }
        return 0
    }

    private func boolValue(_ value: Any?) -> Bool {
        if let bool = value as? Bool { return bool }
        if let number = value as? NSNumber { return number.boolValue }
        if let string = value as? String { return (string as NSString).boolValue }
        return false
    }
}

extension AdjustPluginService: AdjustDelegate {
    func adjustAttributionChanged(_ attribution: ADJAttribution?) {
        guard sessionBack else { return }
        keepAliveCallback?(attributionDictionary(attribution), true)
    }

    func adjustEventTrackingSucceeded(_ eventSuccessResponseData: ADJEventSuccess?) {
        guard eventBack else { return }
        keepAliveCallback?([
            "message": eventSuccessResponseData?.message ?? "",
            "timestamp": eventSuccessResponseData?.timestamp ?? "",
            "adid": eventSuccessResponseData?.adid ?? "",
            "eventToken": eventSuccessResponseData?.eventToken ?? "",
            "callbackId": eventSuccessResponseData?.callbackId ?? ""
        ], true)
    }

    func adjustEventTrackingFailed(_ eventFailureResponseData: ADJEventFailure?) {
        guard eventBack else { return }
        keepAliveCallback?([
            "message": eventFailureResponseData?.message ?? "",
            "timestamp": eventFailureResponseData?.timestamp ?? "",
            "adid": eventFailureResponseData?.adid ?? "",
            "eventToken": eventFailureResponseData?.eventToken ?? "",
            "callbackId": eventFailureResponseData?.callbackId ?? "",
            "willRetry": eventFailureResponseData?.willRetry ?? false
        ], true)
    }
}
