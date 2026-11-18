import Foundation
import UIKit

/// Local image downscale + JPEG encode before upload / disk cache.
nonisolated enum ImageCompressor {
    struct Options: Sendable {
        var maxEdge: CGFloat
        var quality: CGFloat
        /// Soft byte budget; quality steps down until under this size when possible.
        var maxBytes: Int?

        static let catchPhoto = Options(maxEdge: 1600, quality: 0.82, maxBytes: 900_000)
        static let profile = Options(maxEdge: 1024, quality: 0.82, maxBytes: 500_000)
        static let cover = Options(maxEdge: 1600, quality: 0.82, maxBytes: 900_000)
    }

    static func jpegData(from image: UIImage, options: Options = .catchPhoto) -> Data? {
        let size = image.size
        let longest = max(size.width, size.height, 1)
        let scale = min(1, options.maxEdge / longest)
        let target = CGSize(
            width: max(1, (size.width * scale).rounded(.down)),
            height: max(1, (size.height * scale).rounded(.down))
        )

        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        let rendered = renderer.image { _ in
            UIColor.white.setFill()
            UIRectFill(CGRect(origin: .zero, size: target))
            image.draw(in: CGRect(origin: .zero, size: target))
        }

        var quality = min(max(options.quality, 0.4), 0.95)
        var data = rendered.jpegData(compressionQuality: quality)
        guard let maxBytes = options.maxBytes, maxBytes > 0 else {
            return data
        }

        while let current = data, current.count > maxBytes, quality > 0.45 {
            quality -= 0.08
            data = rendered.jpegData(compressionQuality: quality)
        }
        return data
    }

    /// Compresses existing image bytes. Returns original data if decoding fails.
    static func jpegData(from data: Data, options: Options = .catchPhoto) -> Data {
        guard let image = UIImage(data: data) else { return data }
        return jpegData(from: image, options: options) ?? data
    }
}
