import Foundation
import Kingfisher
import UIKit

/// Configures Kingfisher memory + disk cache for Supabase / remote image URLs.
enum KingfisherImageCacheBootstrap {
    static func configure() {
        let cache = ImageCache.default
        cache.memoryStorage.config.totalCostLimit = 80 * 1024 * 1024
        cache.diskStorage.config.sizeLimit = 500 * 1024 * 1024
        cache.diskStorage.config.expiration = .days(30)

        ImageDownloader.default.downloadTimeout = 30

        // Prefer original image bytes on disk so repeated Supabase fetches reuse the same file.
        KingfisherManager.shared.defaultOptions = [
            .cacheOriginalImage,
            .backgroundDecode,
            .scaleFactor(UIScreen.main.scale)
        ]
    }

    /// Download (or load from Kingfisher cache) a remote image, keyed by URL.
    static func retrieveImage(from url: URL) async throws -> KFCrossPlatformImage {
        try await withCheckedThrowingContinuation { continuation in
            KingfisherManager.shared.retrieveImage(with: url) { result in
                switch result {
                case let .success(value):
                    continuation.resume(returning: value.image)
                case let .failure(error):
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}
