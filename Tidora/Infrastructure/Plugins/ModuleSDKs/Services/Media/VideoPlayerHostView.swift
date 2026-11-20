//
//  VideoPlayerHostView.swift
//  Tidora
//

import AVFoundation
import UIKit

final class VideoPlayerHostView: UIView {
    private let player = AVPlayer()
    private var playerLayer: AVPlayerLayer?
    private var endObserver: NSObjectProtocol?
    private var mutedFlag = false
    private var loop = false

    var onPrepare: (() -> Void)?
    var onReady: (() -> Void)?
    var onEnd: (() -> Void)?
    var onError: ((String) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        let layer = AVPlayerLayer(player: player)
        layer.videoGravity = .resizeAspect
        self.layer.addSublayer(layer)
        playerLayer = layer
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer?.frame = bounds
    }

    func configure(params: [String: Any]) {
        let urlString = (params["src"] as? String)
            ?? (params["url"] as? String)
            ?? ""
        mutedFlag = boolValue(params["muted"], default: false)
        loop = boolValue(params["loop"], default: false)
            || ((params["loops"] as? NSNumber)?.intValue ?? 0) < 0
        if let mode = params["objectFit"] as? String {
            playerLayer?.videoGravity = mode == "cover" ? .resizeAspectFill : .resizeAspect
        }
        guard !urlString.isEmpty else { return }
        let url: URL?
        if urlString.hasPrefix("http") {
            url = URL(string: urlString)
        } else {
            url = URL(fileURLWithPath: urlString)
        }
        guard let url else {
            onError?("invalid url")
            return
        }
        onPrepare?()
        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)
        player.isMuted = mutedFlag
        endObserver.map { NotificationCenter.default.removeObserver($0) }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: item,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.onEnd?()
            if self.loop {
                self.player.seek(to: .zero)
                self.player.play()
            }
        }
        onReady?()
        if boolValue(params["autoplay"], default: false) {
            play()
        }
    }

    func play() {
        player.play()
    }

    func pause() {
        player.pause()
    }

    func stop() {
        player.pause()
        player.seek(to: .zero)
    }

    func seek(seconds: Double, completion: ((Bool) -> Void)?) {
        let time = CMTime(seconds: seconds, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { finished in
            completion?(finished)
        }
    }

    deinit {
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
    }

    private func boolValue(_ value: Any?, default defaultValue: Bool) -> Bool {
        if let bool = value as? Bool { return bool }
        if let number = value as? NSNumber { return number.boolValue }
        if let string = value as? String { return (string as NSString).boolValue }
        return defaultValue
    }
}
