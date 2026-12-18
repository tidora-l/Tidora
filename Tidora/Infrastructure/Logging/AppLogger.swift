import Foundation
import OSLog

enum AppLogCategory: String {
    case general
    case network
    case sync
    case auth
    case storage
    case ui
}

nonisolated enum AppLogger {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.tidora.app"

    private static let generalLogger = Logger(subsystem: subsystem, category: AppLogCategory.general.rawValue)
    private static let networkLogger = Logger(subsystem: subsystem, category: AppLogCategory.network.rawValue)
    private static let syncLogger = Logger(subsystem: subsystem, category: AppLogCategory.sync.rawValue)
    private static let authLogger = Logger(subsystem: subsystem, category: AppLogCategory.auth.rawValue)
    private static let storageLogger = Logger(subsystem: subsystem, category: AppLogCategory.storage.rawValue)
    private static let uiLogger = Logger(subsystem: subsystem, category: AppLogCategory.ui.rawValue)

    /// When true, also mirrors logs to stdout so they show clearly in Xcode console.
    nonisolated(unsafe) static var mirrorsToConsole: Bool = {
        #if DEBUG
        true
        #else
        false
        #endif
    }()

    /// Truncate oversized payloads in network logs.
    static let maxBodyLogCharacters = 4_000

    static func debug(_ message: String, category: AppLogCategory = .general) {
        write(level: .debug, category: category, message: message)
    }

    static func info(_ message: String, category: AppLogCategory = .general) {
        write(level: .info, category: category, message: message)
    }

    static func error(_ message: String, category: AppLogCategory = .general) {
        write(level: .error, category: category, message: message)
    }

    // MARK: - Network helpers

    static func networkRequest(
        id: String,
        method: String,
        url: URL,
        headers: [String: String],
        body: Data?
    ) {
        var lines: [String] = [
            "➡️ [\(id)] \(method) \(url.absoluteString)",
        ]
        if !headers.isEmpty {
            lines.append("Headers: \(redactedHeaders(headers))")
        }
        if let body, !body.isEmpty {
            lines.append("Body: \(prettyJSONBody(body))")
        }
        info(lines.joined(separator: "\n"), category: .network)
    }

    static func networkResponse(
        id: String,
        method: String,
        url: URL,
        statusCode: Int,
        durationMS: Int,
        body: Data?
    ) {
        let arrow = (200...299).contains(statusCode) ? "✅" : "⚠️"
        var lines: [String] = [
            "\(arrow) [\(id)] \(statusCode) \(method) \(url.absoluteString) (\(durationMS)ms)",
        ]
        if let body, !body.isEmpty {
            lines.append("Body: \(prettyJSONBody(body))")
        }
        if (200...299).contains(statusCode) {
            info(lines.joined(separator: "\n"), category: .network)
        } else {
            error(lines.joined(separator: "\n"), category: .network)
        }
    }

    static func networkFailure(
        id: String,
        method: String,
        url: URL?,
        error: Error
    ) {
        let target = url?.absoluteString ?? "(unknown url)"
        self.error(
            "❌ [\(id)] \(method) \(target)\nError: \(String(describing: error))",
            category: .network
        )
    }

    // MARK: - Private

    private enum Level {
        case debug
        case info
        case error
    }

    private static func logger(for category: AppLogCategory) -> Logger {
        switch category {
        case .general: return generalLogger
        case .network: return networkLogger
        case .sync: return syncLogger
        case .auth: return authLogger
        case .storage: return storageLogger
        case .ui: return uiLogger
        }
    }

    private static func write(level: Level, category: AppLogCategory, message: String) {
        let osLogger = logger(for: category)
        switch level {
        case .debug:
            osLogger.debug("\(message, privacy: .public)")
        case .info:
            osLogger.info("\(message, privacy: .public)")
        case .error:
            osLogger.error("\(message, privacy: .public)")
        }

        guard mirrorsToConsole else { return }
        let stamp = timestamp()
        let tag = category.rawValue.uppercased()
        let prefix: String
        switch level {
        case .debug: prefix = "DEBUG"
        case .info: prefix = "INFO"
        case .error: prefix = "ERROR"
        }
        print("[\(stamp)] [\(prefix)] [\(tag)] \(message)")
    }

    private static func timestamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "HH:mm:ss.SSS"
        return formatter.string(from: Date())
    }

    private static func redactedHeaders(_ headers: [String: String]) -> String {
        let sanitized = headers.map { key, value -> String in
            if key.lowercased() == "authorization" {
                return "\(key)=Bearer ***"
            }
            return "\(key)=\(value)"
        }
        .sorted()
        .joined(separator: ", ")
        return "{\(sanitized)}"
    }

    private static func prettyJSONBody(_ data: Data) -> String {
        prettyJSONBodyForLog(data)
    }

    /// Formats JSON request/response bodies for debug logging.
    static func prettyJSONBodyForLog(_ data: Data) -> String {
        if let object = try? JSONSerialization.jsonObject(with: data),
           let pretty = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]),
           let text = String(data: pretty, encoding: .utf8) {
            return truncateForLog(text)
        }
        if let text = String(data: data, encoding: .utf8) {
            return truncateForLog(text)
        }
        return "<\(data.count) bytes>"
    }

    static func truncateForLog(_ text: String) -> String {
        guard text.count > maxBodyLogCharacters else { return text }
        let index = text.index(text.startIndex, offsetBy: maxBodyLogCharacters)
        return String(text[..<index]) + "…(truncated)"
    }
}
