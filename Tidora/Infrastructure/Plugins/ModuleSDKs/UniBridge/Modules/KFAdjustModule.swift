import Foundation

public extension KFAdjustModule {
    @objc(init:callback:)
    func initialize(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        fuc_init(options, callback: callback)
    }

    @objc(fuc_init:callback:)
    func fuc_init(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        AdjustPluginService.shared.initialize(options: (options as? [String: Any]) ?? [:], callback: callback)
    }

    @objc(event:callback:)
    func event(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        fuc_event(options, callback: callback)
    }

    @objc(fuc_event:callback:)
    func fuc_event(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        AdjustPluginService.shared.trackEvent(options: (options as? [String: Any]) ?? [:], callback: callback)
    }

    @objc(setEnabled:)
    func setEnabled(_ options: NSDictionary?) {
        fuc_setEnabled(options)
    }

    @objc(getAttribution:callback:)
    func getAttribution(_ options: NSDictionary?, callback: WXModuleCallback?) {
        AdjustPluginService.shared.attribution(callback: callback)
    }

    @objc(getAdId:callback:)
    func getAdId(_ options: NSDictionary?, callback: WXModuleCallback?) {
        AdjustPluginService.shared.adId(callback: callback)
    }

    @objc(getIDFA)
    func getIDFA() -> String {
        // Adjust 5 exposes IDFA asynchronously; sync export returns empty and JS should prefer async path.
        return ""
    }

    @objc(fuc_setEnabled:)
    func fuc_setEnabled(_ options: NSDictionary?) {
        let enabled = ((options?["enabled"] as? NSNumber)?.boolValue)
            ?? ((options?["enabled"] as? String) as NSString?)?.boolValue
            ?? true
        AdjustPluginService.shared.setEnabled(enabled)
    }

    @objc func appTrackingAuthorizationStatus() -> NSNumber {
        fuc_appTrackingAuthorizationStatus()
    }

    @objc(requestTrackingAuthorization:callback:)
    func requestTrackingAuthorization(_ options: NSDictionary?, callback: WXModuleCallback?) {
        AdjustPluginService.shared.requestTrackingAuthorization(callback: callback)
    }

    @objc(fuc_checkForNewAttStatus)
    func fuc_checkForNewAttStatus() {
        AdjustPluginService.shared.checkForNewAttStatus()
    }

    @objc(fuc_appTrackingAuthorizationStatus)
    func fuc_appTrackingAuthorizationStatus() -> NSNumber {
        NSNumber(value: AdjustPluginService.shared.appTrackingAuthorizationStatus())
    }

    @objc(sdkVersion:)
    func sdkVersion(_ callback: WXModuleCallback?) {
        fuc_sdkVersion(callback)
    }

    @objc(fuc_sdkVersion:)
    func fuc_sdkVersion(_ callback: WXModuleCallback?) {
        AdjustPluginService.shared.sdkVersion(callback: callback)
    }
}
