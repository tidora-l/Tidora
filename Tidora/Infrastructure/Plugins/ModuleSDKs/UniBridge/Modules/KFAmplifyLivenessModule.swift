import Foundation

public extension KFAmplifyLivenessModule {
    @objc(showAmplifyLivenessFace:callback:)
    func showAmplifyLivenessFace(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        Task { @MainActor in
            AmplifyLivenessPluginService.shared.showAmplifyLiveness(
                options: (options as? [String: Any]) ?? [:],
                callback: callback
            )
        }
    }
}
