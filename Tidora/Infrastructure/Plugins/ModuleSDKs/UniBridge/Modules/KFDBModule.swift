import Foundation

public extension KFDBModule {
    @objc(open:callback:)
    func open(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        fuc_open(options, callback: callback)
    }

    @objc(fuc_open:callback:)
    func fuc_open(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        guard let args = options as? [String: Any],
              let dbName = args["name"] as? String, !dbName.isEmpty,
              let folder = args["fullPath"] as? String, !folder.isEmpty else {
            Self.deliver(callback, ["status": NSNumber(value: 0)])
            return
        }
        let file = (Self.resolveFolder(folder) as NSString)
            .appendingPathComponent("\(dbName).db")
        DBPluginService.shared.open(file: file) { ok, _ in
            Self.deliver(callback, ["status": NSNumber(value: ok ? 1 : 0)])
        }
    }

    @objc(isOpen:)
    func isOpen(_ options: NSDictionary?) -> Bool {
        fuc_isOpen(options)
    }

    @objc(fuc_isOpen:)
    func fuc_isOpen(_ options: NSDictionary?) -> Bool {
        DBPluginService.shared.isOpen
    }

    @objc(close:callback:)
    func close(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        fuc_close(options, callback: callback)
    }

    @objc(fuc_close:callback:)
    func fuc_close(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        DBPluginService.shared.close {
            Self.deliver(callback, ["status": NSNumber(value: 1)])
        }
    }

    @objc(selectSql:callback:)
    func selectSql(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        guard let args = options as? [String: Any] else {
            Self.deliver(callback, [
                "status": NSNumber(value: 0),
                "rows": [],
                "message": "invalid params"
            ])
            return
        }
        guard let sql = args["sql"] as? String, !sql.isEmpty else {
            Self.deliver(callback, [
                "status": NSNumber(value: 0),
                "rows": [],
                "message": "invalid sql"
            ])
            return
        }
        DBPluginService.shared.query(sql) { rows, ok, message in
            if ok {
                Self.deliver(callback, [
                    "status": NSNumber(value: 1),
                    "rows": rows,
                    "message": ""
                ])
            } else {
                Self.deliver(callback, [
                    "status": NSNumber(value: 0),
                    "rows": [],
                    "message": message.isEmpty ? "select failed" : message
                ])
            }
        }
    }

    @objc(executeSql:callback:)
    func executeSql(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        guard let args = options as? [String: Any] else {
            Self.deliver(callback, [
                "status": NSNumber(value: 0),
                "message": "invalid params"
            ])
            return
        }
        guard let sql = args["sql"] as? String, !sql.isEmpty else {
            Self.deliver(callback, [
                "status": NSNumber(value: 0),
                "message": "invalid sql"
            ])
            return
        }
        DBPluginService.shared.execute(sql) { ok, message in
            if ok {
                Self.deliver(callback, [
                    "status": NSNumber(value: 1),
                    "message": ""
                ])
            } else {
                Self.deliver(callback, [
                    "status": NSNumber(value: 0),
                    "message": message.isEmpty ? "execute failed" : message
                ])
            }
        }
    }

    private static func deliver(_ callback: WXModuleKeepAliveCallback?, _ payload: [String: Any]) {
        guard let callback else { return }
        let body = payload as NSDictionary
        if Thread.isMainThread {
            callback(body, false)
        } else {
            DispatchQueue.main.async {
                callback(body, false)
            }
        }
    }

    private static func resolveFolder(_ raw: String) -> String {
        if raw.hasPrefix("file://"), let url = URL(string: raw), url.isFileURL {
            return url.path
        }
        return raw
    }
}
