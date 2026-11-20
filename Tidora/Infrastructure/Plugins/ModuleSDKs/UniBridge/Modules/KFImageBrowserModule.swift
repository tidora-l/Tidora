import Foundation

public extension KFImageBrowserModule {
    @objc(openBrowser:callback:)
    func openBrowser(_ options: Any?, callback: WXModuleKeepAliveCallback?) {
        Task { @MainActor in
            ImageBrowserPluginService.shared.openBrowser(options: options, callback: callback)
        }
    }

    @objc(fuc_hide)
    func fuc_hide() {
        Task { @MainActor in
            ImageBrowserPluginService.shared.hide()
        }
    }

    @objc func hide() {
        fuc_hide()
    }

    @objc(getVideoCover:callback:)
    func getVideoCover(_ options: Any?, callback: WXModuleKeepAliveCallback?) {
        Task { @MainActor in
            ImageBrowserPluginService.shared.videoCover(options: options, callback: callback)
        }
    }
}
