import Foundation

/// Old-base `HWUniNativePlugin-ToolModule`, used by the BACK_APP resource cleanup flow.
public extension KFLegacyToolModule {
    @objc(deleteFile:callback:)
    func deleteFile(_ options: NSDictionary?, callback: WXModuleCallback?) {
        ToolPluginService.shared.deleteFile(options: options, callback: callback)
    }

    @objc(abort)
    func abortApp() {
        Darwin.abort()
    }
}
