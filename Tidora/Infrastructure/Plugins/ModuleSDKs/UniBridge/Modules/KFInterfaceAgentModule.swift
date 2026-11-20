import Foundation

public extension KFInterfaceAgentModule {
    @objc(requestInterfaceAgent:callback:)
    func requestInterfaceAgent(_ options: NSDictionary?, callback: WXModuleCallback?) {
        InterfaceAgentPluginService.shared.request(options: (options as? [String: Any]) ?? [:]) { result in
            callback?(result)
        }
    }
}