//
//  KFLottieComponent.swift
//  Tidora
//

import Foundation
import UIKit

@objc(KFLottieComponent)
public class KFLottieComponent: WXComponent {
    private var params: [String: Any] = [:]
    private var shouldFireEvent = false
    private var isEventStep = false
    private var autoPlay = false
    private var completionBlock: ((Bool) -> Void)?

    private var hostView: LottieHostView? {
        view as? LottieHostView
    }

    @objc
    override init() {
        super.init()
    }

    @objc
    override init(
        ref: String,
        type: String,
        styles: [AnyHashable: Any]?,
        attributes: [AnyHashable: Any]? = nil,
        events: [Any]?,
        weexInstance: WXSDKInstance
    ) {
        super.init(
            ref: ref,
            type: type,
            styles: styles,
            attributes: attributes,
            events: events,
            weexInstance: weexInstance
        )
        if let nested = attributes?["params"] as? [String: Any] {
            params = nested
        }
    }

    @objc
    public override func loadView() -> UIView {
        let host = LottieHostView(frame: .zero)
        guard params["src"] != nil else { return host }
        host.load(src: LottieHostView.safeString(params["src"]) as String, params: params)
        applyComponentParams()
        return host
    }

    @objc
    public override func viewDidLoad() {
        super.viewDidLoad()
        completionBlock = { [weak self] _ in
            guard let self, self.shouldFireEvent else { return }
            self.fireEvent("event", params: ["detail": ["status": 4]])
        }
        if autoPlay {
            play("")
        }
    }

    @objc
    public override func addEvent(_ eventName: String) {
        if eventName == "event" {
            shouldFireEvent = true
        }
    }

    @objc
    public override func removeEvent(_ eventName: String) {
        if eventName == "event" {
            shouldFireEvent = false
        }
    }

    @objc
    public override func updateAttributes(_ attributes: [AnyHashable: Any] = [:]) {
        if let nested = attributes["params"] as? [String: Any] {
            params = nested
        }
    }

    @objc(play:)
    func play(_ src: Any?) {
        if let src = src as? String, !src.isEmpty {
            reloadAnimationView(src)
        }
        hostView?.play(completion: completionBlock)
        if shouldFireEvent {
            fireEvent("event", params: ["detail": ["status": 2]])
        }
    }

    @objc func pause() {
        hostView?.pause()
        if shouldFireEvent {
            fireEvent("event", params: ["detail": ["status": 3]])
        }
    }

    @objc func resume() {
        hostView?.play(completion: nil)
    }

    @objc func stop() {
        hostView?.stop()
    }

    @objc(setFrame:)
    func setFrame(_ frame: Any?) {
        hostView?.setFrame(LottieHostView.safeString(frame).integerValue)
    }

    @objc(setProgress:)
    func setProgress(_ progress: Any?) {
        hostView?.setProgress(CGFloat(LottieHostView.safeString(progress).floatValue))
    }

    @objc(setSpeed:)
    func setSpeed(_ speed: Any?) {
        hostView?.setSpeed(CGFloat(LottieHostView.safeString(speed).floatValue))
    }

    @objc(setEventStep:)
    func setEventStep(_ eventStep: Any?) {
        isEventStep = LottieHostView.safeString(eventStep).boolValue
    }

    @objc func isAnimationPlaying() -> NSNumber {
        NSNumber(value: hostView?.isAnimationPlaying ?? false)
    }

    @objc func animationDuration() -> NSNumber {
        NSNumber(value: hostView?.animationDuration ?? 0)
    }

    private func reloadAnimationView(_ src: String) {
        hostView?.load(src: src, params: params)
        applyComponentParams()
    }

    private func applyComponentParams() {
        if params["autoPlay"] != nil {
            autoPlay = LottieHostView.safeString(params["autoPlay"]).boolValue
        }
        if params["eventStep"] != nil {
            isEventStep = LottieHostView.safeString(params["eventStep"]).boolValue
        }
    }
}
