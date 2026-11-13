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
        self.decoder.dateDecodingStrategy = .iso8601
    }

    func send<T: Decodable>(_ endpoint: APIEndpoint, as type: T.Type) async throws -> T {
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

        AppLogger.debug("Request \(endpoint.method.rawValue) \(url.absoluteString)")

        do {
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                throw NetworkError.invalidResponse
            }

            if httpResponse.statusCode == 401 {
                onUnauthorized?()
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
                AppLogger.error("Decoding failed: \(error.localizedDescription)")
                throw NetworkError.decodingFailed
            }
        } catch let error as NetworkError {
            throw error
        } catch {
            throw NetworkError.transport(error.localizedDescription)
        }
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
