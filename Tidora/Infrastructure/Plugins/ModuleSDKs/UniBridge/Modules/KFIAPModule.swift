import Foundation

public extension KFIAPModule {
    @objc(startPurchase:callback:)
    func startPurchase(_ options: NSDictionary?, callback: WXModuleCallback?) {
        Task { @MainActor in
            IAPPluginService.shared.startPurchase(options: (options as? [String: Any]) ?? [:]) { result in
                callback?(result)
            }
        }
    }

    @objc(finishOrder:)
    func finishOrder(_ options: NSDictionary?) {
        Task { @MainActor in
            IAPPluginService.shared.finishOrder(options: (options as? [String: Any]) ?? [:])
        }
    }

    @objc(sendAllPurchase:callback:)
    func sendAllPurchase(_ options: NSDictionary?, callback: WXModuleCallback?) {
        Task { @MainActor in
            IAPPluginService.shared.sendAllPurchase { result in
                callback?(result)
            }
        }
    }

    @objc func findStorefront() -> [String: Any] {
        // Sync export; Storefront detail is filled asynchronously in a later iteration.
        ["countryCode": Locale.current.region?.identifier ?? ""]
    }
}
