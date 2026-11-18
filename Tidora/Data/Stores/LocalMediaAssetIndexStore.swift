import Foundation

/// Lightweight local index of server `media_assets` for cross-device photo URL fallback.
final class LocalMediaAssetIndexStore {
    private let jsonStore: LocalJSONFileStore
    private let fileName = "media_assets_index.json"

    init(jsonStore: LocalJSONFileStore? = nil) {
        // Default args are nonisolated; construct MainActor store in the body.
        self.jsonStore = jsonStore ?? LocalJSONFileStore()
    }

    func loadAll() throws -> [MediaAsset] {
        try jsonStore.read([MediaAsset].self, from: fileName) ?? []
    }

    func replaceAll(_ assets: [MediaAsset]) throws {
        try jsonStore.write(assets, to: fileName)
    }

    func publicURL(tripID: String, catchID: String?, objectPath: String?) -> String? {
        guard let assets = try? loadAll() else { return nil }
        if let catchID,
           let match = assets.first(where: { $0.tripID == tripID && $0.catchID == catchID }),
           let url = CatchEntry.normalizedPhotoPath(match.publicURL) {
            return url
        }
        if let objectPath,
           let match = assets.first(where: { $0.tripID == tripID && $0.objectPath == objectPath }),
           let url = CatchEntry.normalizedPhotoPath(match.publicURL) {
            return url
        }
        return nil
    }
}
