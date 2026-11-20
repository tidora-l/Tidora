import Foundation

public extension KFLogModule {
    @objc func logConfig(_ options: NSDictionary?) {
        LogPluginService.shared.logConfig((options as? [String: Any]) ?? [:])
    }

    @objc func writeLog(_ options: NSDictionary?) {
        LogPluginService.shared.writeLog((options as? [String: Any]) ?? [:])
    }

    @objc func getLogMessagePath() -> String {
        LogPluginService.shared.logMessagePath()
    }

    @objc(deleteLogMessage:)
    func deleteLogMessage(_ options: NSDictionary?) {
        LogPluginService.shared.deleteLogMessage()
    }

    @objc func getCrashMessagePath() -> String {
        LogPluginService.shared.crashMessagePath()
    }

    @objc(deleteCrashMessage:)
    func deleteCrashMessage(_ options: NSDictionary?) {
        LogPluginService.shared.deleteCrashMessage()
    }
}
