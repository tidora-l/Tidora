import Foundation

public extension KFToolModule {
    @objc func deviceID() -> String {
        ToolPluginService.shared.deviceID()
    }

    @objc(getApplnfo)
    func getApplnfo() -> [String: Any] {
        ToolPluginService.shared.appInfo()
    }

    @objc func vpnConnected() -> NSNumber {
        NSNumber(value: ToolPluginService.shared.vpnConnected())
    }

    @objc func proxyOpened() -> NSNumber {
        NSNumber(value: ToolPluginService.shared.proxyOpened())
    }

    @objc func carrierInfo() -> String {
        ToolPluginService.shared.carrierInfo()
    }

    @objc func getDiskInfo() -> [String: Any] {
        ToolPluginService.shared.diskInfo()
    }

    @objc func getAgoraVersion() -> Int {
        ToolPluginService.shared.agoraVersion()
    }

    @objc func getCurrentThermalStatus() -> NSNumber {
        NSNumber(value: ToolPluginService.shared.thermalStatus())
    }

    @objc func batteryInfo() -> [String: Any] {
        ToolPluginService.shared.batteryInfo()
    }

    /// Capability probe used by plugin-lab / business (member presence + return YES).
    @objc func hasAgoraSnapshot() -> NSNumber {
        NSNumber(value: true)
    }

    /// Capability probe: overlay-view component is registered on this host.
    @objc func hasOverlayView() -> NSNumber {
        NSNumber(value: true)
    }

    /// Capability probe: current overlay host level (aligned with Sheep KFToolModule).
    @objc func overlayViewLevel() -> String {
        "v2"
    }

    @objc(getClipboardData:callback:)
    func getClipboardData(_ options: NSDictionary?, callback: WXModuleCallback?) {
        callback?(ToolPluginService.shared.clipboardData())
    }

    @objc(setKeepScreen:)
    func setKeepScreen(_ options: NSDictionary?) {
        // Business / lab: setKeepScreen({ keepScreenOn: true/false }) — same contract as uni.setKeepScreenOn.
        let enabled = boolValue(options?["keepScreenOn"], default: false)
        ToolPluginService.shared.setKeepScreen(enabled)
    }

    @objc func locationAuthorizationStatusSync() -> NSNumber {
        NSNumber(value: ToolPluginService.shared.locationAuthorizationStatusSync())
    }

    @objc(locationAuthorizationStatus:callback:)
    func locationAuthorizationStatus(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        ToolPluginService.shared.requestLocationAuthorization(callback: callback)
    }

    @objc(getCurrentLocation:callback:)
    func getCurrentLocation(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        ToolPluginService.shared.getCurrentLocation(callback: callback)
    }

    @objc(startScreenShotMonitor:callback:)
    func startScreenShotMonitor(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        ToolPluginService.shared.startScreenShotMonitor(callback: callback)
    }

    @objc func stopScreenShotMonitor() {
        ToolPluginService.shared.stopScreenShotMonitor()
    }

    /// Lab / business JS often calls stopScreenShotMonitor({}).
    @objc(stopScreenShotMonitor:)
    func stopScreenShotMonitor(_ options: NSDictionary?) {
        ToolPluginService.shared.stopScreenShotMonitor()
    }

    @objc(addScreenShield:callback:)
    func addScreenShield(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        ToolPluginService.shared.addScreenShield(options: options, callback: callback)
    }

    @objc(removeScreenShield:callback:)
    func removeScreenShield(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        ToolPluginService.shared.removeScreenShield(options: options, callback: callback)
    }

    @objc(installCrash:callback:)
    func installCrash(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        CrashCollector.shared.callback = { result in
            callback?(result, true)
        }
        CrashCollector.shared.checkShouldUploadCrashes()
    }

    @objc func deleteAllCrashFiles() {
        CrashCollector.shared.deleteAllCrashFiles()
    }

    @objc(deleteCrashFilePath:)
    func deleteCrashFilePath(_ options: NSDictionary?) {
        guard let path = options?["filePath"] as? String else { return }
        CrashCollector.shared.deleteCrashFile(atPath: path)
    }

    @objc(uniSnapshot:)
    func uniSnapshot(_ options: NSDictionary?) {
        CrashCollector.shared.saveUniInfo(options)
    }

    @objc(installAppListener:callback:)
    func installAppListener(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        AppLifecycleListener.shared.callback = { event in
            callback?(["type": event.rawValue], true)
        }
    }

    @objc func uniMpOnHide() {
        AppLifecycleListener.shared.onHide()
    }

    @objc(imageCached:)
    func imageCached(_ options: NSDictionary?) -> NSNumber {
        guard let url = options?["url"] as? String else { return NSNumber(value: false) }
        return NSNumber(value: ToolPluginService.shared.imageCached(url: url))
    }

    @objc(imageCacheByUrl:)
    func imageCacheByUrl(_ options: NSDictionary?) {
        guard let url = options?["url"] as? String else { return }
        ToolPluginService.shared.imageCacheByUrl(url: url)
    }

    @objc(deleteFile:callback:)
    func deleteFile(_ options: NSDictionary?, callback: WXModuleCallback?) {
        ToolPluginService.shared.deleteFile(options: options, callback: callback)
    }

    @objc(detectPersonPresence:callback:)
    func detectPersonPresence(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        guard let options else {
            callback?(PersonPresenceScanner.packet(present: false, score: 0, tag: "none", note: "invalid options"), false)
            return
        }
        let filePath = options["filePath"] as? String ?? ""
        let confidence = floatValue(options["threshold"]) ?? PersonPresenceScanner.defaultConfidence
        let coverage = floatValue(options["segmentRatio"]) ?? PersonPresenceScanner.defaultCoverage
        DispatchQueue.global(qos: .userInitiated).async {
            let result = PersonPresenceScanner.evaluate(path: filePath, confidence: confidence, coverageCut: coverage)
            DispatchQueue.main.async {
                callback?(result, false)
            }
        }
    }

    private func floatValue(_ value: Any?) -> Float? {
        if let number = value as? NSNumber { return number.floatValue }
        if let string = value as? String { return (string as NSString).floatValue }
        return nil
    }

    private func boolValue(_ value: Any?, default defaultValue: Bool) -> Bool {
        if let bool = value as? Bool { return bool }
        if let number = value as? NSNumber { return number.boolValue }
        if let string = value as? String { return (string as NSString).boolValue }
        return defaultValue
    }
}
