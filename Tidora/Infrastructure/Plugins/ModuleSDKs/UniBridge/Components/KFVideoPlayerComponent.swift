//
//  KFVideoPlayerComponent.swift
//  Tidora
//

import Foundation
import UIKit

@objc(KFVideoPlayerComponent)
public class KFVideoPlayerComponent: WXComponent {
    private var params: [String: Any] = [:]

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
        params = Self.mergeParams(attributes)
    }

    @objc
    public override func loadView() -> UIView {
        let host = VideoPlayerHostView(frame: .zero)
        host.onPrepare = { [weak self] in
            self?.fireEvent("preparetoplay", params: [:])
        }
        host.onReady = { [weak self] in
            self?.fireEvent("readytoplay", params: [:])
        }
        host.onEnd = { [weak self] in
            self?.fireEvent("ended", params: [:])
        }
        host.onError = { [weak self] message in
            self?.fireEvent("error", params: ["message": message])
        }
        host.configure(params: params)
        return host
    }

    @objc
    public override func updateAttributes(_ attributes: [AnyHashable: Any] = [:]) {
        params.merge(Self.mergeParams(attributes)) { _, new in new }
        (view as? VideoPlayerHostView)?.configure(params: params)
    }

    @objc func play() {
        (view as? VideoPlayerHostView)?.play()
    }

    @objc func pause() {
        (view as? VideoPlayerHostView)?.pause()
    }

    @objc func stop() {
        (view as? VideoPlayerHostView)?.stop()
    }

    @objc(seek:callback:)
    func seek(_ options: NSDictionary?, callback: WXModuleCallback?) {
        let seconds = (options?["seconds"] as? NSNumber)?.doubleValue
            ?? (options?["time"] as? NSNumber)?.doubleValue
            ?? 0
        (view as? VideoPlayerHostView)?.seek(seconds: seconds) { finished in
            callback?(["code": finished ? "0" : "2"])
        }
    }

    private static func mergeParams(_ attributes: [AnyHashable: Any]?) -> [String: Any] {
        var result: [String: Any] = [:]
        guard let attributes else { return result }
        if let nested = attributes["params"] as? [String: Any] {
            result.merge(nested) { _, new in new }
        }
        for (key, value) in attributes {
            if let stringKey = key as? String, stringKey != "params" {
                result[stringKey] = value
            }
        }
        return result
    }
}
