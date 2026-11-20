//
//  LogPluginService.swift
//  Tidora
//
//  Native LogModule sink for UniMP / Dockside. Always mirrors to Xcode stdout
//  so request/response traffic is visible in the terminal while debugging.
//

import Foundation

final class LogPluginService {
    static let shared = LogPluginService()

    private let fileManager = FileManager.default
    private let writeLock = NSLock()
    private lazy var logDirectory: URL = {
        let dir = fileManager.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("TidoraNativeLogs", isDirectory: true)
        try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    private init() {}

    func logConfig(_ options: [String: Any]) {
        AppLogger.info("LogPluginService config: \(options)", category: .general)
        mirrorToTerminal("config \(options)")
    }

    func writeLog(_ options: [String: Any]) {
        // Reference contract: { type: 0...4, logMessage: "..." }
        // Also accept Dockside structured network payloads and plain { message }.
        let level = intValue(options["type"]) ?? 0
        if let kind = options["kind"] as? String {
            writeNetworkLog(kind: kind, options: options, level: level)
            return
        }

        let message = stringValue(options["logMessage"])
            ?? stringValue(options["message"])
            ?? stringValue(options["log"])
            ?? ""
        guard !message.isEmpty else { return }
        appendToFile(message)
        emit(message, level: level, category: inferredCategory(for: message))
    }

    func logMessagePath() -> String {
        logDirectory.appendingPathComponent("app.log").path
    }

    func deleteLogMessage() {
        let fileURL = logDirectory.appendingPathComponent("app.log")
        try? fileManager.removeItem(at: fileURL)
    }

    func crashMessagePath() -> String {
        logDirectory.appendingPathComponent("crash").path
    }

    func deleteCrashMessage() {
        let path = crashMessagePath()
        try? fileManager.removeItem(atPath: path)
    }

    // MARK: - Network (from UniMP)

    private func writeNetworkLog(kind: String, options: [String: Any], level: Int) {
        let id = stringValue(options["id"]) ?? "mp"
        let method = (stringValue(options["method"]) ?? "GET").uppercased()
        let urlText = stringValue(options["url"]) ?? "(unknown url)"
        let bodyText = stringifyBody(options["body"] ?? options["data"])
        let headers = options["headers"] as? [String: Any] ?? options["header"] as? [String: Any]

        switch kind.lowercased() {
        case "request":
            var lines = ["➡️ [\(id)] \(method) \(urlText)"]
            if let headers, !headers.isEmpty {
                lines.append("Headers: \(redactHeaders(headers))")
            }
            if let bodyText, !bodyText.isEmpty {
                lines.append("Body: \(AppLogger.truncateForLog(bodyText))")
            }
            let message = lines.joined(separator: "\n")
            appendToFile(message)
            emit(message, level: level, category: .network)

        case "response":
            let status = intValue(options["status"]) ?? intValue(options["statusCode"]) ?? 0
            let duration = intValue(options["durationMS"]) ?? intValue(options["duration"]) ?? 0
            let arrow = (200...299).contains(status) ? "✅" : "⚠️"
            var lines = ["\(arrow) [\(id)] \(status) \(method) \(urlText) (\(duration)ms)"]
            if let bodyText, !bodyText.isEmpty {
                lines.append("Body: \(AppLogger.truncateForLog(bodyText))")
            }
            let message = lines.joined(separator: "\n")
            appendToFile(message)
            emit(message, level: (200...299).contains(status) ? 0 : 1, category: .network)

        case "failure", "error":
            let detail = stringValue(options["error"])
                ?? stringValue(options["message"])
                ?? bodyText
                ?? "request failed"
            let message = "❌ [\(id)] \(method) \(urlText)\nError: \(detail)"
            appendToFile(message)
            emit(message, level: 1, category: .network)

        default:
            let message = stringValue(options["logMessage"])
                ?? stringValue(options["message"])
                ?? "\(kind) \(method) \(urlText)"
            appendToFile(message)
            emit(message, level: level, category: .network)
        }
    }

    // MARK: - Emit

    private func emit(_ message: String, level: Int, category: AppLogCategory) {
        // Always print so Xcode / terminal shows UniMP traffic without filtering OSLog.
        mirrorToTerminal(message)
        switch level {
        case 1, 4:
            AppLogger.error(message, category: category)
        case 2, 3:
            AppLogger.debug(message, category: category)
        default:
            AppLogger.info(message, category: category)
        }
    }

    private func mirrorToTerminal(_ message: String) {
        let stamp = Self.timeFormatter.string(from: Date())
        print("[\(stamp)] [UniMP] \(message)")
    }

    private func appendToFile(_ message: String) {
        let line = "[\(ISO8601DateFormatter().string(from: Date()))] \(message)\n"
        guard let data = line.data(using: .utf8) else { return }
        let fileURL = logDirectory.appendingPathComponent("app.log")
        writeLock.lock()
        defer { writeLock.unlock() }
        if fileManager.fileExists(atPath: fileURL.path) {
            if let handle = try? FileHandle(forWritingTo: fileURL) {
                defer { try? handle.close() }
                try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
            }
        } else {
            try? data.write(to: fileURL)
        }
    }

    private func inferredCategory(for message: String) -> AppLogCategory {
        if message.contains("➡️") || message.contains("✅") || message.contains("⚠️") || message.contains("❌") {
            return .network
        }
        return .general
    }

    private func redactHeaders(_ headers: [String: Any]) -> String {
        let parts = headers.keys.sorted().map { key -> String in
            let value = String(describing: headers[key] ?? "")
            if key.lowercased() == "authorization" {
                return "\(key)=Bearer ***"
            }
            if key.lowercased() == "apikey" {
                return "\(key)=***"
            }
            return "\(key)=\(value)"
        }
        return "{\(parts.joined(separator: ", "))}"
    }

    private func stringifyBody(_ value: Any?) -> String? {
        guard let value else { return nil }
        if value is NSNull { return nil }
        if let data = value as? Data {
            return AppLogger.prettyJSONBodyForLog(data)
        }
        if let text = value as? String {
            return text
        }
        if JSONSerialization.isValidJSONObject(value),
           let data = try? JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted, .sortedKeys]),
           let text = String(data: data, encoding: .utf8) {
            return text
        }
        if let buffer = value as? [UInt8] {
            return "<\(buffer.count) bytes>"
        }
        let description = String(describing: value)
        if description.contains("ArrayBuffer") || description.contains("Data") {
            return "<binary body>"
        }
        return description
    }

    private func stringValue(_ value: Any?) -> String? {
        if let text = value as? String, !text.isEmpty { return text }
        if let number = value as? NSNumber { return number.stringValue }
        return nil
    }

    private func intValue(_ value: Any?) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        if let int = value as? Int { return int }
        if let text = value as? String, let int = Int(text) { return int }
        return nil
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter
    }()
}
