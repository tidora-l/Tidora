import CoreImage
import CoreMedia
import UIKit

/// Pixel helpers used by overlay-view takeSnapshot compositing.
enum OverlaySnapshotImaging {
    private static let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    private static func rendererFormat(scale: CGFloat, opaque: Bool) -> UIGraphicsImageRendererFormat {
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        format.opaque = opaque
        return format
    }

    private static func makeRGBAContext(width: Int, height: Int) -> CGContext? {
        CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        )
    }

    static func imageLooksMostlyBlack(_ image: UIImage?) -> Bool {
        guard let cg = image?.cgImage else { return true }
        let w = 8
        let h = 8
        guard let ctx = makeRGBAContext(width: w, height: h) else { return false }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        guard let data = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return false }
        let total = w * h
        var bright = 0
        for i in 0..<total {
            let p = data + i * 4
            if Int(p[0]) + Int(p[1]) + Int(p[2]) > 30 {
                bright += 1
            }
        }
        return bright < max(1, total / 20)
    }

    static func averageLuma(_ image: UIImage?) -> Int {
        guard let cg = image?.cgImage else { return 0 }
        let columns = 16
        let rows = 12
        let width = cg.width
        let height = cg.height
        guard width >= 1, height >= 1, let ctx = makeRGBAContext(width: width, height: height) else { return 0 }
        ctx.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let pixels = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return 0 }
        var total = 0
        var count = 0
        for row in 0..<rows {
            let y = min(height - 1, Int((Double(row) + 0.5) * Double(height) / Double(rows)))
            for col in 0..<columns {
                let x = min(width - 1, Int((Double(col) + 0.5) * Double(width) / Double(columns)))
                let p = pixels + (y * width + x) * 4
                total += (77 * Int(p[0]) + 150 * Int(p[1]) + 29 * Int(p[2])) >> 8
                count += 1
            }
        }
        return count > 0 ? total / count : 0
    }

    static func isAcceptableEngineSnapshot(_ image: UIImage?) -> Bool {
        guard let image, !imageLooksMostlyBlack(image) else { return false }
        return averageLuma(image) >= 12
    }

    static func isAcceptableRtcSnapshot(_ image: UIImage?) -> Bool {
        guard let image, !imageLooksMostlyBlack(image) else { return false }
        return averageLuma(image) >= 18
    }

    static func aspectFillRect(imageSize: CGSize, in bounds: CGRect) -> CGRect {
        if imageSize.width < 1 || imageSize.height < 1 || bounds.isEmpty {
            return bounds
        }
        let scale = max(bounds.width / imageSize.width, bounds.height / imageSize.height)
        let scaled = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return CGRect(
            x: bounds.minX + (bounds.width - scaled.width) * 0.5,
            y: bounds.minY + (bounds.height - scaled.height) * 0.5,
            width: scaled.width,
            height: scaled.height
        )
    }

    static func orientedForDrawing(_ image: UIImage?) -> UIImage? {
        guard let image, image.imageOrientation != .up else { return image }
        let renderer = UIGraphicsImageRenderer(size: image.size, format: rendererFormat(scale: image.scale, opaque: false))
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }

    /// Rewrites RGBA pixels inside `rect` (canvas points) or the whole image when `rect` is nil.
    private static func rewritingAlpha(
        _ image: UIImage,
        rect: CGRect?,
        canvasSize: CGSize,
        shouldClear: (UInt8, UInt8, UInt8) -> Bool
    ) -> UIImage {
        guard let input = image.cgImage else { return image }
        let width = input.width
        let height = input.height
        guard width >= 1, height >= 1 else { return image }

        var minX = 0
        var minY = 0
        var maxX = width
        var maxY = height
        if let rect {
            let scaleX = CGFloat(width) / canvasSize.width
            let scaleY = CGFloat(height) / canvasSize.height
            let scaled = CGRect(
                x: rect.minX * scaleX,
                y: rect.minY * scaleY,
                width: rect.width * scaleX,
                height: rect.height * scaleY
            ).intersection(CGRect(x: 0, y: 0, width: width, height: height))
            if scaled.isEmpty { return image }
            minX = max(0, Int(floor(scaled.minX)))
            minY = max(0, Int(floor(scaled.minY)))
            maxX = min(width, Int(ceil(scaled.maxX)))
            maxY = min(height, Int(ceil(scaled.maxY)))
        }

        guard let ctx = makeRGBAContext(width: width, height: height) else { return image }
        ctx.draw(input, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let raw = ctx.data?.assumingMemoryBound(to: UInt8.self) else { return image }
        let bytesPerRow = ctx.bytesPerRow
        if minY < maxY, minX < maxX {
            for y in minY..<maxY {
                for x in minX..<maxX {
                    let offset = y * bytesPerRow + x * 4
                    if shouldClear(raw[offset], raw[offset + 1], raw[offset + 2]) {
                        raw[offset + 3] = 0
                    }
                }
            }
        }
        guard let output = ctx.makeImage() else { return image }
        return UIImage(cgImage: output, scale: image.scale, orientation: image.imageOrientation)
    }

    static func clearingRect(_ image: UIImage?, rect: CGRect, canvasSize: CGSize) -> UIImage? {
        guard let image, !rect.isEmpty, canvasSize.width >= 1, canvasSize.height >= 1 else { return image }
        return rewritingAlpha(image, rect: rect, canvasSize: canvasSize) { _, _, _ in true }
    }

    static func clearingDarkPixels(_ image: UIImage?, in rect: CGRect, threshold: UInt8, canvasSize: CGSize) -> UIImage? {
        guard let image, !rect.isEmpty, canvasSize.width >= 1, canvasSize.height >= 1 else { return image }
        return rewritingAlpha(image, rect: rect, canvasSize: canvasSize) { r, g, b in
            UInt16(r) + UInt16(g) + UInt16(b) < UInt16(threshold)
        }
    }

    static func clearingDarkBackground(_ image: UIImage, threshold: UInt8) -> UIImage {
        rewritingAlpha(image, rect: nil, canvasSize: image.size) { r, g, b in
            UInt16(r) + UInt16(g) + UInt16(b) < UInt16(threshold)
        }
    }

    private static func draw(_ image: UIImage, aspectFillIn bounds: CGRect, flipHorizontal: Bool, context: CGContext) {
        guard !bounds.isEmpty else { return }
        let drawRect = aspectFillRect(imageSize: image.size, in: bounds)
        context.saveGState()
        if flipHorizontal {
            context.translateBy(x: bounds.midX, y: bounds.midY)
            context.scaleBy(x: -1, y: 1)
            context.translateBy(x: -bounds.midX, y: -bounds.midY)
        }
        image.draw(in: drawRect)
        context.restoreGState()
    }

    static func composite(
        remote: UIImage?,
        local: UIImage?,
        remoteRect: CGRect,
        localRect: CGRect,
        ui: UIImage?,
        canvasSize size: CGSize,
        mirrorLocalPip: Bool
    ) -> UIImage? {
        if size.width < 1 || size.height < 1 {
            return ui ?? local ?? remote
        }
        let renderer = UIGraphicsImageRenderer(size: size, format: rendererFormat(scale: UIScreen.main.scale, opaque: false))
        return renderer.image { rendererContext in
            let context = rendererContext.cgContext
            context.clear(CGRect(origin: .zero, size: size))

            let remoteBounds = remoteRect.isEmpty ? CGRect(origin: .zero, size: size) : remoteRect
            var remoteDraw = orientedForDrawing(remote)
            var localDraw = orientedForDrawing(local)
            if let candidate = remoteDraw,
               !isAcceptableEngineSnapshot(candidate),
               !isAcceptableRtcSnapshot(candidate) {
                remoteDraw = nil
            }
            if let remoteDraw {
                remoteDraw.draw(in: aspectFillRect(imageSize: remoteDraw.size, in: remoteBounds))
            } else if let fallback = localDraw {
                fallback.draw(in: aspectFillRect(imageSize: fallback.size, in: remoteBounds))
                localDraw = nil
            }

            if let localDraw, !localRect.isEmpty {
                draw(localDraw, aspectFillIn: localRect, flipHorizontal: mirrorLocalPip, context: context)
            }

            if let ui, !imageLooksMostlyBlack(ui) {
                let threshold: UInt8 = remoteDraw != nil ? 96 : 24
                clearingDarkBackground(ui, threshold: threshold)
                    .draw(in: CGRect(origin: .zero, size: size))
            }
        }
    }

    static func image(from sampleBuffer: CMSampleBuffer, frontCamera: Bool) -> UIImage? {
        guard let imageBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return nil }
        let ciImage = CIImage(cvPixelBuffer: imageBuffer)
        guard let cgImage = ciContext.createCGImage(ciImage, from: ciImage.extent) else { return nil }
        return UIImage(
            cgImage: cgImage,
            scale: UIScreen.main.scale,
            orientation: frontCamera ? .leftMirrored : .right
        )
    }

    /// UI-only fallback (GPU video layers are not captured).
    static func composeSnapshotImage(from target: UIView) -> UIImage? {
        let size = target.bounds.size
        if size.width < 1 || size.height < 1 {
            return nil
        }

        if let window = target.window {
            let rectInWindow = target.convert(target.bounds, to: window)
            let renderer = UIGraphicsImageRenderer(
                size: window.bounds.size,
                format: rendererFormat(scale: UIScreen.main.scale, opaque: false)
            )
            let full = renderer.image { _ in
                window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
            }
            let scale = full.scale
            let crop = CGRect(
                x: rectInWindow.minX * scale,
                y: rectInWindow.minY * scale,
                width: rectInWindow.width * scale,
                height: rectInWindow.height * scale
            ).intersection(CGRect(x: 0, y: 0, width: full.size.width * scale, height: full.size.height * scale))
            if !crop.isEmpty, let cg = full.cgImage?.cropping(to: crop) {
                let cropped = UIImage(cgImage: cg, scale: scale, orientation: .up)
                if !imageLooksMostlyBlack(cropped) {
                    return cropped
                }
            }
        }

        let renderer = UIGraphicsImageRenderer(size: size, format: rendererFormat(scale: UIScreen.main.scale, opaque: false))
        return renderer.image { _ in
            _ = target.drawHierarchy(in: CGRect(origin: .zero, size: size), afterScreenUpdates: true)
        }
    }

    static func solidWhiteImage() -> UIImage {
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: 2, height: 2),
            format: rendererFormat(scale: 1, opaque: true)
        )
        return renderer.image { ctx in
            UIColor.white.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: 2, height: 2))
        }
    }
}
