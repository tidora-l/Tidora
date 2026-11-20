import Foundation
import UIKit

@objc(KFOverlaySlotComponent)
public class KFOverlaySlotComponent: WXComponent {
    private var slotId = ""
    private var isMapped = false
    private var retryCount = 0
    private weak var mappedView: UIView?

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
        applySlotAttributes(attributes)
    }

    @objc
    public override func loadView() -> UIView {
        let view = UIView(frame: .zero)
        view.backgroundColor = .clear
        view.clipsToBounds = true
        view.isUserInteractionEnabled = true
        mappedView = view
        return view
    }

    @objc
    public override func viewDidLoad() {
        super.viewDidLoad()
        retryCount = 0
        registerIfPossible()
    }

    @objc
    public override func viewDidUnload() {
        unregisterIfNeeded()
        super.viewDidUnload()
    }

    @objc
    public override func updateAttributes(_ attributes: [AnyHashable: Any] = [:]) {
        super.updateAttributes(attributes)
        applySlotAttributes(attributes)
    }

    @objc
    public override func layoutDidFinish() {
        super.layoutDidFinish()
        registerIfPossible()
    }

    @objc
    func ensureRegistered() {
        if isMapped, OverlaySlotHub.shared.contains(slotId: slotId, view: view) {
            return
        }
        if isMapped {
            isMapped = false
        }
        registerIfPossible()
    }

    deinit {
        unregisterIfNeeded()
    }

    private func applySlotAttributes(_ attributes: [AnyHashable: Any]?) {
        guard let attributes else { return }
        let raw = attributes["slot-id"] ?? attributes["slotId"]
        guard let raw else { return }
        let next = "\(raw)"
        guard next != slotId else { return }
        unregisterIfNeeded()
        slotId = next
        retryCount = 0
        registerIfPossible()
    }

    private func registerIfPossible() {
        guard !isMapped, !slotId.isEmpty else { return }
        let target = mappedView ?? view
        if target.window == nil {
            scheduleRetry()
            return
        }
        OverlaySlotHub.shared.put(slotId: slotId, view: target)
        isMapped = true
        retryCount = 0
        fireEvent("slotready", params: [
            "detail": [
                "slotId": slotId
            ]
        ])
    }

    private func scheduleRetry() {
        guard !isMapped, retryCount < 30 else { return }
        retryCount += 1
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            self?.registerIfPossible()
        }
    }

    private func unregisterIfNeeded() {
        guard isMapped, !slotId.isEmpty else { return }
        OverlaySlotHub.shared.drop(slotId: slotId, view: mappedView ?? view)
        isMapped = false
    }
}
