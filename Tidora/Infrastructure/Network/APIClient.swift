import Foundation

protocol APIClient {
    func send<T: Decodable>(_ endpoint: APIEndpoint, as type: T.Type) async throws -> T
}

protocol AccessTokenProviding: AnyObject {
    var accessToken: String? { get }
}

final class URLSessionAPIClient: APIClient {
    private let session: URLSession
    private let baseURL: URL
    private weak var tokenProvider: AccessTokenProviding?
    private let decoder: JSONDecoder
    var onUnauthorized: (() -> Void)?

    init(
        baseURL: URL = AppEnvironment.apiBaseURL,
        session: URLSession = .shared,
        tokenProvider: AccessTokenProviding? = nil,
        decoder: JSONDecoder = JSONDecoder()
    ) {
        self.baseURL = baseURL
        self.session = session
        self.tokenProvider = tokenProvider
        self.decoder = decoder
        // Server dates from Neon/Node often include fractional seconds (…SSS Z),
        // which Foundation's default `.iso8601` strategy rejects.
        self.decoder.dateDecodingStrategy = .custom(Self.decodeFlexibleISO8601Date)
    }

    nonisolated private static func decodeFlexibleISO8601Date(
        _ decoder: Decoder
    ) throws -> Date {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)

        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = withFraction.date(from: raw) {
            return date
        }

        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        if let date = plain.date(from: raw) {
            return date
        }

        throw DecodingError.dataCorruptedError(
            in: container,
            debugDescription: "Invalid ISO8601 date: \(raw)"
        )
    }

    func send<T: Decodable>(_ endpoint: APIEndpoint, as type: T.Type) async throws -> T {
        let requestID = String(UUID().uuidString.prefix(8))
        let url = try makeURL(for: endpoint)
        var request = URLRequest(url: url, timeoutInterval: 30)
        request.httpMethod = endpoint.method.rawValue
        request.httpBody = endpoint.body
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        if endpoint.body != nil {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        for (key, value) in endpoint.headers {
            request.setValue(value, forHTTPHeaderField: key)
        }

        if let token = tokenProvider?.accessToken, !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        var headerSnapshot: [String: String] = [:]
        request.allHTTPHeaderFields?.forEach { headerSnapshot[$0.key] = $0.value }

        AppLogger.networkRequest(
            id: requestID,
            method: endpoint.method.rawValue,
            url: url,
            headers: headerSnapshot,
            body: endpoint.body
        )

        let startedAt = Date()
        do {
            let (data, response) = try await session.data(for: request)
            let durationMS = Int(Date().timeIntervalSince(startedAt) * 1000)

            guard let httpResponse = response as? HTTPURLResponse else {
                AppLogger.networkFailure(
                    id: requestID,
                    method: endpoint.method.rawValue,
                    url: url,
                    error: NetworkError.invalidResponse
                )
                throw NetworkError.invalidResponse
            }

            AppLogger.networkResponse(
                id: requestID,
                method: endpoint.method.rawValue,
                url: url,
                statusCode: httpResponse.statusCode,
                durationMS: durationMS,
                body: data
            )

            if httpResponse.statusCode == 401 {
                // Login/register 401 must not wipe the auth screen. Only expire a
                // session that was actually attached to this request.
                let sentAuthorization = request.value(forHTTPHeaderField: "Authorization")?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if let sentAuthorization, !sentAuthorization.isEmpty {
                    onUnauthorized?()
                }
                if let envelope = try? decoder.decode(APIErrorEnvelope.self, from: data) {
                    let details = envelope.error?.details?.trimmingCharacters(in: .whitespacesAndNewlines)
                    if let details, !details.isEmpty {
                        throw NetworkError.serverMessage(details)
                    }
                    if !envelope.message.isEmpty {
                        throw NetworkError.serverMessage(envelope.message)
                    }
                }
                throw NetworkError.unauthorized
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                if let envelope = try? decoder.decode(APIErrorEnvelope.self, from: data) {
                    let details = envelope.error?.details?.trimmingCharacters(in: .whitespacesAndNewlines)
                    if let details, !details.isEmpty, details != envelope.message {
                        throw NetworkError.serverMessage("\(envelope.message): \(details)")
                    }
                    throw NetworkError.serverMessage(envelope.message)
                }
                throw NetworkError.httpStatus(httpResponse.statusCode)
            }

            do {
                return try decoder.decode(T.self, from: data)
            } catch {
                let detail = Self.describeDecodingError(error, type: T.self)
                AppLogger.error("[\(requestID)] \(detail)", category: .network)
                throw NetworkError.decodingFailed(detail)
            }
        } catch let error as NetworkError {
            // Request/response already logged above for HTTP outcomes.
            throw error
        } catch {
            if error is CancellationError || (error as? URLError)?.code == .cancelled {
                throw NetworkError.cancelled
            }
            let wrapped = NetworkError.transport(error.localizedDescription)
            AppLogger.networkFailure(
                id: requestID,
                method: endpoint.method.rawValue,
                url: url,
                error: wrapped
            )
            throw wrapped
        }
    }

    nonisolated private static func describeDecodingError<T>(_ error: Error, type: T.Type) -> String {
        let prefix = "Failed to decode \(String(describing: type))"
        guard let decodingError = error as? DecodingError else {
            return "\(prefix): \(error.localizedDescription)"
        }

        switch decodingError {
        case .typeMismatch(let expected, let context):
            return "\(prefix): typeMismatch \(expected) at \(codingPath(context))"
        case .valueNotFound(let expected, let context):
            return "\(prefix): valueNotFound \(expected) at \(codingPath(context))"
        case .keyNotFound(let key, let context):
            return "\(prefix): keyNotFound \(key.stringValue) at \(codingPath(context))"
        case .dataCorrupted(let context):
            return "\(prefix): dataCorrupted at \(codingPath(context)) — \(context.debugDescription)"
        @unknown default:
            return "\(prefix): \(String(describing: decodingError))"
        }
    }

    nonisolated private static func codingPath(_ context: DecodingError.Context) -> String {
        let path = context.codingPath.map(\.stringValue).joined(separator: ".")
        return path.isEmpty ? "(root)" : path
    }

    private func makeURL(for endpoint: APIEndpoint) throws -> URL {
        let trimmedPath = endpoint.path.hasPrefix("/")
            ? String(endpoint.path.dropFirst())
            : endpoint.path

        guard var components = URLComponents(
            url: baseURL.appendingPathComponent(trimmedPath),
            resolvingAgainstBaseURL: false
        ) else {
            throw NetworkError.invalidURL
        }

        if !endpoint.queryItems.isEmpty {
            components.queryItems = endpoint.queryItems
        }

        guard let url = components.url else {
            throw NetworkError.invalidURL
        }

        return url
    }
}

private struct APIErrorEnvelope: Decodable {
    let success: Bool
    let message: String
    let error: APIErrorBody?
}

private struct APIErrorBody: Decodable {
    let code: String?
    let details: String?
}
