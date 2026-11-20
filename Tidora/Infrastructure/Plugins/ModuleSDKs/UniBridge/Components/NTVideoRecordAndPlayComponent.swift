//
//  NTVideoRecordAndPlayComponent.swift
//  Tidora
//

import Foundation
import UIKit

@objc(NTVideoRecordAndPlayComponent)
public class NTVideoRecordAndPlayComponent: WXComponent {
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
        params = Self.stringKeyed(attributes)
    }

    @objc
    public override func loadView() -> UIView {
        let host = RecordAndPlayHostView(frame: .zero)
        host.onEvent = { [weak self] name, detail in
            self?.fireEvent(name, params: ["detail": detail])
        }
        host.configure(params: params)
        return host
    }

    @objc func play() {
        (view as? RecordAndPlayHostView)?.play()
    }

    @objc func pause() {
        (view as? RecordAndPlayHostView)?.pause()
    }

    @objc func replay() {
        (view as? RecordAndPlayHostView)?.replay()
    }

    @objc(muted:)
    func muted(_ options: NSDictionary?) {
        let muted = (options?["muted"] as? NSNumber)?.boolValue
            ?? ((options?["muted"] as? String) as NSString?)?.boolValue
            ?? true
        (view as? RecordAndPlayHostView)?.setMuted(muted)
    }

    @objc(changeConfig:)
    func changeConfig(_ options: NSDictionary?) {
        params.merge((options as? [String: Any]) ?? [:]) { _, new in new }
        (view as? RecordAndPlayHostView)?.configure(params: params)
    }

    @objc func startRecord() {
        (view as? RecordAndPlayHostView)?.startRecord()
    }

    @objc func stopRecord() {
        (view as? RecordAndPlayHostView)?.stopRecord()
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

@objc(NTVideoReadAfterComponent)
public class NTVideoReadAfterComponent: NTVideoRecordAndPlayComponent {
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
    }
}
