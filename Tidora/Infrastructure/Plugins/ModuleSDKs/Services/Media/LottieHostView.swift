//
//  LottieHostView.swift
//  Tidora
//
//  UIKit host using lottie-ios 4.x (replaces legacy LOTAnimationView).
//

import Lottie
import UIKit

final class LottieHostView: UIView {
    private var animationView: LottieAnimationView?
    private var loadTask: URLSessionDataTask?
    private var hasPendingPlay = false
    private var pendingCompletion: LottieCompletionBlock?

    override init(frame: CGRect) {
        super.init(frame: frame)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func load(src: String, params: [String: Any]) {
        loadTask?.cancel()
        loadTask = nil
        hasPendingPlay = false
        pendingCompletion = nil
        animationView?.removeFromSuperview()

        let cache: AnimationCacheProvider? = params["cache"] == nil || Self.safeString(params["cache"]).boolValue
            ? LottieAnimationCache.shared
            : nil
        let isRemote = src.hasPrefix("http")
        let view = isRemote
            ? LottieAnimationView()
            : LottieAnimationView(filePath: src, animationCache: cache)
        applyStaticParams(params, to: view)
        install(view)

        if isRemote {
            guard let url = URL(string: src) else { return }
            loadTask = LottieAnimation.loadedFrom(url: url, closure: { [weak self, weak view] animation in
                guard let self, let view, self.animationView === view, let animation else { return }
                self.loadTask = nil
                view.animation = animation
                self.applyFrameParams(params, to: view)
                if self.hasPendingPlay {
                    let completion = self.pendingCompletion
                    self.hasPendingPlay = false
                    self.pendingCompletion = nil
                    view.play(completion: completion)
                }
            }, animationCache: cache)
        } else {
            applyFrameParams(params, to: view)
        }
    }

    func play(completion: LottieCompletionBlock?) {
        guard let animationView else { return }
        guard animationView.animation != nil else {
            hasPendingPlay = true
            pendingCompletion = completion
            return
        }
        animationView.play(completion: completion)
    }

    func pause() {
        hasPendingPlay = false
        pendingCompletion = nil
        animationView?.pause()
    }

    func stop() {
        hasPendingPlay = false
        pendingCompletion = nil
        animationView?.stop()
    }

    func setFrame(_ frame: Int) {
        animationView?.currentFrame = AnimationFrameTime(frame)
    }

    func setProgress(_ progress: CGFloat) {
        animationView?.currentProgress = progress
    }

    func setSpeed(_ speed: CGFloat) {
        animationView?.animationSpeed = speed
    }

    var isAnimationPlaying: Bool {
        animationView?.isAnimationPlaying ?? false
    }

    var animationDuration: TimeInterval {
        animationView?.animation?.duration ?? 0
    }

    /// Mirrors the reference `SAFESTRING` macro: nil / NSNull become "", everything else its description.
    static func safeString(_ value: Any?) -> NSString {
        guard let value, !(value is NSNull) else { return "" }
        return String(describing: value) as NSString
    }

    private func install(_ view: LottieAnimationView) {
        view.translatesAutoresizingMaskIntoConstraints = false
        addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: leadingAnchor),
            view.trailingAnchor.constraint(equalTo: trailingAnchor),
            view.topAnchor.constraint(equalTo: topAnchor),
            view.bottomAnchor.constraint(equalTo: bottomAnchor)
        ])
        animationView = view
    }

    /// Settings that do not need a loaded animation (applied in reference order).
    private func applyStaticParams(_ params: [String: Any], to view: LottieAnimationView) {
        // loops: <0 infinite (default -1), 0 once, n repeats. is_loop, applied later, overrides it.
        let loops = params["loops"] != nil ? Self.safeString(params["loops"]).integerValue : -1
        var isInfinite = loops < 0
        var repeatCount = Float(max(loops, 1))
        view.contentMode = .scaleAspectFit
        if params["contentMode"] != nil,
           let mode = UIView.ContentMode(rawValue: Self.safeString(params["contentMode"]).integerValue) {
            view.contentMode = mode
        }
        let autoReverse = params["repeatMode"] != nil && Self.safeString(params["repeatMode"]).integerValue == 2
        if params["is_loop"] != nil {
            isInfinite = Self.safeString(params["is_loop"]).boolValue
            if !isInfinite {
                repeatCount = 1
            }
        }
        switch (isInfinite, autoReverse) {
        case (true, true): view.loopMode = .autoReverse
        case (true, false): view.loopMode = .loop
        case (false, true): view.loopMode = .repeatBackwards(repeatCount)
        case (false, false): view.loopMode = repeatCount <= 1 ? .playOnce : .repeat(repeatCount)
        }
        if params["speed"] != nil {
            view.animationSpeed = CGFloat(Self.safeString(params["speed"]).floatValue)
        }
    }

    /// Settings that require the animation to be loaded.
    private func applyFrameParams(_ params: [String: Any], to view: LottieAnimationView) {
        if params["initFrame"] != nil {
            view.currentFrame = AnimationFrameTime(Self.safeString(params["initFrame"]).integerValue)
        }
        if params["progress"] != nil {
            view.currentProgress = CGFloat(Self.safeString(params["progress"]).floatValue)
        }
    }
}
