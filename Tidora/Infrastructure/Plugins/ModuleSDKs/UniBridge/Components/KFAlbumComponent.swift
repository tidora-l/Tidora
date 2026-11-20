//
//  KFAlbumComponent.swift
//  Tidora
//

import Foundation
import UIKit

@objc(KFAlbumComponent)
public class KFAlbumComponent: WXComponent {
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
        let host = AlbumPickerHostView(frame: .zero)
        host.onSend = { [weak self] items in
            self?.fireEvent("send", params: ["detail": ["album_selected_array": items]])
        }
        host.onPop = { [weak self] type in
            self?.fireEvent("pop", params: ["detail": ["type": type]])
        }
        host.onItem = { [weak self] info in
            self?.fireEvent("item", params: ["detail": info])
        }
        host.configure(params: params)
        return host
    }

    @objc
    public override func updateAttributes(_ attributes: [AnyHashable: Any] = [:]) {
        params.merge(Self.stringKeyed(attributes)) { _, new in new }
        (view as? AlbumPickerHostView)?.configure(params: params)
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
