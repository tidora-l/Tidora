//
//  AppletRoutingService.swift
//  Tidora
//
//  Package routing query (POST /v1/go/info). Returns `data.detail` only when the backend
//  issues a switch instruction; every other outcome returns nil so callers keep their normal flow.
//

import CryptoKit
import Foundation

enum AppletRoutingService {
    /// Console filter tag for package-routing traffic.
    private static let logTag = "[ROUTING]"
    private static let timeout: TimeInterval = 6
    private static let switchRouteType = 2
    private static let installIDKey = "RoutingInstallID"

    static func fetchSwitchDetail(keyword: String) async -> [String: Any]? {
        let requestID = String(UUID().uuidString.prefix(8))
        guard let url = URL(string: NativePluginConfig.routingEndpoint),
              let key = symmetricKey() else {
            AppLogger.error("\(logTag) [\(requestID)] endpoint or AES key is not configured")
            return nil
        }

        let typeValue = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        let secret = installID()
        let plain: [String: Any] = [
            "type": typeValue,
            "secret": secret,
        ]
        let userAgent = AppletInitUtil.userAgent()

        guard let body = try? encryptEnvelope(plain, key: key) else {
            AppLogger.error("\(logTag) [\(requestID)] request encryption failed")
            return nil
        }

        AppLogger.info(
            """
            \(logTag) [\(requestID)] ➡️ POST \(url.absoluteString)
            type=\(typeValue)
            ua=\(userAgent)
            secret=\(secret)
            """,
            category: .network
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(userAgent, forHTTPHeaderField: "ua")

        let started = Date()
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let durationMS = Int(Date().timeIntervalSince(started) * 1000)
            guard status == 200 else {
                AppLogger.error("\(logTag) [\(requestID)] ⚠️ HTTP \(status) (\(durationMS)ms)")
                return nil
            }
            guard let result = decryptEnvelope(data, key: key) else {
                AppLogger.error("\(logTag) [\(requestID)] ⚠️ decrypt failed (\(durationMS)ms)")
                return nil
            }

            let ok = intValue(result["ok"])
            let payload = result["data"] as? [String: Any]
            let routeType = intValue(payload?["route_type"])
            let detail = payload?["detail"] as? [String: Any]
            let shouldSwitch = ok == 1 && routeType == switchRouteType && detail != nil
            let detailSummary: String
            if let detail {
                let appID = stringValue(detail["app_id"])
                    ?? stringValue((detail["secret"] as? [String: Any])?["appid"])
                    ?? "-"
                let wgt = stringValue(((detail["secret"] as? [String: Any])?["info"] as? [Any])?.first) ?? "-"
                detailSummary = "app_id=\(appID) wgt=\(wgt)"
            } else {
                detailSummary = "detail=nil"
            }

            AppLogger.info(
                """
                \(logTag) [\(requestID)] ✅ HTTP \(status) (\(durationMS)ms)
                ok=\(ok.map(String.init) ?? "nil") route_type=\(routeType.map(String.init) ?? "nil") switch=\(shouldSwitch)
                \(detailSummary)
                """,
                category: .network
            )

            guard shouldSwitch, let detail else { return nil }
            return detail
        } catch {
            AppLogger.error(
                "\(logTag) [\(requestID)] ❌ request failed: \(error.localizedDescription)",
                category: .network
            )
            return nil
        }
    }

    // MARK: - Envelope

    private static func symmetricKey() -> SymmetricKey? {
        let encoded = NativePluginConfig.routingAESKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let raw = Data(base64Encoded: encoded), raw.count == 32 else {
            return nil
        }
        return SymmetricKey(data: raw)
    }

    private static func encryptEnvelope(_ object: [String: Any], key: SymmetricKey) throws -> Data {
        let plaintext = try JSONSerialization.data(withJSONObject: object)
        let sealed = try AES.GCM.seal(plaintext, using: key)
        guard let combined = sealed.combined else {
            throw CocoaError(.coderInvalidValue)
        }
        return try JSONSerialization.data(withJSONObject: ["data": combined.base64EncodedString()])
    }

    private static func decryptEnvelope(_ data: Data, key: SymmetricKey) -> [String: Any]? {
        guard let outer = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let encoded = outer["data"] as? String,
              let combined = Data(base64Encoded: encoded),
              let box = try? AES.GCM.SealedBox(combined: combined),
              let plaintext = try? AES.GCM.open(box, using: key) else {
            return nil
        }
        return (try? JSONSerialization.jsonObject(with: plaintext)) as? [String: Any]
    }

    // MARK: - Helpers

    private static func installID() -> String {
        let defaults = UserDefaults.standard
        if let stored = defaults.string(forKey: installIDKey), !stored.isEmpty {
            return stored
        }
        let generated = UUID().uuidString
        defaults.set(generated, forKey: installIDKey)
        return generated
    }

    private static func intValue(_ value: Any?) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        if let string = value as? String { return Int(string) }
        return nil
    }

    private static func stringValue(_ value: Any?) -> String? {
        guard let value, !(value is NSNull) else { return nil }
        let text = "\(value)".trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }
}
