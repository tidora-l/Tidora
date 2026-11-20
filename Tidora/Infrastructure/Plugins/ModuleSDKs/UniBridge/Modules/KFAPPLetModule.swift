import Foundation

public extension KFAPPLetModule {
    @objc func bundleId() -> String {
        AppletPluginService.shared.bundleId()
    }

    @objc func getDeviceModel() -> String {
        AppletPluginService.shared.getDeviceModel()
    }

    @objc func deviceModel() -> String {
        AppletPluginService.shared.deviceModel()
    }

    @objc func uniBasePlatform() -> NSNumber {
        NSNumber(value: AppletPluginService.shared.uniBasePlatform())
    }

    @objc(SDKVer)
    func SDKVer() -> String {
        AppletPluginService.shared.sdkVersion()
    }

    @objc func getCustomerInfo() -> [String: Any] {
        AppletPluginService.shared.getCustomerInfo()
    }

    @objc(isInstall:)
    func isInstall(_ options: NSDictionary?) -> NSNumber {
        NSNumber(value: AppletPluginService.shared.isInstall(options: options as? [String: Any]))
    }

    @objc(open:callback:)
    func open(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        fuc_applet_open(options, callback: callback)
    }

    @objc(fuc_applet_open:callback:)
    func fuc_applet_open(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        AppletPluginService.shared.open(options: options as? [String: Any], callback: callback)
    }

    @objc(openNewApplet:callback:)
    func openNewApplet(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        AppletPluginService.shared.openNewApplet(options: options as? [String: Any], callback: callback)
    }

    @objc func close() {
        fuc_applet_close()
    }

    @objc(fuc_applet_close)
    func fuc_applet_close() {
        AppletPluginService.shared.close()
    }

    @objc(fuc_openKFApp:)
    func fuc_openKFApp(_ options: NSDictionary?) {
        AppletPluginService.shared.openKFApp(options: options as? [String: Any])
    }

    @objc(getCustomerData:)
    func getCustomerData(_ options: NSDictionary?) -> [String: Any]? {
        AppletPluginService.shared.getCustomerData(options: options as? [String: Any])
    }

    @objc(putPackageData:)
    func putPackageData(_ options: NSDictionary?) -> NSNumber {
        NSNumber(value: AppletPluginService.shared.putPackageData(options: options as? [String: Any]))
    }

    @objc(setDefaultApplet:)
    func setDefaultApplet(_ options: NSDictionary?) {
        AppletPluginService.shared.setDefaultApplet(options: options as? [String: Any])
    }

    @objc func getCustomerExtra() -> [String: Any]? {
        AppletPluginService.shared.getCustomerExtra()
    }

    @objc(setCustomerExtra:)
    func setCustomerExtra(_ options: NSDictionary?) {
        AppletPluginService.shared.setCustomerExtra(options as? [String: Any])
    }

    @objc(setAppletInfo:)
    func setAppletInfo(_ options: NSDictionary?) {
        AppletPluginService.shared.setAppletInfo(options: options as? [String: Any])
    }

    @objc(setUid:)
    func setUid(_ options: NSDictionary?) {
        AppletPluginService.shared.setUid(options: options as? [String: Any])
    }
}
