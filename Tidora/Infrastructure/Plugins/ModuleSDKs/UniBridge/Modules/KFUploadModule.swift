import Foundation

public extension KFUploadModule {
    @objc(singleUpOss:callback:)
    func singleUpOss(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        UploadPluginService.shared.singleUpOss(options: (options as? [String: Any]) ?? [:]) { result in
            callback?(result as NSDictionary, false)
        }
    }

    @objc(singleUpS3:callback:)
    func singleUpS3(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        UploadPluginService.shared.singleUpS3(options: (options as? [String: Any]) ?? [:]) { result in
            callback?(result as NSDictionary, false)
        }
    }

    @objc(uploadList:callback:)
    func uploadList(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        UploadPluginService.shared.uploadList(options: (options as? [String: Any]) ?? [:]) { result in
            callback?(result as NSDictionary, false)
        }
    }
}
