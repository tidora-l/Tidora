//
//  SVGAHostView.swift
//  Tidora
//
//  Control surface aligned with KFSvgaComment. Requires `pod 'SVGAPlayer'` for real playback;
//  without the pod this view remains a compatible no-op shell.
//

import UIKit

#if canImport(SVGAPlayer)
import SVGAPlayer
#endif

final class SVGAHostView: UIView {
#if canImport(SVGAPlayer)
    private let player = SVGAPlayer()
    private let parser = SVGAParser()
#endif
    private var autoPlay = false

    var onError: ((String) -> Void)?
    var onFinished: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
#if canImport(SVGAPlayer)
        player.translatesAutoresizingMaskIntoConstraints = false
        addSubview(player)
        NSLayoutConstraint.activate([
            player.leadingAnchor.constraint(equalTo: leadingAnchor),
            player.trailingAnchor.constraint(equalTo: trailingAnchor),
            player.topAnchor.constraint(equalTo: topAnchor),
            player.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        player.delegate = self
#endif
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(params: [String: Any]) {
        autoPlay = boolValue(params["autoPlay"], default: false)
#if canImport(SVGAPlayer)
        if let loops = intValue(params["loops"]) {
            player.loops = Int32(loops)
        }
        if let clears = params["clearsAfterStop"] {
            player.clearsAfterStop = boolValue(clears, default: false)
        }
        guard let src = params["src"] as? String, !src.isEmpty else { return }
        if src.hasPrefix("http"), let url = URL(string: src) {
            parser.parse(with: url, completionBlock: { [weak self] videoItem in
                guard let self, let videoItem else { return }
                self.player.videoItem = videoItem
                if let frame = self.intValue(params["initFrame"]) {
                    self.player.step(toFrame: frame, andPlay: false)
                }
                if self.autoPlay {
                    self.play()
                }
            }, failureBlock: { [weak self] error in
                self?.onError?(error?.localizedDescription ?? "svga load failed")
            })
        } else if let data = try? Data(contentsOf: URL(fileURLWithPath: src)) {
            let key = (src as NSString).lastPathComponent
            parser.parse(with: data, cacheKey: key, completionBlock: { [weak self] videoItem in
                guard let self else { return }
                self.player.videoItem = videoItem
                if self.autoPlay {
                    self.play()
                }
            }, failureBlock: { [weak self] error in
                self?.onError?(error.localizedDescription)
            })
        }
#else
        AppLogger.info("SVGAHostView: SVGAPlayer pod not installed; src=\(params["src"] ?? "")")
#endif
    }

    func play() {
#if canImport(SVGAPlayer)
        player.startAnimation()
#endif
    }

    func pause() {
#if canImport(SVGAPlayer)
        player.pauseAnimation()
#endif
    }

    func stop() {
#if canImport(SVGAPlayer)
        player.stopAnimation()
#endif
    }

    func stepToFrame(_ frame: Int, andPlay: Bool) {
#if canImport(SVGAPlayer)
        player.step(toFrame: Int32(frame), andPlay: andPlay)
#endif
    }

    private func boolValue(_ value: Any?, default defaultValue: Bool) -> Bool {
        if let bool = value as? Bool { return bool }
        if let number = value as? NSNumber { return number.boolValue }
        if let string = value as? String { return (string as NSString).boolValue }
        return defaultValue
    }

    private func intValue(_ value: Any?) -> Int? {
        if let number = value as? NSNumber { return number.intValue }
        if let string = value as? String { return Int(string) }
        return nil
    }
}

#if canImport(SVGAPlayer)
extension SVGAHostView: SVGAPlayerDelegate {
    func svgaPlayerDidFinishedAnimation(_ player: SVGAPlayer!) {
        onFinished?()
    }
}
#endif
