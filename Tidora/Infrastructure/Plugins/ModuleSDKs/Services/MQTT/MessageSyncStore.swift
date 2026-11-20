//
//  MessageSyncStore.swift
//  Tidora
//
//  Swift port of the KFDBManager chat sync paths (fc_syncMsg / fc_syncMsgCh /
//  fc_syncClubMembers / fc_syncClubInfo). Runs on the DBModule worker against the
//  database the WGT opened via DBModule.open.
//

import Foundation

final class MessageSyncStore {
    typealias Completion = (_ success: Bool, _ messages: [String]) -> Void

    /// Ch variant writes appid / msg_status into the index and user tables.
    enum Variant {
        case standard
        case ch
    }

    static let shared = MessageSyncStore()

    private let db = DBPluginService.shared

    private init() {}

    func syncMessages(_ list: [[String: Any]], incomingCoins: [[String: Any]]?, tables: [String: Any], variant: Variant, completion: @escaping Completion) {
        db.performOnWorker { db in
            let context = Context(db: db, tables: tables)
            var success = context.handleSyncMessages(list, variant: variant)
            if variant == .standard, let incomingCoins {
                success = context.handleIncomingCoins(incomingCoins) && success
            }
            let errors = context.errors
            DispatchQueue.main.async {
                completion(success, success ? [] : errors)
            }
        }
    }

    func syncClubInfo(_ info: [String: Any]) {
        db.performOnWorker { db in
            let context = Context(db: db, tables: [:])
            if !context.upsertClubInfo(info) {
                AppLogger.error("MessageSyncStore update club info error", category: .storage)
            }
        }
    }

    func syncClubMembers(_ list: [[String: Any]], clubId: Int, syncType: Int, completion: @escaping Completion) {
        db.performOnWorker { db in
            let context = Context(db: db, tables: [:])
            let success = context.handleSyncMembers(list, clubId: clubId, syncType: syncType)
            let errors = context.errors
            DispatchQueue.main.async {
                completion(success, success ? [] : errors)
            }
        }
    }
}

private final class Context {
    let db: DBPluginService
    let tables: [String: Any]
    var errors: [String] = []

    init(db: DBPluginService, tables: [String: Any]) {
        self.db = db
        self.tables = tables
    }

    // MARK: - Messages

    func handleSyncMessages(_ list: [[String: Any]], variant: MessageSyncStore.Variant) -> Bool {
        var success = true
        for object in list {
            let chatId = int(object["chat_id"])
            let chatType = int(object["chat_type"])
            let unread = int(object["unread"])
            let remark = object["remark"].map { "\($0)" } ?? ""

            let tableId = tableID(chatId: chatId, chatType: chatType)
            guard ensureMessageTable(tableId) else { continue }

            if let users = object["user_infos"] as? [String: Any] {
                for (key, value) in users {
                    guard let user = value as? [String: Any] else { continue }
                    _ = upsertUser(user, key: key, variant: variant)
                }
            }

            var clubInfo: [String: Any]?
            if let info = object["club_info"] as? [String: Any] {
                clubInfo = info
                _ = upsertClubInfo(info)
            }

            var indexCTime = 0
            var indexObject: [String: Any] = [:]
            for message in object["list"] as? [[String: Any]] ?? [] {
                let inserted: Bool
                switch variant {
                case .standard:
                    inserted = insertMessage(chatId: chatId, chatType: chatType, message: message, remark: remark)
                case .ch:
                    inserted = insertMessage(chatId: chatId, chatType: chatType, message: message, remark: message["remark"].map { "\($0)" } ?? "")
                }
                if !inserted {
                    success = false
                } else {
                    let cTime = Int(int64(message["mtime"]) / 1000)
                    if cTime > indexCTime {
                        indexCTime = cTime
                        indexObject = message
                    }
                }
            }

            guard indexCTime > 0 else { continue }
            var indexInfo = indexObject
            if indexObject["chat_id"] == nil { indexInfo["chat_id"] = chatId }
            if indexObject["chat_type"] == nil { indexInfo["chat_type"] = chatType }
            if let clubInfo {
                for key in ["msg_notice", "is_top", "has_at"] {
                    if let value = clubInfo[key] { indexInfo[key] = "\(value)" }
                }
                indexObject = indexInfo
            }
            let indexed: Bool
            switch variant {
            case .standard:
                indexed = upsertMessageIndex(indexObject, unread: unread, cTime: indexCTime, remark: remark)
            case .ch:
                indexed = upsertMessageIndexCh(indexObject, unread: unread, cTime: indexCTime)
            }
            if !indexed { success = false }
        }
        return success
    }

    func handleIncomingCoins(_ list: [[String: Any]]) -> Bool {
        let table = tableName("msgIndex", fallback: "tb_msg_index")
        var success = true
        for object in list {
            let sql = "UPDATE \(table) SET msg_content = '\(safeString(object["msg_content"]))' WHERE chat_id = \(int(object["chat_id"])) AND chat_type = 1"
            if !run(sql) { success = false }
        }
        return success
    }

    private func upsertMessageIndex(_ object: [String: Any], unread: Int, cTime: Int, remark: String) -> Bool {
        let table = tableName("msgIndex", fallback: "tb_msg_index")
        let chatId = int(object["chat_id"])
        let chatType = int(object["chat_type"])
        let sendUid = int(object["send_uid"])
        let msgType = int(object["msg_type"])
        let msgNotice = object["msg_notice"] != nil ? int(object["msg_notice"]) : 1
        let isTop = object["is_top"] != nil ? int(object["is_top"]) : 0
        let hasAt = object["has_at"] != nil ? int(object["has_at"]) : 0
        let content = safeString(object["msg_content"])
        let mtime = int64(object["mtime"])

        let exists = db.workerRowExists("SELECT * FROM \(table) WHERE chat_id = \(chatId) AND chat_type = \(chatType) LIMIT 1")
        if !exists {
            return run("INSERT INTO \(table) (chat_id,chat_type,send_uid,msg_type,msg_content,mtime,ctime,unread,msg_notice,is_top,has_at,remark) values (\(chatId),\(chatType),\(sendUid),\(msgType),'\(content)',\(mtime),'\(cTime)',\(unread),\(msgNotice),\(isTop),\(hasAt),'\(remark)')")
        }
        let remarkSet = remark.isEmpty ? "" : ", remark = '\(remark)'"
        return run("UPDATE \(table) SET send_uid = \(sendUid), msg_type = \(msgType), msg_content = '\(content)', mtime = \(mtime), ctime = \(cTime), unread = unread + \(unread), msg_notice = \(msgNotice), is_top = \(isTop), has_at = \(hasAt)\(remarkSet) WHERE chat_id = \(chatId) AND chat_type = \(chatType)")
    }

    private func upsertMessageIndexCh(_ object: [String: Any], unread: Int, cTime: Int) -> Bool {
        let table = tableName("msgIndex", fallback: "tb_msg_index")
        let chatId = int(object["chat_id"])
        let chatType = int(object["chat_type"])
        let sendUid = int(object["send_uid"])
        let msgType = int(object["msg_type"])
        let msgNotice = object["msg_notice"] != nil ? int(object["msg_notice"]) : 1
        let isTop = object["is_top"] != nil ? int(object["is_top"]) : 0
        let hasAt = object["has_at"] != nil ? int(object["has_at"]) : 0
        let appid = object["appid"] != nil ? int(object["appid"]) : 1
        let msgStatus = object["msg_status"] != nil ? int(object["msg_status"]) : 0
        let content = safeString(object["msg_content"])
        let mtime = int64(object["mtime"])

        let exists = db.workerRowExists("SELECT * FROM \(table) WHERE chat_id = \(chatId) AND chat_type = \(chatType) LIMIT 1")
        if !exists {
            return run("INSERT INTO \(table) (chat_id,chat_type,send_uid,msg_type,msg_content,mtime,ctime,unread,msg_notice,is_top,has_at,appid,msg_status) values (\(chatId),\(chatType),\(sendUid),\(msgType),'\(content)',\(mtime),'\(cTime)',\(unread),\(msgNotice),\(isTop),\(hasAt),\(appid),\(msgStatus))")
        }
        return run("UPDATE \(table) SET send_uid = \(sendUid), msg_type = \(msgType), msg_content = '\(content)', mtime = \(mtime), ctime = \(cTime), unread = unread + \(unread), msg_notice = \(msgNotice), is_top = \(isTop), has_at = \(hasAt), appid = \(appid), msg_status = \(msgStatus) WHERE chat_id = \(chatId) AND chat_type = \(chatType)")
    }

    private func ensureMessageTable(_ tableId: Int) -> Bool {
        let prefix = tableName("msg", fallback: "tb_msg_")
        let table = "\(prefix)\(tableId)"
        return run("CREATE TABLE IF NOT EXISTS \(table) (id INTEGER PRIMARY KEY AUTOINCREMENT, chat_id INTEGER, chat_type INTEGER, send_uid INTEGER, mtime INTEGER, ctime INTEGER, msg_type INTEGER, msg_content varchar(500), msg_status INTEGER, m_type INTEGER, remark varchar(500))")
            && run("CREATE index IF NOT EXISTS idx_ctime on \(table)(ctime, m_type)")
            && run("CREATE index IF NOT EXISTS idx_mtime on \(table)(mtime)")
    }

    private func insertMessage(chatId: Int, chatType: Int, message: [String: Any], remark: String) -> Bool {
        let prefix = tableName("msg", fallback: "tb_msg_")
        let mtime = int64(message["mtime"])
        let sendUid = int(message["send_uid"])
        if mtime == 0 || sendUid == 0 { return true }

        let table = "\(prefix)\(tableID(chatId: chatId, chatType: chatType))"
        if db.workerRowExists("SELECT id FROM \(table) WHERE mtime = \(mtime) LIMIT 1") {
            return true
        }
        let mType = message["m_type"] != nil ? int(message["m_type"]) : 0
        let ctime = mtime / 1000
        return run("INSERT INTO \(table) (chat_id, chat_type,send_uid,mtime,ctime,msg_type,msg_content,msg_status,m_type, remark) VALUES (\(chatId),\(chatType), \(sendUid),\(mtime),\(ctime),\(int(message["msg_type"])),'\(safeString(message["msg_content"]))',0,\(mType),'\(remark)')")
    }

    // MARK: - Users / clubs

    private func upsertUser(_ user: [String: Any], key: String, variant: MessageSyncStore.Variant) -> Bool {
        let table = tableName("user", fallback: "tb_user")
        let exists = db.workerRowExists("SELECT uid FROM \(table) WHERE uid = \(key) LIMIT 1")
        let uid = int(user["uid"])
        let nickname = safeString(user["nickname"])
        let avatar = raw(user["avatar"])
        let sex = int(user["sex"])
        let isAuth = int(user["is_auth"])
        let level = int(user["level"])
        let birthday = raw(user["birthday"])
        let isVip = int(user["is_vip"])
        let hideVip = int(user["hide_vip"])
        let hideLevel = int(user["hide_level"])
        let hideProfile = int(user["hide_profile"])

        switch variant {
        case .standard:
            let authStatus = int(user["auth_status"])
            let countryCode = raw(user["country_code"])
            let countryFlag = raw(user["country_flag"])
            let language = raw(user["language"])
            if !exists {
                return run("INSERT INTO \(table) (uid, nickname, avatar, sex, is_auth, auth_status,level, birthday, is_vip, country_code, country_flag, language, hide_vip, hide_level, hide_profile) VALUES (\(uid), '\(nickname)', '\(avatar)', \(sex), \(isAuth), \(authStatus), \(level), '\(birthday)', \(isVip), '\(countryCode)', '\(countryFlag)', '\(language)', \(hideVip), \(hideLevel), \(hideProfile))")
            }
            return run("UPDATE \(table) SET nickname = '\(nickname)', avatar = '\(avatar)', sex = \(sex), is_auth = \(isAuth), auth_status = \(authStatus),level = \(level), birthday = '\(birthday)', is_vip = \(isVip), country_code = '\(countryCode)', country_flag = '\(countryFlag)', language = '\(language)', hide_vip = \(hideVip), hide_level = \(hideLevel), hide_profile = \(hideProfile) WHERE uid = \(uid) ")
        case .ch:
            let countryCode = safeString(user["country_code"])
            let countryFlag = safeString(user["country_flag"])
            let language = safeString(user["language"])
            let appid = user["appid"] != nil ? int(user["appid"]) : 1
            if !exists {
                return run("INSERT INTO \(table) (uid, nickname, avatar, sex, is_auth, level, birthday, is_vip, country_code, country_flag, language, hide_vip, hide_level, hide_profile, appid) VALUES (\(uid), '\(nickname)', '\(avatar)', \(sex), \(isAuth), \(level), '\(birthday)', \(isVip), '\(countryCode)', '\(countryFlag)', '\(language)', \(hideVip), \(hideLevel), \(hideProfile), \(appid))")
            }
            return run("UPDATE \(table) SET nickname = '\(nickname)', avatar = '\(avatar)', sex = \(sex), is_auth = \(isAuth), level = \(level), birthday = '\(birthday)', is_vip = \(isVip), country_code = '\(countryCode)', country_flag = '\(countryFlag)', language = '\(language)', hide_vip = \(hideVip), hide_level = \(hideLevel), hide_profile = \(hideProfile), appid = \(appid) WHERE uid = \(uid) ")
        }
    }

    func upsertClubInfo(_ info: [String: Any]) -> Bool {
        let table = tableName("club", fallback: "tb_club")
        guard let clubIdValue = info["club_id"] else { return false }
        let clubId = "\(clubIdValue)"
        let clubName = safeString(info["club_name"].map { "\($0)" })
        let clubLogo = info["club_logo"].map { "\($0)" } ?? ""
        let activeCount = int(info["active_count"])
        let membersNum = int(info["members_num"])
        let maleNum = int(info["male_num"])
        let femaleNum = int(info["female_num"])
        let isTop = int(info["is_top"])
        let msgNotice = int(info["msg_notice"])
        let clubUid = int(info["club_uid"])

        if db.workerRowExists("SELECT club_id FROM \(table) WHERE club_id = \(clubId) LIMIT 1") {
            return run("UPDATE \(table) SET club_name = '\(clubName)', club_logo = '\(clubLogo)', active_count = \(activeCount), members_num = \(membersNum), male_num = \(maleNum), female_num = \(femaleNum), is_top = \(isTop), msg_notice = \(msgNotice), club_uid = \(clubUid) WHERE club_id = \(clubId)")
        }
        return run("INSERT INTO \(table)  (club_id,club_name,club_logo,is_top,msg_notice,active_count,members_num,male_num,female_num,club_uid) VALUES (\(clubId),'\(clubName)','\(clubLogo)',\(isTop),\(msgNotice),\(activeCount),\(membersNum),\(maleNum),\(femaleNum),\(clubUid))")
    }

    func handleSyncMembers(_ list: [[String: Any]], clubId: Int, syncType: Int) -> Bool {
        let table = tableName("clubMember", fallback: "tb_club_member")
        var success = true
        for member in list {
            let uid = int(member["uid"])
            if syncType == 2 {
                if !run("DELETE FROM \(table) WHERE club_id = \(clubId) AND uid = \(uid)") { success = false }
                continue
            }
            let sex = int(member["sex"])
            let isAuth = int(member["is_auth"])
            let memberType = int(member["member_type"])
            let isMute = int(member["is_mute"])
            let joinType = int(member["join_type"])
            let joinTime = int(member["join_time"])
            let activeTime = int(member["active_time"])
            let sql: String
            if db.workerRowExists("SELECT club_id FROM \(table) WHERE club_id = \(clubId) AND uid = \(uid)  LIMIT 1") {
                sql = "UPDATE \(table) SET sex = \(sex), is_auth = \(isAuth), member_type = \(memberType), is_mute = \(isMute), join_type = \(joinType), join_time = \(joinTime), active_time = \(activeTime)  WHERE club_id = \(clubId) AND uid = \(uid)"
            } else {
                sql = "INSERT INTO \(table)  (club_id, uid, sex, is_auth, member_type, is_mute, join_type, join_time, active_time, remark) VALUES (\(clubId),\(uid),\(sex),\(isAuth),\(memberType),\(isMute),\(joinType),\(joinTime),\(activeTime),'')"
            }
            if !run(sql) { success = false }
        }
        return success
    }

    // MARK: - Helpers

    private func run(_ sql: String) -> Bool {
        let result = db.workerUpdate(sql)
        if !result.ok {
            errors.append(result.message.isEmpty ? sql : result.message)
        }
        return result.ok
    }

    private func tableName(_ key: String, fallback: String) -> String {
        guard let name = tables[key] as? String, !name.isEmpty else { return fallback }
        return name
    }

    private func tableID(chatId: Int, chatType: Int) -> Int {
        if chatType == 2 || chatId == 10_000_000 {
            return chatId
        }
        return chatId % 10
    }

    /// Single quotes are swapped for U+FF07 so values can be inlined into SQL literals.
    private func safeString(_ value: Any?) -> String {
        guard let string = value as? String else { return "" }
        return string.replacingOccurrences(of: "'", with: "\u{FF07}")
    }

    private func raw(_ value: Any?) -> String {
        guard let value, !(value is NSNull) else { return "(null)" }
        return "\(value)"
    }

    private func int(_ value: Any?) -> Int {
        if let number = value as? NSNumber { return number.intValue }
        if let string = value as? String { return (string as NSString).integerValue }
        return 0
    }

    private func int64(_ value: Any?) -> Int64 {
        if let number = value as? NSNumber { return number.int64Value }
        if let string = value as? String { return (string as NSString).longLongValue }
        return 0
    }
}
