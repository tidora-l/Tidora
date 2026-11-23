import ImageIO
import Kingfisher
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Shared page-level loading treatment (launch routing, empty-page waits, blocking overlays).
enum PageLoadingStyle {
    /// Full-screen veil used while resolving the post-login destination.
    case fullscreen
    /// Fills the available content region (sheet body, tab placeholder, etc.).
    case embedded
}

struct PageLoadingView: View {
    var style: PageLoadingStyle = .embedded
    var size: CGFloat = 168
    var message: String? = nil

    var body: some View {
        ZStack {
            background

            VStack(spacing: 18) {
                DocksidePageLoadingAnimation(size: size)

                if let message, !message.isEmpty {
                    Text(message)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(messageColor)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(message ?? "Loading")
    }

    private var messageColor: Color {
        switch style {
        case .fullscreen, .embedded:
            return WorkbenchTheme.ink.opacity(0.72)
        }
    }

    @ViewBuilder
    private var background: some View {
        switch style {
        case .fullscreen:
            Color.white.ignoresSafeArea()
        case .embedded:
            Color.white
        }
    }
}

/// Compact card overlay that keeps the Dockside GIF as the page-blocking spinner.
struct PageLoadingOverlay: View {
    var message: String? = nil
    var size: CGFloat = 120

    var body: some View {
        ZStack {
            Color.black.opacity(0.42)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                DocksidePageLoadingAnimation(size: size)

                if let message, !message.isEmpty {
                    Text(message)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 22)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.16), radius: 16, y: 8)
        }
        .allowsHitTesting(true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(message ?? "Loading")
    }
}

private struct DocksidePageLoadingAnimation: View {
    var size: CGFloat

    private static let cacheKey = "tidora.page-loading.dockside-pro.transparent"

    var body: some View {
        Group {
            if let data = Self.transparentGifData {
                KFAnimatedImage.data(data, cacheKey: Self.cacheKey)
                    .configure { view in
                        view.contentMode = .scaleAspectFit
                        view.backgroundColor = .clear
                    }
                    .frame(width: size, height: size)
            } else {
                ProgressView()
                    .controlSize(.large)
                    .tint(WorkbenchTheme.mint)
                    .frame(width: size, height: size)
            }
        }
    }

    private static let transparentGifData: Data? = {
        guard let url = Bundle.main.url(
            forResource: "Dockside_Pro_Loading_512",
            withExtension: "gif"
        ),
            let data = try? Data(contentsOf: url) else {
            return nil
        }
        return DocksideLoadingGIFProcessor.makingNearBlackTransparent(data) ?? data
    }()
}

/// Converts the shipped black-background GIF into a transparent one for white page loading.
private enum DocksideLoadingGIFProcessor {
    static func makingNearBlackTransparent(_ data: Data, threshold: UInt8 = 28) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let count = CGImageSourceGetCount(source)
        guard count > 0 else { return nil }

        let frameProperties = (0..<count).map { index -> CFDictionary in
            (CGImageSourceCopyPropertiesAtIndex(source, index, nil) as CFDictionary?)
                ?? [:] as CFDictionary
        }

        let destinationData = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            destinationData,
            UTType.gif.identifier as CFString,
            count,
            nil
        ) else {
            return nil
        }

        if let container = CGImageSourceCopyProperties(source, nil) {
            CGImageDestinationSetProperties(destination, container)
        }

        for index in 0..<count {
            guard let frame = CGImageSourceCreateImageAtIndex(source, index, nil),
                  let cleared = clearingNearBlack(in: frame, threshold: threshold) else {
                return nil
            }
            CGImageDestinationAddImage(destination, cleared, frameProperties[index])
        }

        guard CGImageDestinationFinalize(destination) else { return nil }
        return destinationData as Data
    }

    private static func clearingNearBlack(in image: CGImage, threshold: UInt8) -> CGImage? {
        let width = image.width
        let height = image.height
        let bytesPerPixel = 4
        let bytesPerRow = width * bytesPerPixel
        var pixels = [UInt8](repeating: 0, count: height * bytesPerRow)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Big.rawValue | CGImageAlphaInfo.premultipliedLast.rawValue

        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }

        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        for offset in stride(from: 0, to: pixels.count, by: bytesPerPixel) {
            let r = pixels[offset]
            let g = pixels[offset + 1]
            let b = pixels[offset + 2]
            if r <= threshold, g <= threshold, b <= threshold {
                pixels[offset] = 0
                pixels[offset + 1] = 0
                pixels[offset + 2] = 0
                pixels[offset + 3] = 0
            }
        }

        return context.makeImage()
    }
}
