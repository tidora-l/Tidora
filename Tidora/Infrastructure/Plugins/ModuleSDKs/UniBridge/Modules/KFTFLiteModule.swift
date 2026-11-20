import Foundation

public extension KFTFLiteModule {
    @objc(getNSFWScore:callback:)
    func getNSFWScore(_ options: Any?, callback: WXModuleKeepAliveCallback?) {
        guard let options = options as? NSDictionary else {
            callback?(["success": false, "nsfwScore": 0, "sfwScore": 0], false)
            return
        }
        let path = options["filePath"] as? String
        Task { @MainActor in
            MLPluginService.shared.nsfwScore(filePath: path) { result in
                callback?(result, false)
            }
        }
    }

    @objc(faceDetector:callback:)
    func faceDetector(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        let path = (options?["filePath"] as? String) ?? ""
        Task { @MainActor in
            MLPluginService.shared.faceDetector(filePath: path) { count in
                callback?(count, false)
            }
        }
    }

    @objc(showFaceVideoView:callback:)
    func showFaceVideoView(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        let keepAlive = !(((options?["is_finally_upload"] as? NSNumber)?.boolValue) ?? false)
        Task { @MainActor in
            MLPluginService.shared.showFaceVideoView(
                options: (options as? [String: Any]) ?? [:],
                keepAlive: keepAlive,
                callback: callback
            )
        }
    }

    @objc func dismissFaceVideoView() {
        Task { @MainActor in
            MLPluginService.shared.dismissFaceVideoView()
        }
    }
}
