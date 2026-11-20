//
//  ImageBrowserPluginService.swift
//  Tidora
//
//  Swift port of KFImageBrowserModule (YBImageBrowser based) using Kingfisher and AVFoundation.
//

import AVFoundation
import Kingfisher
import UIKit

final class ImageBrowserPluginService {
    static let shared = ImageBrowserPluginService()

    private var browser: ImageBrowserView?
    private var callback: WXModuleKeepAliveCallback?

    private init() {}

    func openBrowser(options: Any?, callback: WXModuleKeepAliveCallback?) {
        guard let options = options as? [String: Any] else { return }
        guard let list = options["info"] as? [Any], !list.isEmpty else { return }

        let index = ImageBrowserValue.int(options["index"])
        var items: [ImageBrowserItem] = []
        for entry in list {
            guard let img = entry as? [String: Any], let url = img["url"] as? String else { continue }
            items.append(makeItem(img: img, url: url))
        }

        hide()

        let browser = ImageBrowserView(items: items, currentPage: index)
        if options["show_report"] != nil {
            browser.showReport = ImageBrowserValue.bool(options["show_report"])
        }
        browser.onEvent = { [weak self] payload in
            self?.callback?(payload, true)
        }
        self.browser = browser
        self.callback = callback
        browser.show()
    }

    func hide() {
        if let browser {
            browser.hide()
            self.browser = nil
        }
    }

    func videoCover(options: Any?, callback: WXModuleKeepAliveCallback?) {
        guard let options = options as? [String: Any] else {
            callback?("", false)
            return
        }
        guard let url = options["url"] as? String else {
            callback?("", false)
            return
        }
        guard FileManager.default.fileExists(atPath: url) else {
            callback?("", false)
            return
        }
        let folderPath = (url as NSString).deletingLastPathComponent
        let asset = AVURLAsset(url: URL(fileURLWithPath: url))
        let width = ImageBrowserValue.int(options["width"])
        let height = ImageBrowserValue.int(options["height"])

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: width, height: height)
        generator.generateCGImageAsynchronously(for: CMTime(value: 0, timescale: 1)) { cgImage, _, error in
            // Retains the generator until the request completes; releasing it earlier cancels the request.
            _ = generator
            var saved = false
            let filePath = String(format: "%@/%f.jpg", folderPath, Date().timeIntervalSince1970)
            if error == nil, let cgImage,
               let data = UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.8) {
                saved = (try? data.write(to: URL(fileURLWithPath: filePath), options: .atomic)) != nil
            }
            DispatchQueue.main.async {
                callback?(saved ? filePath : "", false)
            }
        }
    }

    private func makeItem(img: [String: Any], url: String) -> ImageBrowserItem {
        let local = !url.hasPrefix("http")
        let thumbnailUrl = ImageBrowserValue.string(img["thumbnailUrl"])
        if ImageBrowserValue.bool(img["isVideo"]) {
            let item = ImageBrowserItem(isVideo: true)
            if img["auto_play"] != nil {
                item.autoPlayCount = ImageBrowserValue.bool(img["auto_play"]) ? 1 : 0
            } else {
                item.autoPlayCount = 1
            }
            if img["muted"] != nil {
                item.muted = ImageBrowserValue.bool(img["muted"])
            }
            item.videoURL = local ? URL(fileURLWithPath: url) : URL(string: url)
            item.loadThumbnail(from: thumbnailUrl)
            return item
        }

        let item = ImageBrowserItem(isVideo: false)
        if local {
            item.imagePath = url
        } else {
            item.imageURL = URL(string: url)
        }
        item.loadThumbnail(from: thumbnailUrl)
        if img["mask"] != nil {
            item.maskInfo = img["mask"] as? [String: Any]
        }
        if img["media_id"] != nil {
            item.mediaId = ImageBrowserValue.int(img["media_id"])
        }
        return item
    }
}

final class ImageBrowserItem {
    let isVideo: Bool
    var imageURL: URL?
    var imagePath: String?
    var videoURL: URL?
    var maskInfo: [String: Any]?
    var mediaId = 0
    var autoPlayCount = 0
    var muted = false
    var thumbImage: UIImage? {
        didSet { thumbObserver?(thumbImage) }
    }
    var thumbObserver: ((UIImage?) -> Void)?
    private var isLoadingFirstFrame = false

    init(isVideo: Bool) {
        self.isVideo = isVideo
    }

    func loadThumbnail(from thumbnailUrl: String) {
        guard !thumbnailUrl.isEmpty else { return }
        if thumbnailUrl.hasPrefix("http") {
            guard let url = URL(string: thumbnailUrl) else { return }
            let key = url.cacheKey
            Task { [weak self] in
                let image = try? await ImageCache.default.retrieveImageInDiskCache(forKey: key)
                if let image {
                    self?.thumbImage = image
                }
            }
        } else if let data = FileManager.default.contents(atPath: thumbnailUrl) {
            thumbImage = UIImage(data: data)
        }
    }

    func loadFirstFrameIfNeeded() {
        guard isVideo, thumbImage == nil, !isLoadingFirstFrame, let url = videoURL else { return }
        isLoadingFirstFrame = true
        Task { [weak self] in
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            generator.appliesPreferredTrackTransform = true
            let cgImage = try? await generator.image(at: .zero).image
            guard let self else { return }
            self.isLoadingFirstFrame = false
            if let cgImage, self.thumbImage == nil {
                self.thumbImage = UIImage(cgImage: cgImage)
            }
        }
    }
}

enum ImageBrowserValue {
    static func string(_ value: Any?) -> String {
        guard let value, !(value is NSNull) else { return "" }
        return "\(value)"
    }

    static func bool(_ value: Any?) -> Bool {
        (string(value) as NSString).boolValue
    }

    static func int(_ value: Any?) -> Int {
        (string(value) as NSString).integerValue
    }
}
