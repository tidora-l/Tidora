//
//  DBPluginService.swift
//  Tidora
//
//  Serial SQLite store backing DBModule.
//

import Foundation
import SQLite3

final class DBPluginService {
    static let shared = DBPluginService()

    private var handle: OpaquePointer?
    private let worker = DispatchQueue(label: "tidora.plugin.db.serial")
    private let stateLock = NSLock()

    private init() {}

    var isOpen: Bool {
        stateLock.lock(); defer { stateLock.unlock() }
        return handle != nil
    }

    func open(file: String, done: @escaping (_ ok: Bool, _ message: String) -> Void) {
        worker.async { [weak self] in
            guard let self else {
                done(false, "service released")
                return
            }
            let result = self.connect(file)
            done(result.ok, result.message)
        }
    }

    func close(done: @escaping () -> Void) {
        worker.async { [weak self] in
            self?.disconnect()
            done()
        }
    }

    func execute(_ sql: String, done: @escaping (_ ok: Bool, _ message: String) -> Void) {
        guard !sql.isEmpty else {
            done(false, "executeSql sql is nil")
            return
        }
        guard isOpen else {
            done(false, "Try to executeSql while _db is not open!")
            return
        }
        worker.async { [weak self] in
            guard let self else {
                done(false, "service released")
                return
            }
            let result = self.runUpdate(sql)
            done(result.ok, result.message)
        }
    }

    func query(
        _ sql: String,
        done: @escaping (_ rows: [[String: Any]], _ ok: Bool, _ message: String) -> Void
    ) {
        guard isOpen else {
            done([], false, "Try to select sql while _db is not open!")
            return
        }
        guard !sql.isEmpty else {
            done([], false, "selectSql sql is nil")
            return
        }
        worker.async { [weak self] in
            guard let self else {
                done([], false, "service released")
                return
            }
            let result = self.runQuery(sql)
            done(result.rows, result.ok, result.message)
        }
    }

    /// Runs a batch on the serial DB worker so it cannot interleave with executeSql/selectSql.
    func performOnWorker(_ work: @escaping (DBPluginService) -> Void) {
        worker.async { [weak self] in
            guard let self else { return }
            work(self)
        }
    }

    // MARK: - Worker-only

    func workerUpdate(_ sql: String) -> (ok: Bool, message: String) {
        runUpdate(sql)
    }

    func workerRowExists(_ sql: String) -> Bool {
        let result = runQuery(sql)
        return result.ok && !result.rows.isEmpty
    }

    private func connect(_ file: String) -> (ok: Bool, message: String) {
        disconnect()
        let folder = (file as NSString).deletingLastPathComponent
        if !folder.isEmpty {
            do {
                try FileManager.default.createDirectory(
                    atPath: folder,
                    withIntermediateDirectories: true
                )
            } catch {
                return (false, error.localizedDescription)
            }
        }
        var db: OpaquePointer?
        let flags = SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_FULLMUTEX
        let rc = sqlite3_open_v2(file, &db, flags, nil)
        guard rc == SQLITE_OK, let db else {
            let message = db.map { String(cString: sqlite3_errmsg($0)) } ?? "unable to open database file"
            if let db { sqlite3_close(db) }
            return (false, message)
        }
        stateLock.lock()
        handle = db
        stateLock.unlock()
        return (true, "")
    }

    private func disconnect() {
        stateLock.lock()
        let db = handle
        handle = nil
        stateLock.unlock()
        if let db { sqlite3_close(db) }
    }

    private func currentHandle() -> OpaquePointer? {
        stateLock.lock(); defer { stateLock.unlock() }
        return handle
    }

    private func runUpdate(_ sql: String) -> (ok: Bool, message: String) {
        guard let db = currentHandle() else {
            return (false, "Try to executeSql while _db is not open!")
        }
        var errorMessage: UnsafeMutablePointer<CChar>?
        let rc = sqlite3_exec(db, sql, nil, nil, &errorMessage)
        if rc == SQLITE_OK {
            return (true, "")
        }
        let message = errorMessage.map { String(cString: $0) } ?? String(cString: sqlite3_errmsg(db))
        sqlite3_free(errorMessage)
        return (false, message)
    }

    private func runQuery(_ sql: String) -> (rows: [[String: Any]], ok: Bool, message: String) {
        guard let db = currentHandle() else {
            return ([], false, "Try to select sql while _db is not open!")
        }
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK else {
            let message = String(cString: sqlite3_errmsg(db))
            sqlite3_finalize(stmt)
            return ([], false, message)
        }
        defer { sqlite3_finalize(stmt) }

        var output: [[String: Any]] = []
        let width = sqlite3_column_count(stmt)
        while sqlite3_step(stmt) == SQLITE_ROW {
            var record: [String: Any] = [:]
            for col in 0..<width {
                let key = String(cString: sqlite3_column_name(stmt, col))
                record[key] = columnValue(stmt, col)
            }
            output.append(record)
        }
        return (output, true, "")
    }

    private func columnValue(_ stmt: OpaquePointer?, _ col: Int32) -> Any {
        switch sqlite3_column_type(stmt, col) {
        case SQLITE_INTEGER:
            return NSNumber(value: sqlite3_column_int64(stmt, col))
        case SQLITE_FLOAT:
            return NSNumber(value: sqlite3_column_double(stmt, col))
        case SQLITE_TEXT:
            guard let raw = sqlite3_column_text(stmt, col) else { return "" }
            return String(cString: raw)
        case SQLITE_BLOB:
            let size = Int(sqlite3_column_bytes(stmt, col))
            guard size > 0, let bytes = sqlite3_column_blob(stmt, col) else { return Data() }
            return Data(bytes: bytes, count: size)
        default:
            return NSNull()
        }
    }
}
