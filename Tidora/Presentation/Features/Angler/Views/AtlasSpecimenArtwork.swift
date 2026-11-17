import SwiftUI
import UIKit

/// Normalizes catalog artwork into the wide, horizontal specimen treatment used by the field guide.
struct AtlasSpecimenArtwork: View {
    let assetName: String
    let isUnlocked: Bool

    var body: some View {
        Group {
            if let image = AtlasSpecimenImageRenderer.image(named: assetName) {
                Image(uiImage: image)
                    .resizable()
                    .renderingMode(.original)
                    .scaledToFit()
            } else if UIImage(named: assetName) != nil {
                SpeciesIllustrationView(assetName: assetName, size: 96)
            } else {
                PaperPlaceholderImage()
                    .scaledToFit()
                    .padding(.horizontal, 28)
                    .opacity(0.7)
            }
        }
        .saturation(isUnlocked ? 1 : 0.15)
        .opacity(isUnlocked ? 1 : 0.45)
    }
}

private enum AtlasSpecimenImageRenderer {
    private static let cache = NSCache<NSString, UIImage>()

    static func image(named assetName: String) -> UIImage? {
        let key = assetName as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        guard let source = UIImage(named: assetName) else { return nil }

        let normalized = normalizedSpecimen(from: source) ?? source
        cache.setObject(normalized, forKey: key)
        return normalized
    }

    private static func normalizedSpecimen(from source: UIImage) -> UIImage? {
        guard let cgImage = source.cgImage,
              let alphaMask = alphaMask(from: cgImage) else {
            return nil
        }

        let angle = principalAxisAngle(mask: alphaMask)
        guard abs(angle) > .pi / 180 * 4 else {
            return cropTransparentEdges(source)
        }

        let sourceSize = CGSize(width: cgImage.width, height: cgImage.height)
        let rotatedBounds = CGRect(origin: .zero, size: sourceSize)
            .applying(CGAffineTransform(rotationAngle: -angle))
            .standardized
        let outputSize = CGSize(
            width: ceil(rotatedBounds.width),
            height: ceil(rotatedBounds.height)
        )

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let rotated = UIGraphicsImageRenderer(size: outputSize, format: format).image { context in
            let cg = context.cgContext
            cg.translateBy(x: outputSize.width / 2, y: outputSize.height / 2)
            cg.rotate(by: -angle)
            source.draw(
                in: CGRect(
                    x: -sourceSize.width / 2,
                    y: -sourceSize.height / 2,
                    width: sourceSize.width,
                    height: sourceSize.height
                )
            )
        }
        return cropTransparentEdges(rotated)
    }

    private struct AlphaMask {
        let width: Int
        let height: Int
        let bytes: [UInt8]
    }

    private static func alphaMask(from image: CGImage) -> AlphaMask? {
        let width = image.width
        let height = image.height
        let bytesPerPixel = 4
        var bytes = [UInt8](repeating: 0, count: width * height * bytesPerPixel)
        guard let context = CGContext(
            data: &bytes,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * bytesPerPixel,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return AlphaMask(width: width, height: height, bytes: bytes)
    }

    private static func principalAxisAngle(mask: AlphaMask) -> CGFloat {
        let stride = max(1, min(mask.width, mask.height) / 128)
        var count = 0.0
        var sumX = 0.0
        var sumY = 0.0

        for y in Swift.stride(from: 0, to: mask.height, by: stride) {
            for x in Swift.stride(from: 0, to: mask.width, by: stride) {
                let alpha = mask.bytes[(y * mask.width + x) * 4 + 3]
                guard alpha > 24 else { continue }
                count += 1
                sumX += Double(x)
                sumY += Double(y)
            }
        }
        guard count > 1 else { return 0 }

        let meanX = sumX / count
        let meanY = sumY / count
        var xx = 0.0
        var yy = 0.0
        var xy = 0.0

        for y in Swift.stride(from: 0, to: mask.height, by: stride) {
            for x in Swift.stride(from: 0, to: mask.width, by: stride) {
                let alpha = mask.bytes[(y * mask.width + x) * 4 + 3]
                guard alpha > 24 else { continue }
                let dx = Double(x) - meanX
                let dy = Double(y) - meanY
                xx += dx * dx
                yy += dy * dy
                xy += dx * dy
            }
        }

        var angle = 0.5 * atan2(2 * xy, xx - yy)
        if angle > .pi / 2 { angle -= .pi }
        if angle < -.pi / 2 { angle += .pi }
        return CGFloat(angle)
    }

    private static func cropTransparentEdges(_ image: UIImage) -> UIImage? {
        guard let cgImage = image.cgImage,
              let mask = alphaMask(from: cgImage) else {
            return nil
        }

        var minX = mask.width
        var minY = mask.height
        var maxX = -1
        var maxY = -1

        for y in 0..<mask.height {
            for x in 0..<mask.width {
                let alpha = mask.bytes[(y * mask.width + x) * 4 + 3]
                guard alpha > 8 else { continue }
                minX = min(minX, x)
                minY = min(minY, y)
                maxX = max(maxX, x)
                maxY = max(maxY, y)
            }
        }
        guard maxX >= minX, maxY >= minY else { return nil }

        let padding = 2
        let crop = CGRect(
            x: max(0, minX - padding),
            y: max(0, minY - padding),
            width: min(mask.width - max(0, minX - padding), maxX - minX + 1 + padding * 2),
            height: min(mask.height - max(0, minY - padding), maxY - minY + 1 + padding * 2)
        )
        guard let cropped = cgImage.cropping(to: crop) else { return nil }
        return UIImage(cgImage: cropped, scale: 1, orientation: .up)
    }
}
