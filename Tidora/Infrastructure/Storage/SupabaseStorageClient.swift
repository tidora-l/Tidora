import Alamofire
import Foundation

enum SupabaseMediaFolder: String {
    case images
    case videos
    case audios
}

enum SupabaseStorageError: LocalizedError {
    case notConfigured
    case uploadFailed(String)
    case deleteFailed(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "Media storage is not configured yet. Pull the latest server config."
        case .uploadFailed(let message):
            return "Upload failed: \(message)"
        case .deleteFailed(let message):
            return "Delete failed: \(message)"
        }
    }
}

private struct PresignUploadRequestBody: Encodable, Sendable {
    let folder: String
    let fileName: String
    let contentType: String
}

private struct PresignUploadResponseDTO: Decodable, Sendable {
    let objectPath: String
    let uploadUrl: String
    let publicUrl: String
    let contentType: String?
}

private struct DeleteObjectRequestBody: Encodable, Sendable {
    let objectPath: String
}

private struct DeleteObjectResponseDTO: Decodable, Sendable {
    let deleted: Bool?
    let objectPath: String?
}

/// Uploads media to Neon Object Storage using presigned URLs from `/api/storage/presign-upload`.
nonisolated final class SupabaseStorageClient: @unchecked Sendable {
    static let shared = SupabaseStorageClient()

    private let session: Session
    private let lock = NSLock()
    private var apiClient: APIClient?
    private var publicBaseURL: URL?
    private var isNeonConfigured: Bool = false
    private var legacyBaseURL: URL?
    private var legacyAnonKey: String?
    private var legacyBucket: String?

    init(session: Session = Session()) {
        self.session = session
    }

    func configureAPIClient(_ client: APIClient) {
        lock.lock()
        defer { lock.unlock() }
        self.apiClient = client
    }

    func configure(baseURL: URL?, anonKey: String?, bucket: String?) {
        lock.lock()
        defer { lock.unlock() }
        self.legacyBaseURL = baseURL
        self.legacyAnonKey = anonKey
        self.legacyBucket = bucket
    }

    func configureStorage(
        publicBaseURL: URL?,
        isNeonConfigured: Bool,
        legacyBaseURL: URL?,
        legacyAnonKey: String?,
        legacyBucket: String?
    ) {
        lock.lock()
        defer { lock.unlock() }
        self.publicBaseURL = publicBaseURL
        self.isNeonConfigured = isNeonConfigured
        self.legacyBaseURL = legacyBaseURL
        self.legacyAnonKey = legacyAnonKey
        self.legacyBucket = legacyBucket
    }

    var isConfigured: Bool {
        lock.lock()
        defer { lock.unlock() }
        if isNeonConfigured && publicBaseURL != nil && apiClient != nil {
            return true
        }
        return legacyBaseURL != nil && !(legacyAnonKey ?? "").isEmpty && !(legacyBucket ?? "").isEmpty
    }

    func uploadJPEG(
        _ data: Data,
        folder: SupabaseMediaFolder = .images,
        fileName: String = "\(UUID().uuidString).jpg"
    ) async throws -> String {
        // Last-line local compress so every upload path stays within budget.
        let payload = ImageCompressor.jpegData(from: data, options: .catchPhoto)

        if let client = currentNeonAPIClient() {
            let requestBody = try JSONEncoder().encode(
                PresignUploadRequestBody(
                    folder: folder.rawValue,
                    fileName: fileName,
                    contentType: "image/jpeg"
                )
            )
            let endpoint = APIEndpoint(
                path: "/api/storage/presign-upload",
                method: .post,
                body: requestBody
            )
            let envelope = try await client.send(endpoint, as: APIEnvelope<PresignUploadResponseDTO>.self)
            guard let uploadURL = URL(string: envelope.data.uploadUrl) else {
                throw SupabaseStorageError.uploadFailed("Invalid presigned upload URL")
            }

            let contentType = envelope.data.contentType ?? "image/jpeg"
            let response = await session.upload(
                payload,
                to: uploadURL,
                method: Alamofire.HTTPMethod.put,
                headers: [.contentType(contentType)]
            )
            .serializingData()
            .response

            guard let status = response.response?.statusCode, (200...299).contains(status) else {
                let body = response.data.flatMap { String(data: $0, encoding: .utf8) } ?? "Unknown error"
                throw SupabaseStorageError.uploadFailed(body)
            }
            return envelope.data.objectPath
        }

        let credentials = try currentLegacyCredentials()
        let objectPath = "\(folder.rawValue)/\(fileName)"
        let url = try legacyObjectURL(for: objectPath, credentials: credentials)

        let response = await session.upload(
            payload,
            to: url,
            method: Alamofire.HTTPMethod.post,
            headers: legacyAuthHeaders(contentType: "image/jpeg", anonKey: credentials.anonKey)
        )
        .serializingData()
        .response

        guard let status = response.response?.statusCode, (200...299).contains(status) else {
            let body = response.data.flatMap { String(data: $0, encoding: .utf8) } ?? "Unknown error"
            throw SupabaseStorageError.uploadFailed(body)
        }
        return objectPath
    }

    func deleteObject(path: String) async throws {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if let client = currentNeonAPIClient() {
            let requestBody = try JSONEncoder().encode(DeleteObjectRequestBody(objectPath: trimmed))
            let endpoint = APIEndpoint(
                path: "/api/storage/object",
                method: .delete,
                body: requestBody
            )
            _ = try await client.send(endpoint, as: APIEnvelope<DeleteObjectResponseDTO>.self)
            return
        }

        let credentials = try currentLegacyCredentials()
        let url = try legacyObjectURL(for: trimmed, credentials: credentials)

        let response = await session.request(
            url,
            method: Alamofire.HTTPMethod.delete,
            headers: legacyAuthHeaders(contentType: nil, anonKey: credentials.anonKey)
        )
        .serializingData()
        .response

        if let status = response.response?.statusCode, (200...299).contains(status) || status == 404 {
            return
        }
        let body = response.data.flatMap { String(data: $0, encoding: .utf8) } ?? "Unknown error"
        throw SupabaseStorageError.deleteFailed(body)
    }

    func publicURL(for objectPath: String) -> URL? {
        let trimmed = objectPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        lock.lock()
        let neonBase = isNeonConfigured ? publicBaseURL : nil
        lock.unlock()

        if let neonBase {
            return appendingPath(trimmed, to: neonBase)
        }

        guard let credentials = try? currentLegacyCredentials() else { return nil }
        let base = credentials.baseURL
            .appendingPathComponent("storage/v1/object/public")
            .appendingPathComponent(credentials.bucket)
        return appendingPath(trimmed, to: base)
    }

    private func currentNeonAPIClient() -> APIClient? {
        lock.lock()
        defer { lock.unlock() }
        guard isNeonConfigured, publicBaseURL != nil else { return nil }
        return apiClient
    }

    private struct LegacyCredentials {
        var baseURL: URL
        var anonKey: String
        var bucket: String
    }

    private func currentLegacyCredentials() throws -> LegacyCredentials {
        lock.lock()
        defer { lock.unlock() }
        guard
            let baseURL = legacyBaseURL,
            let anonKey = legacyAnonKey,
            let bucket = legacyBucket,
            !anonKey.isEmpty,
            !bucket.isEmpty
        else {
            throw SupabaseStorageError.notConfigured
        }
        return LegacyCredentials(baseURL: baseURL, anonKey: anonKey, bucket: bucket)
    }

    private func legacyObjectURL(for objectPath: String, credentials: LegacyCredentials) throws -> URL {
        let base = credentials.baseURL
            .appendingPathComponent("storage/v1/object")
            .appendingPathComponent(credentials.bucket)
        guard let url = appendingPath(objectPath, to: base) else {
            throw SupabaseStorageError.notConfigured
        }
        return url
    }

    private func legacyAuthHeaders(contentType: String?, anonKey: String) -> HTTPHeaders {
        var headers: HTTPHeaders = [
            "apikey": anonKey,
            "Authorization": "Bearer \(anonKey)",
            "x-upsert": "true",
        ]
        if let contentType {
            headers.add(.contentType(contentType))
        }
        return headers
    }

    private func appendingPath(_ path: String, to base: URL) -> URL? {
        let parts = path.split(separator: "/").map(String.init).filter { !$0.isEmpty }
        guard !parts.isEmpty else { return base }
        return parts.reduce(base) { partial, component in
            partial.appendingPathComponent(component)
        }
    }
}
