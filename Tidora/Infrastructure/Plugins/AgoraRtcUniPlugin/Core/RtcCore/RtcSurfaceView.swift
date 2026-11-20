//
//  RtcSurfaceView.swift
//  RCTAgora
//
//  Created by LXH on 2020/4/15.
//  Copyright © 2020 Syan. All rights reserved.
//

import AgoraRtcKit
import Foundation
import UIKit

class RtcSurfaceView: UIView {
    private var surface: UIView
    private var canvas: AgoraRtcVideoCanvas
    private var connection: AgoraRtcConnection?
    private let captureLock = NSLock()
    private var captureInProgress = false
//    private weak var channel: AgoraRtcChannel?

    override init(frame: CGRect) {
        surface = UIView(frame: CGRect(origin: CGPoint(x: 0, y: 0), size: frame.size))
        canvas = AgoraRtcVideoCanvas()
        canvas.view = surface
        super.init(frame: frame)
        addSubview(surface)
        addObserver(self, forKeyPath: observerForKeyPath(), options: .new, context: nil)
    }

    func observerForKeyPath() -> String {
        return "frame"
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        canvas.view = nil
        removeObserver(self, forKeyPath: observerForKeyPath(), context: nil)
    }

    func setData(_ engine: AgoraRtcEngineKit, _ uid: UInt, _ connection: AgoraRtcConnection? = nil) {
        canvas.uid = uid
        self.connection = connection
        setupVideoCanvas(engine)
    }

    func resetVideoCanvas(_ engine: AgoraRtcEngineKit) {
        let canvas = AgoraRtcVideoCanvas()
        canvas.view = nil
        canvas.renderMode = self.canvas.renderMode
//        canvas.channelId = self.canvas.channelId
        canvas.uid = self.canvas.uid
        canvas.mirrorMode = self.canvas.mirrorMode

        if canvas.uid == 0 {
            engine.setupLocalVideo(canvas)
        } else {
            setupRemoteVideo(engine, canvas)
        }
    }

    private func setupVideoCanvas(_ engine: AgoraRtcEngineKit) {
        subviews.forEach {
            $0.removeFromSuperview()
        }
        surface = UIView(frame: CGRect(origin: CGPoint(x: 0, y: 0), size: bounds.size))
        addSubview(surface)
        canvas.view = surface
        if canvas.uid == 0 {
            engine.setupLocalVideo(canvas)
        } else {
            setupRemoteVideo(engine, canvas)
        }
    }

    private func setupRemoteVideo(_ engine: AgoraRtcEngineKit, _ canvas: AgoraRtcVideoCanvas) {
        if let connection = connection {
            engine.setupRemoteVideoEx(canvas, connection: connection)
        } else {
            engine.setupRemoteVideo(canvas)
        }
    }

    func setRenderMode(_ engine: AgoraRtcEngineKit, _ renderMode: UInt) {
        canvas.renderMode = AgoraVideoRenderMode(rawValue: renderMode)!
        setupRenderMode(engine)
    }

    func setMirrorMode(_ engine: AgoraRtcEngineKit, _ mirrorMode: UInt) {
        canvas.mirrorMode = AgoraVideoMirrorMode(rawValue: mirrorMode)!
        setupRenderMode(engine)
    }

    private func setupRenderMode(_ engine: AgoraRtcEngineKit) {
        if canvas.uid == 0 {
            engine.setLocalRenderMode(canvas.renderMode, mirror: canvas.mirrorMode)
        } else {
            engine.setRemoteRenderMode(canvas.uid, mode: canvas.renderMode, mirror: canvas.mirrorMode)
        }
    }

    override func observeValue(forKeyPath keyPath: String?, of _: Any?, change: [NSKeyValueChangeKey: Any]?, context _: UnsafeMutableRawPointer?) {
        if keyPath == observerForKeyPath() {
            if let rect = change?[.newKey] as? CGRect {
                surface.frame = CGRect(origin: CGPoint(x: 0, y: 0), size: rect.size)
            }
        }
    }

    func captureSnapshot(
        filePath: String,
        quality: Int,
        callback: @escaping ([String: Any]) -> Void
    ) {
        let trimmedPath = filePath.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedPath.isEmpty {
            callback(Self.captureError(code: "invalid_file_path", message: "Snapshot file path is empty"))
            return
        }

        let captureSize = surface.bounds.size
        if window == nil || bounds.width <= 0 || bounds.height <= 0 || captureSize.width <= 0 || captureSize.height <= 0 {
            callback(Self.captureError(code: "surface_not_ready", message: "RTC SurfaceView is not ready"))
            return
        }

        captureLock.lock()
        if captureInProgress {
            captureLock.unlock()
            callback(Self.captureError(code: "capture_in_progress", message: "Another snapshot is in progress"))
            return
        }
        captureInProgress = true
        captureLock.unlock()

        let jpegQuality = CGFloat(min(max(quality, 1), 100)) / 100.0
        let outputPath = trimmedPath

        DispatchQueue.main.async { [weak self] in
            guard let self = self else {
                callback(Self.captureError(code: "surface_not_ready", message: "RTC SurfaceView is not ready"))
                return
            }

            let size = self.surface.bounds.size
            if size.width <= 0 || size.height <= 0 {
                self.finishCapture()
                callback(Self.captureError(code: "surface_not_ready", message: "RTC SurfaceView is not ready"))
                return
            }

            let renderer = UIGraphicsImageRenderer(size: size)
            let image = renderer.image { _ in
                self.surface.drawHierarchy(in: CGRect(origin: .zero, size: size), afterScreenUpdates: true)
            }

            guard image.size.width > 0, image.size.height > 0 else {
                self.finishCapture()
                callback(Self.captureError(code: "bitmap_create_failed", message: "Unable to create snapshot bitmap"))
                return
            }

            let outputURL = URL(fileURLWithPath: outputPath)
            let parentURL = outputURL.deletingLastPathComponent()
            do {
                try FileManager.default.createDirectory(at: parentURL, withIntermediateDirectories: true, attributes: nil)
                guard let data = image.jpegData(compressionQuality: jpegQuality) else {
                    throw NSError(domain: "RtcSurfaceView", code: -1, userInfo: [NSLocalizedDescriptionKey: "Unable to encode snapshot JPEG"])
                }
                try data.write(to: outputURL, options: .atomic)
                callback([
                    "ok": 1,
                    "path": outputURL.path,
                    "width": Int(image.size.width * image.scale),
                    "height": Int(image.size.height * image.scale),
                    "luma": Self.calculateAverageLuma(image),
                    "timestamp": Int64(Date().timeIntervalSince1970 * 1000),
                ])
            } catch {
                try? FileManager.default.removeItem(at: outputURL)
                callback(Self.captureError(code: "snapshot_save_failed", message: error.localizedDescription))
            }

            self.finishCapture()
        }
    }

    private func finishCapture() {
        captureLock.lock()
        captureInProgress = false
        captureLock.unlock()
    }

    private static func captureError(code: String, message: String) -> [String: Any] {
        return ["ok": 0, "code": code, "message": message]
    }

    private static func calculateAverageLuma(_ image: UIImage) -> Int {
        guard let cgImage = image.cgImage else {
            return 0
        }

        let columns = 16
        let rows = 12
        let width = cgImage.width
        let height = cgImage.height
        guard width > 0, height > 0 else {
            return 0
        }

        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * width
        var pixels = [UInt8](repeating: 0, count: width * height * bytesPerPixel)
        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return 0
        }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var total = 0
        var count = 0
        for row in 0 ..< rows {
            let y = min(max(Int((Double(row) + 0.5) * Double(height) / Double(rows)), 0), height - 1)
            for column in 0 ..< columns {
                let x = min(max(Int((Double(column) + 0.5) * Double(width) / Double(columns)), 0), width - 1)
                let offset = (y * width + x) * bytesPerPixel
                let red = Int(pixels[offset])
                let green = Int(pixels[offset + 1])
                let blue = Int(pixels[offset + 2])
                total += (77 * red + 150 * green + 29 * blue) >> 8
                count += 1
            }
        }

        return count == 0 ? 0 : total / count
    }
}
