import Foundation

public extension BuglyModule {
    @objc(init:callback:)
    func `init`(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        BuglyPluginService.shared.start(options: (options as? [String: Any]) ?? [:]) { result in
            callback?(result, false)
        }
    }

    @objc func crashTest() {
        AppLogger.error("BuglyModule.crashTest invoked (no-op in placeholder)")
    }

    @objc(setUid:callback:)
    func setUid(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        BuglyPluginService.shared.setUid((options as? [String: Any]) ?? [:]) { result in
            callback?(result, false)
        }
    }

    @objc(setTag:callback:)
    func setTag(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        BuglyPluginService.shared.setTag((options as? [String: Any]) ?? [:]) { result in
            callback?(result, false)
        }
    }

    @objc(setUserData:callback:)
    func setUserData(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        BuglyPluginService.shared.setUserData((options as? [String: Any]) ?? [:]) { result in
            callback?(result, false)
        }
    }
}
