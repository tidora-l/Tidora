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
            return "Supabase storage is not configured yet. Pull the latest server config."
        case .uploadFailed(let message):
            return "Upload failed: \(message)"
        case .deleteFailed(let message):
            return "Delete failed: \(message)"
        }
    }
}

/// Uploads media to Tidora_S3 using credentials from Vercel `/api/config`.
nonisolated final class SupabaseStorageClient: @unchecked Sendable {
    static let shared = SupabaseStorageClient()

    private let session: Session
    private let lock = NSLock()
    private var baseURL: URL?
    private var anonKey: String?
    private var bucket: String?

    init(session: Session = Session()) {
        self.session = session
    }

    func configure(baseURL: URL?, anonKey: String?, bucket: String?) {
        lock.lock()
        defer { lock.unlock() }
        self.baseURL = baseURL
        self.anonKey = anonKey
        self.bucket = bucket
    }

    var isConfigured: Bool {
        lock.lock()
        defer { lock.unlock() }
        return baseURL != nil && !(anonKey ?? "").isEmpty && !(bucket ?? "").isEmpty
    }

    func uploadJPEG(
        _ data: Data,
        folder: SupabaseMediaFolder = .images,
        fileName: String = "\(UUID().uuidString).jpg"
    ) async throws -> String {
        let credentials = try currentCredentials()
        let objectPath = "\(folder.rawValue)/\(fileName)"
        let url = try objectURL(for: objectPath, credentials: credentials)
        // Last-line local compress so every upload path stays within budget.
        let payload = ImageCompressor.jpegData(from: data, options: .catchPhoto)

        let response = await session.upload(
            payload,
            to: url,
            method: .post,
            headers: authHeaders(contentType: "image/jpeg", anonKey: credentials.anonKey)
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
        let credentials = try currentCredentials()
        let url = try objectURL(for: trimmed, credentials: credentials)

        let response = await session.request(
            url,
            method: .delete,
            headers: authHeaders(contentType: nil, anonKey: credentials.anonKey)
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
        guard let credentials = try? currentCredentials() else { return nil }
        let base = credentials.baseURL
            .appendingPathComponent("storage/v1/object/public")
            .appendingPathComponent(credentials.bucket)
        return appendingPath(trimmed, to: base)
    }

    private struct Credentials {
        var baseURL: URL
        var anonKey: String
        var bucket: String
    }

    private func currentCredentials() throws -> Credentials {
        lock.lock()
        defer { lock.unlock() }
        guard
            let baseURL,
            let anonKey,
            let bucket,
            !anonKey.isEmpty,
            !bucket.isEmpty
        else {
            throw SupabaseStorageError.notConfigured
        }
        return Credentials(baseURL: baseURL, anonKey: anonKey, bucket: bucket)
    }

    private func objectURL(for objectPath: String, credentials: Credentials) throws -> URL {
        let base = credentials.baseURL
            .appendingPathComponent("storage/v1/object")
            .appendingPathComponent(credentials.bucket)
        guard let url = appendingPath(objectPath, to: base) else {
            throw SupabaseStorageError.notConfigured
        }
        return url
    }

    private func authHeaders(contentType: String?, anonKey: String) -> HTTPHeaders {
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
