//
//  KFSvgaComment.swift
//  Tidora
//

import Foundation
import UIKit

@objc(KFSvgaComment)
public class KFSvgaComment: WXComponent {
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
        if let nested = attributes?["params"] as? [String: Any] {
            params = nested
        } else {
            params = Self.stringKeyed(attributes)
        }
    }

    @objc
    public override func loadView() -> UIView {
        let host = SVGAHostView(frame: .zero)
        host.onError = { [weak self] message in
            self?.fireEvent("event", params: ["detail": ["status": 6, "msg": message]])
        }
        host.onFinished = { [weak self] in
            self?.fireEvent("event", params: ["detail": ["status": 2]])
        }
        host.configure(params: params)
        return host
    }

    @objc
    public override func updateAttributes(_ attributes: [AnyHashable: Any] = [:]) {
        if let nested = attributes["params"] as? [String: Any] {
            params = nested
        } else {
            params.merge(Self.stringKeyed(attributes)) { _, new in new }
        }
        (view as? SVGAHostView)?.configure(params: params)
    }

    @objc func play() {
        (view as? SVGAHostView)?.play()
    }

    @objc func pause() {
        (view as? SVGAHostView)?.pause()
    }

    @objc func stop() {
        (view as? SVGAHostView)?.stop()
    }

    @objc(stepToFrame:andPlay:)
    func stepToFrame(_ frame: NSNumber, andPlay: NSNumber) {
        (view as? SVGAHostView)?.stepToFrame(frame.intValue, andPlay: andPlay.boolValue)
    }

    private static func stringKeyed(_ attributes: [AnyHashable: Any]?) -> [String: Any] {
        var result: [String: Any] = [:]
        guard let attributes else { return result }
        for (key, value) in attributes {
            if let stringKey = key as? String {
                result[stringKey] = value
            }
        }
        return result
    }
}
