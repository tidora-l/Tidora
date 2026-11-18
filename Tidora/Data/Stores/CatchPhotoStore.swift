import Foundation
import UIKit

struct CatchPhotoSaveResult: Equatable {
    /// Remote object path such as `images/uuid.jpg` (or intended path while pending).
    var objectPath: String
    /// Public URL only when the remote upload succeeded.
    var publicURL: URL?
    var uploaded: Bool
}

nonisolated enum CatchPhotoStore {
    private static let folderName = "catch_photos"
    private static let pendingQueueFileName = "catch_photo_upload_queue.json"

    private struct PendingUpload: Codable, Equatable {
        var fileName: String
        var objectPath: String
        var enqueuedAt: Date
    }

    private static var directoryURL: URL {
        // Avoid FileManager.default (main-actor) under SWIFT_DEFAULT_ACTOR_ISOLATION.
        let fileManager = FileManager()
        let base = fileManager.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? fileManager.temporaryDirectory
        return base.appendingPathComponent(folderName, isDirectory: true)
    }

    private static var pendingQueueURL: URL {
        directoryURL.appendingPathComponent(pendingQueueFileName)
    }

    static func ensureDirectory() throws {
        try FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    }

    /// Saves JPEG locally and uploads to Supabase `images/` when storage is configured.
    /// `photoURL` should only be persisted when `uploaded == true`.
    static func saveJPEG(_ data: Data, preferredName: String? = nil) async throws -> CatchPhotoSaveResult {
        try ensureDirectory()
        let compressed = ImageCompressor.jpegData(from: data, options: .catchPhoto)
        let fileName = preferredName ?? "\(UUID().uuidString).jpg"
        let localURL = directoryURL.appendingPathComponent(fileName)
        try compressed.write(to: localURL, options: .atomic)

        let objectPath = "\(SupabaseMediaFolder.images.rawValue)/\(fileName)"

        guard SupabaseStorageClient.shared.isConfigured else {
            enqueuePending(PendingUpload(fileName: fileName, objectPath: objectPath, enqueuedAt: Date()))
            AppLogger.error("Catch photo upload deferred: storage not configured")
            return CatchPhotoSaveResult(objectPath: objectPath, publicURL: nil, uploaded: false)
        }

        do {
            _ = try await SupabaseStorageClient.shared.uploadJPEG(
                compressed,
                folder: .images,
                fileName: fileName
            )
            removePending(fileName: fileName)
            return CatchPhotoSaveResult(
                objectPath: objectPath,
                publicURL: publicURL(for: objectPath),
                uploaded: true
            )
        } catch {
            enqueuePending(PendingUpload(fileName: fileName, objectPath: objectPath, enqueuedAt: Date()))
            AppLogger.error("Catch photo upload failed: \(error.localizedDescription)")
            return CatchPhotoSaveResult(objectPath: objectPath, publicURL: nil, uploaded: false)
        }
    }

    /// Local-only save used when upload must be deferred.
    static func cacheJPEGLocally(_ data: Data, fileName: String) throws {
        try ensureDirectory()
        let compressed = ImageCompressor.jpegData(from: data, options: .catchPhoto)
        let url = directoryURL.appendingPathComponent(fileName)
        try compressed.write(to: url, options: .atomic)
    }

    static func loadImage(fileName: String?) -> UIImage? {
        guard let localName = localCacheFileName(from: fileName) else { return nil }
        let url = directoryURL.appendingPathComponent(localName)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return UIImage(contentsOfFile: url.path)
    }

    static func publicURL(for fileName: String?) -> URL? {
        guard let fileName, !fileName.isEmpty else { return nil }
        if fileName.hasPrefix("images/") || fileName.hasPrefix("videos/") || fileName.hasPrefix("audios/") {
            return SupabaseStorageClient.shared.publicURL(for: fileName)
        }
        return SupabaseStorageClient.shared.publicURL(for: "images/\(fileName)")
    }

    static func delete(fileName: String?) {
        guard let fileName, !fileName.isEmpty else { return }
        if let localName = localCacheFileName(from: fileName) {
            let url = directoryURL.appendingPathComponent(localName)
            try? FileManager.default.removeItem(at: url)
            removePending(fileName: localName)
        }
        Task {
            let remotePath: String
            if fileName.contains("/") {
                remotePath = fileName
            } else {
                remotePath = "images/\(fileName)"
            }
            try? await SupabaseStorageClient.shared.deleteObject(path: remotePath)
        }
    }

    static func localCacheFileName(from stored: String?) -> String? {
        guard let stored, !stored.isEmpty else { return nil }
        return (stored as NSString).lastPathComponent
    }

    /// Retries queued uploads. Optionally refreshes config first when storage is not ready.
    static func flushPendingUploads(
        isStorageConfigured: Bool,
        refreshConfig: (() async -> Void)? = nil
    ) async {
        var ready = isStorageConfigured
        if !ready {
            await refreshConfig?()
            ready = SupabaseStorageClient.shared.isConfigured
        }
        guard ready, SupabaseStorageClient.shared.isConfigured else {
            return
        }

        let pending = loadPendingQueue()
        guard !pending.isEmpty else { return }

        var remaining: [PendingUpload] = []
        for item in pending {
            let localURL = directoryURL.appendingPathComponent(item.fileName)
            guard let data = try? Data(contentsOf: localURL) else {
                continue
            }
            do {
                _ = try await SupabaseStorageClient.shared.uploadJPEG(
                    data,
                    folder: .images,
                    fileName: item.fileName
                )
            } catch {
                AppLogger.error("Catch photo retry failed: \(error.localizedDescription)")
                remaining.append(item)
            }
        }
        savePendingQueue(remaining)
    }

    private static func enqueuePending(_ item: PendingUpload) {
        var queue = loadPendingQueue()
        queue.removeAll { $0.fileName == item.fileName }
        queue.append(item)
        savePendingQueue(queue)
    }

    private static func removePending(fileName: String) {
        var queue = loadPendingQueue()
        queue.removeAll { $0.fileName == fileName }
        savePendingQueue(queue)
    }

    private static func loadPendingQueue() -> [PendingUpload] {
        guard let data = try? Data(contentsOf: pendingQueueURL) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([PendingUpload].self, from: data)) ?? []
    }

    private static func savePendingQueue(_ items: [PendingUpload]) {
        try? ensureDirectory()
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(items) else { return }
        try? data.write(to: pendingQueueURL, options: .atomic)
    }
}
