import AgoraRtcKit
import AVFoundation
import Foundation
import UIKit

private let overlayAgoraSnapshotPollInterval: TimeInterval = 0.1
private let overlayAgoraSnapshotInitialDelay: TimeInterval = 0.65
private let overlayAgoraSnapshotMaxAttempts = 35

private let overlayAnimDuration: TimeInterval = 0.28
private let overlayPresentAnimDuration: TimeInterval = 0.35

private let overlayShieldContainerTag = 2008
private let overlayShieldPlateTag = 2009

private enum OverlayCode: Int {
    case noWindow = -1
    case attachFail = -2
    case hostDestroyed = -3
    case snapshotFail = -4
    case snapshotWriteFail = -5
    case noCameraPermission = -6
    case hostInvalid = -10
    case slotUnavailable = -11
}

private enum OverlayHostMode: Int {
    case inPage = 0
    case window = 1
    case slot = 2
}

private struct OverlayRtcLayer {
    let view: UIView
    let frame: CGRect
    let area: CGFloat
}

private final class OverlayShellView: UIView {
    weak var contentView: UIView?

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let content = contentView, let parent = content.superview else { return }
        if parent === self {
            content.frame = bounds
            return
        }
        // Content may live under the secure shield container inside the shell.
        if parent.superview === self {
            parent.frame = bounds
            content.frame = parent.bounds
            return
        }
        if let shield = parent.superview, shield.superview === self {
            shield.frame = bounds
            parent.frame = shield.bounds
            content.frame = parent.bounds
        }
    }
}

@objc(KFOverlayViewComponent)
public class KFOverlayViewComponent: WXComponent,
    UIGestureRecognizerDelegate,
    OverlaySlotObserving,
    AVCaptureVideoDataOutputSampleBufferDelegate {

    private static weak var activeOverlayForShield: KFOverlayViewComponent?
    /// True while JS wants the shield on; removeScreenShield clears it so snapshot will not auto-restore.
    private static var overlayScreenShieldWanted = false

    private var expanded = false
    private var pinned = false
    private var statusBarOffset = true
    private var draggable = false
    private var fullScreenRequested = false
    private var needCallback = false
    private var openAnimationMode = 0
    private var attachedToTopHost = false
    private var pendingInitialAttach = false
    private var isAnimating = false
    private var hasFiredAttached = false
    private var hasFiredSourceDetached = false
    private var isPanActive = false
    private var compactFrame = CGRect.zero
    /// Ignore stale :style origins right after a drag until JS writes back the dragend frame.
    private var suppressStylePositionSyncUntil: CFTimeInterval = 0
    private weak var originalSuperview: UIView?
    private var shellView: OverlayShellView?
    private var panGesture: UIPanGestureRecognizer?
    private var mockVideoHost: UIView?
    private var mockCaptureSession: AVCaptureSession?
    private var mockPreviewLayer: AVCaptureVideoPreviewLayer?
    private var mockVideoOutput: AVCaptureVideoDataOutput?
    private var mockVideoQueue: DispatchQueue?
    private var latestMockVideoFrame: UIImage?
    private var mockCameraIsFront = false
    private var mockCallVideoActive = false
    private var hostMode: OverlayHostMode = .inPage
    private weak var activeSlotView: UIView?
    private var activeSlotId: String?
    private var requestedSlotId: String?
    private var slotFrame = CGRect.zero
    private var suppressNextDragEnd = false
    private var doubleTapGesture: UITapGestureRecognizer?
    private var expandTapGesture: UITapGestureRecognizer?
    private var detailExpandEnabled = false

    // MARK: - Shield API used by ToolModule

    @objc
    public static func activeOverlayShieldTarget() -> UIView? {
        guard let comp = activeOverlayForShield else { return nil }
        if comp.attachedToTopHost, comp.shellView?.superview != nil {
            return comp.shellView
        }
        return nil
    }

    @objc
    public static func installActiveOverlayScreenShield() -> Bool {
        overlayScreenShieldWanted = true
        guard let comp = activeOverlayForShield else { return false }
        return comp.installScreenShieldOnShellAndHost()
    }

    @objc
    public static func forceUnwrapActiveOverlayScreenShield() -> Bool {
        activeOverlayForShield?.unwrapScreenShieldInShellIfNeeded() ?? false
    }

    @objc
    public static func restoreActiveOverlayScreenShieldIfNeeded() {
        guard overlayScreenShieldWanted, let comp = activeOverlayForShield else { return }
        _ = comp.installScreenShieldOnShellAndHost()
    }

    @objc
    public static func clearActiveOverlayScreenShieldRequest() {
        overlayScreenShieldWanted = false
        _ = activeOverlayForShield?.unwrapScreenShieldInShellIfNeeded()
    }

    @objc(unwrapAllOverlaySecureContainersInView:)
    public static func unwrapAllOverlaySecureContainersInView(_ root: UIView) -> Bool {
        _ = root
        return false
    }

    // MARK: - Lifecycle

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
        OverlaySlotHub.shared.addObserver(self)
        ensurePanGestureCreated()
        applyComponentAttributes(attributes)
    }

    deinit {
        unregisterAsActiveOverlayShieldTarget()
        OverlaySlotHub.shared.removeObserver(self)
        teardownMockCallVideo()
        if attachedToTopHost {
            fireFailed(.hostDestroyed, message: "HOST_DESTROYED")
        }
    }

    @objc
    public override func loadView() -> UIView {
        let view = UIView(frame: .zero)
        view.backgroundColor = .clear
        view.clipsToBounds = true
        view.layer.cornerRadius = 0
        view.layer.borderWidth = 0
        ensurePanGestureCreated()
        return view
    }

    @objc
    public override func viewDidLoad() {
        super.viewDidLoad()
        isViewFrameSyncWithCalculated = false
        pendingInitialAttach = true
    }

    @objc
    public override func updateAttributes(_ attributes: [AnyHashable: Any] = [:]) {
        super.updateAttributes(attributes)
        applyComponentAttributes(attributes)
        if pinned, attachedToTopHost {
            installPanGestureIfNeeded()
        }
    }

    @objc
    public override func layoutDidFinish() {
        super.layoutDidFinish()
        applyComponentAttributes(attributes)

        if isAnimating {
            return
        }

        if pendingInitialAttach {
            pendingInitialAttach = false
            if pinned {
                enterPinnedWindowMode()
            } else {
                enterUnpinnedInPageMode()
            }
            return
        }

        if !pinned {
            // In-page mode: follow Weex layout and stay at the bottom of the parent view.
            isViewFrameSyncWithCalculated = true
            ensureInPageBackgroundOrdering()
            return
        }

        isViewFrameSyncWithCalculated = false
        if !attachedToTopHost {
            enterPinnedWindowMode()
            return
        }

        syncShellFrameFromStyleIfNeeded()
        syncContentToShell()
        applyManagedFrameIfNeeded()
        layoutMockVideoHostIfNeeded()
        bringShellToFront()
        installPanGestureIfNeeded()
        checkAndFireSourceDetachedIfNeeded()
    }

    // MARK: - Exported methods

    @objc(setHost:)
    func setHost(_ params: NSDictionary?) {
        runOnMainThread { [self] in
            let options = (params as? [AnyHashable: Any]) ?? [:]
            let mode = String(describing: options["mode"] ?? "")
            if mode.isEmpty {
                fireHostFailed(.hostInvalid, hostId: "", message: "INVALID_MODE")
                return
            }
            if mode == "window" {
                requestedSlotId = nil
                moveHostToWindow(reason: "setHost", notify: true)
                return
            }
            if mode == "slot" {
                let hostId = String(describing: options["hostId"] ?? "")
                if hostId.isEmpty {
                    fireHostFailed(.hostInvalid, hostId: "", message: "MISSING_HOST_ID")
                    return
                }
                requestedSlotId = hostId
                slotFrame = rectFromFrameParams(options["frame"])
                moveHostToSlot(hostId, reason: "setHost", notify: true)
                return
            }
            fireHostFailed(.hostInvalid, hostId: "", message: "INVALID_MODE")
        }
    }

    @objc(bringToFront:)
    func bringToFront(_ params: NSDictionary?) {
        runOnMainThread { [self] in
            bringShellToFront()
        }
    }

    /// Captures the composited overlay (video layers + UI layer) and replies with a local file path.
    @objc(takeSnapshot:callback:)
    func takeSnapshot(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        runOnMainThread { [self] in
            let opts = options as? [AnyHashable: Any]
            let candidate: UIView?
            if attachedToTopHost, let shell = shellView, shell.superview != nil {
                candidate = shell
            } else {
                candidate = view
            }
            guard let target = candidate, target.bounds.width >= 1, target.bounds.height >= 1 else {
                invokeSnapshotFailCallback(callback, message: "SNAPSHOT_FAIL")
                return
            }

            layoutMockVideoHostIfNeeded()

            // Always unwrap for a real frame; only re-install if the shield is still wanted.
            let hadShield = hasScreenShieldInShell()
            if hadShield {
                unwrapScreenShieldInShellIfNeeded()
                target.setNeedsLayout()
                target.layoutIfNeeded()
            }

            if mockCallVideoActive {
                if let mockFrame = latestMockVideoFrame {
                    composeSnapshotWithVideos(
                        remote: mockFrame,
                        local: nil,
                        remoteRect: .zero,
                        localRect: .zero,
                        mirrorLocalPip: false,
                        target: target,
                        options: opts,
                        hadShield: hadShield,
                        callback: callback
                    )
                    return
                }
                deliverSnapshot(
                    captureOverlayUIImage(from: target) ?? OverlaySnapshotImaging.composeSnapshotImage(from: target),
                    options: opts,
                    hadShield: hadShield,
                    callback: callback
                )
                return
            }

            fetchRtcVideoSnapshotsForCompose(root: target, options: opts) { [self] remoteVideo, localVideo, remoteRect, localRect, mirror in
                DispatchQueue.main.async { [self] in
                    if remoteVideo != nil || localVideo != nil {
                        composeSnapshotWithVideos(
                            remote: remoteVideo,
                            local: localVideo,
                            remoteRect: remoteRect,
                            localRect: localRect,
                            mirrorLocalPip: mirror,
                            target: target,
                            options: opts,
                            hadShield: hadShield,
                            callback: callback
                        )
                        return
                    }
                    if hasVisibleRtcVideo(in: target) {
                        invokeSnapshotFailCallback(callback, message: "SNAPSHOT_FAIL")
                        return
                    }
                    deliverSnapshot(
                        captureOverlayUIImage(from: target) ?? OverlaySnapshotImaging.composeSnapshotImage(from: target),
                        options: opts,
                        hadShield: hadShield,
                        callback: callback
                    )
                }
            }
        }
    }

    @objc(startMockCallVideo:callback:)
    func startMockCallVideo(_ options: NSDictionary?, callback: WXModuleKeepAliveCallback?) {
        runOnMainThread { [self] in
            let status = AVCaptureDevice.authorizationStatus(for: .video)
            let startBlock = { [self] in
                do {
                    try setupMockCallVideoSession()
                } catch {
                    callback?([
                        "code": OverlayCode.snapshotFail.rawValue,
                        "msg": error.localizedDescription.isEmpty ? "MOCK_START_FAIL" : error.localizedDescription
                    ], false)
                    return
                }
                mockCallVideoActive = true
                callback?(["code": 0, "msg": "OK"], false)
            }

            if status == .authorized {
                startBlock()
                return
            }
            if status == .notDetermined {
                AVCaptureDevice.requestAccess(for: .video) { granted in
                    DispatchQueue.main.async {
                        if !granted {
                            callback?([
                                "code": OverlayCode.noCameraPermission.rawValue,
                                "msg": "NO_CAMERA_PERMISSION"
                            ], false)
                            return
                        }
                        startBlock()
                    }
                }
                return
            }
            callback?([
                "code": OverlayCode.noCameraPermission.rawValue,
                "msg": "NO_CAMERA_PERMISSION"
            ], false)
        }
    }

    @objc(stopMockCallVideo:)
    func stopMockCallVideo(_ options: NSDictionary?) {
        runOnMainThread { [self] in
            teardownMockCallVideo()
        }
    }

    // MARK: - Slot observer

    func overlaySlotDidDrop(slotId: String, view: UIView) {
        if hostMode != .slot {
            return
        }
        if let activeSlotId, !activeSlotId.isEmpty, activeSlotId != slotId {
            return
        }
        if let activeSlotView, activeSlotView !== view {
            return
        }
        moveHostToWindow(reason: "slot_destroyed", notify: true)
    }

    // MARK: - Attributes

    private func applyComponentAttributes(_ attributes: [AnyHashable: Any]?) {
        guard let attributes, !attributes.isEmpty else { return }

        var pinnedChanged = false
        if let value = attributes["pinned"] {
            let newPinned = boolValue(value, default: false)
            if newPinned != pinned {
                pinned = newPinned
                pinnedChanged = true
            }
        }

        if let value = attributes["status-bar-offset"] ?? attributes["statusBarOffset"] {
            statusBarOffset = boolValue(value, default: true)
        }

        if let value = attributes["draggable"] {
            draggable = boolValue(value, default: false)
            updatePanGestureEnabled()
        }

        if let value = attributes["detailExpandEnabled"] ?? attributes["detail-expand-enabled"] {
            detailExpandEnabled = boolValue(value, default: false)
            updateExpandTapGestureEnabled()
        }

        if let value = attributes["need-callback"] ?? attributes["needCallback"] {
            needCallback = boolValue(value, default: false)
        }

        if let value = attributes["full-screen"] ?? attributes["fullScreen"] {
            let newFullScreen = boolValue(value, default: false)
            if newFullScreen != fullScreenRequested {
                fullScreenRequested = newFullScreen
                applyFullScreenAttributeIfNeeded()
                updateExpandTapGestureEnabled()
            }
        }

        if let value = attributes["open-animation-mode"] ?? attributes["openAnimationMode"] {
            openAnimationMode = integerValue(value, default: 0)
        }

        if pinnedChanged {
            applyPinnedState()
        }
    }

    private func boolValue(_ value: Any?, default defaultValue: Bool) -> Bool {
        guard let value, !(value is NSNull) else { return defaultValue }
        if let number = value as? NSNumber {
            return number.boolValue
        }
        if let string = value as? String {
            let lower = string.lowercased()
            if lower == "true" || lower == "1" { return true }
            if lower == "false" || lower == "0" { return false }
        }
        return defaultValue
    }

    private func integerValue(_ value: Any?, default defaultValue: Int) -> Int {
        guard let value, !(value is NSNull) else { return defaultValue }
        if let number = value as? NSNumber {
            return number.intValue
        }
        if let string = value as? String {
            return (string as NSString).integerValue
        }
        return defaultValue
    }

    private func doubleValue(_ value: Any?, default defaultValue: CGFloat) -> CGFloat {
        guard let value, !(value is NSNull) else { return defaultValue }
        if let number = value as? NSNumber {
            return CGFloat(number.doubleValue)
        }
        if let string = value as? String {
            return CGFloat((string as NSString).doubleValue)
        }
        return defaultValue
    }

    private func applyPinnedState() {
        runOnMainThread { [self] in
            if hostMode == .slot {
                updatePanGestureEnabled()
                applyFullScreenAttributeIfNeeded()
                return
            }
            if pinned {
                if hostMode != .window {
                    moveHostToWindow(reason: "pinned", notify: true)
                } else {
                    enterPinnedWindowMode()
                }
                return
            }
            enterUnpinnedInPageMode()
        }
    }

    private func applyFullScreenAttributeIfNeeded() {
        runOnMainThread { [self] in
            if !isManagedHostAttached || isAnimating {
                return
            }
            if fullScreenRequested, !expanded {
                animateToFullScreen(true)
            } else if !fullScreenRequested, expanded {
                animateToFullScreen(false)
            }
        }
    }

    // MARK: - Full screen animation

    private func animateToFullScreen(_ fullScreen: Bool) {
        if fullScreen {
            if expanded || isAnimating {
                return
            }
            guard let hostView = currentHostView() ?? topHostView() else {
                fireFailed(.noWindow, message: "NO_WINDOW")
                return
            }
            if !isManagedHostAttached {
                attachViewToTopHostIfNeeded()
            }
            guard let shell = shellView else {
                fireFailed(.attachFail, message: "ATTACH_FAIL")
                return
            }

            let toFrame = fullScreenFrame(in: hostView)
            compactFrame = shell.frame

            isAnimating = true
            updatePanGestureEnabled()
            fireSizeChanged(expanded: true, type: 0)

            let finish = { [self] in
                shell.frame = toFrame
                syncContentToShell()
                expanded = true
                isAnimating = false
                updatePanGestureEnabled()
                fireSizeChanged(expanded: true, type: 1)
                if pinned { bringShellToFront() }
            }

            if openAnimationMode == 1 {
                shell.frame = offScreenFullFrame(in: hostView, matching: toFrame)
                syncContentToShell()
                UIView.animate(withDuration: overlayPresentAnimDuration, delay: 0, options: .curveEaseOut, animations: { [self] in
                    shell.frame = toFrame
                    syncContentToShell()
                }, completion: { _ in finish() })
                return
            }

            UIView.animate(withDuration: overlayAnimDuration, delay: 0, options: .curveEaseInOut, animations: { [self] in
                shell.frame = toFrame
                syncContentToShell()
            }, completion: { _ in finish() })
            return
        }

        if !expanded || isAnimating {
            return
        }
        guard let hostView = currentHostView() ?? topHostView(), let shell = shellView else {
            return
        }

        var targetCompact = compactFrame
        if targetCompact.isEmpty {
            targetCompact = resolvedCompactFrame(in: hostView)
        }

        isAnimating = true
        updatePanGestureEnabled()
        fireSizeChanged(expanded: false, type: 0)

        let finish = { [self] in
            shell.frame = targetCompact
            syncContentToShell()
            compactFrame = targetCompact
            expanded = false
            isAnimating = false
            installPanGestureIfNeeded()
            fireSizeChanged(expanded: false, type: 1)
            if pinned { bringShellToFront() }
        }

        if openAnimationMode == 1 {
            let dismissFrame = offScreenFullFrame(in: hostView, matching: fullScreenFrame(in: hostView))
            UIView.animate(withDuration: overlayPresentAnimDuration, delay: 0, options: .curveEaseIn, animations: { [self] in
                shell.frame = dismissFrame
                syncContentToShell()
            }, completion: { _ in finish() })
            return
        }

        UIView.animate(withDuration: overlayAnimDuration, delay: 0, options: .curveEaseInOut, animations: { [self] in
            shell.frame = targetCompact
            syncContentToShell()
        }, completion: { _ in finish() })
    }

    // MARK: - Host / setHost

    private var isManagedHostAttached: Bool {
        attachedToTopHost && shellView?.superview != nil
    }

    private func currentHostView() -> UIView? {
        if hostMode == .slot, let activeSlotView {
            return activeSlotView
        }
        if hostMode == .window {
            return topHostView()
        }
        return shellView?.superview
    }

    private func rectFromFrameParams(_ frameValue: Any?) -> CGRect {
        guard let frame = frameValue as? [AnyHashable: Any] else { return .zero }
        let x = doubleValue(frame["x"], default: 0)
        let y = doubleValue(frame["y"], default: 0)
        var w = doubleValue(frame["w"], default: 0)
        var h = doubleValue(frame["h"], default: 0)
        if w <= 0 {
            w = doubleValue(frame["width"], default: 0)
        }
        if h <= 0 {
            h = doubleValue(frame["height"], default: 0)
        }
        return CGRect(x: x, y: y, width: w, height: h)
    }

    private func moveHostToSlot(_ slotId: String, reason: String, notify: Bool) {
        guard let slotView = OverlaySlotHub.shared.resolve(slotId: slotId) else {
            fireHostFailed(.slotUnavailable, hostId: slotId, message: "SLOT_UNAVAILABLE")
            return
        }
        ensureShellView()
        guard let shell = shellView else {
            fireHostFailed(.attachFail, hostId: slotId, message: "ATTACH_FAIL")
            return
        }
        let contentView = view

        if originalSuperview == nil, let parent = contentView.superview,
           !isContentHostedInShell(contentView), parent !== slotView {
            originalSuperview = parent
        }
        if !isContentHostedInShell(contentView) {
            contentView.removeFromSuperview()
            (screenShieldContentHostInShell() ?? shell).addSubview(contentView)
        }

        var targetFrame = targetCompactFrame(in: slotView, preferSlotFrame: slotFrame)
        if let parent = shell.superview, parent !== slotView {
            targetFrame = parent.convert(shell.frame, to: slotView)
            if !slotFrame.isEmpty {
                targetFrame = slotFrame
            }
        } else if !slotFrame.isEmpty {
            targetFrame = slotFrame
        }

        if expanded || fullScreenRequested {
            targetFrame = fullScreenFrame(in: slotView)
        } else if !slotFrame.isEmpty {
            let slotBounds = slotView.bounds
            if slotFrame.width >= slotBounds.width - 1, slotFrame.height >= slotBounds.height - 1 {
                targetFrame = fullScreenFrame(in: slotView)
                expanded = true
            }
        }

        shell.removeFromSuperview()
        shell.autoresizingMask = []
        slotView.addSubview(shell)
        shell.frame = targetFrame
        compactFrame = targetFrame

        hostMode = .slot
        activeSlotView = slotView
        activeSlotId = slotId
        attachedToTopHost = true
        registerAsActiveOverlayShieldTarget()
        isViewFrameSyncWithCalculated = false
        syncContentToShell()
        installPanGestureIfNeeded()
        updatePanGestureEnabled()
        ensureDoubleTapGestureIfNeeded()
        layoutMockVideoHostIfNeeded()

        if !hasFiredAttached {
            hasFiredAttached = true
            fireAttached(frame: shell.frame)
            fireSizeChanged(expanded: expanded, type: 1)
        }
        if notify {
            fireHostChange(mode: "slot", hostId: slotId, reason: reason)
        }
    }

    private func moveHostToWindow(reason: String, notify: Bool) {
        guard let hostView = topHostView() else {
            fireHostFailed(.noWindow, hostId: activeSlotId ?? "", message: "NO_WINDOW")
            return
        }
        ensureShellView()
        guard let shell = shellView else {
            fireHostFailed(.attachFail, hostId: activeSlotId ?? "", message: "ATTACH_FAIL")
            return
        }

        var targetFrame: CGRect
        if let parent = shell.superview {
            targetFrame = parent.convert(shell.frame, to: hostView)
        } else {
            targetFrame = resolvedCompactFrame(in: hostView)
        }
        if expanded || fullScreenRequested {
            targetFrame = fullScreenFrame(in: hostView)
        } else {
            let styleFrame = self.styleFrame(in: hostView)
            if !styleFrame.isEmpty {
                targetFrame = styleFrame
            } else if !compactFrame.isEmpty {
                targetFrame = compactFrame
            }
        }

        if shell.superview !== hostView {
            shell.removeFromSuperview()
            shell.autoresizingMask = []
            hostView.addSubview(shell)
        }
        shell.frame = targetFrame
        if !expanded, !fullScreenRequested {
            compactFrame = targetFrame
        }

        hostMode = .window
        activeSlotView = nil
        activeSlotId = nil
        requestedSlotId = nil
        attachedToTopHost = true
        registerAsActiveOverlayShieldTarget()
        isViewFrameSyncWithCalculated = false
        syncContentToShell()
        bringShellToFront()
        installPanGestureIfNeeded()
        updatePanGestureEnabled()
        ensureDoubleTapGestureIfNeeded()
        layoutMockVideoHostIfNeeded()

        if !hasFiredAttached {
            hasFiredAttached = true
            fireAttached(frame: shell.frame)
            fireSizeChanged(expanded: expanded, type: 1)
        }
        if notify {
            fireHostChange(mode: "window", hostId: "", reason: reason)
        }
    }

    private func targetCompactFrame(in hostView: UIView, preferSlotFrame slotFrame: CGRect) -> CGRect {
        if !slotFrame.isEmpty {
            return slotFrame
        }
        return resolvedCompactFrame(in: hostView)
    }

    // MARK: - Expand tap (detail mini window corner)

    private func expandHitZoneSize(for bounds: CGRect) -> CGFloat {
        max(48, min(bounds.width, bounds.height) * 0.28)
    }

    private func isPointInExpandZone(_ pointInShell: CGPoint) -> Bool {
        guard let shell = shellView, detailExpandEnabled else { return false }
        let bounds = shell.bounds
        if bounds.isEmpty {
            return false
        }
        let zone = expandHitZoneSize(for: bounds)
        return pointInShell.x >= bounds.width - zone && pointInShell.y >= bounds.height - zone
    }

    private func isTouchInExpandZone(_ touch: UITouch, in view: UIView) -> Bool {
        guard detailExpandEnabled, let shell = shellView else { return false }
        let point = touch.location(in: view)
        return isPointInExpandZone(shell.convert(point, from: view))
    }

    private func ensureExpandTapGestureIfNeeded() {
        if expandTapGesture == nil {
            let tap = UITapGestureRecognizer(target: self, action: #selector(handleExpandTap(_:)))
            tap.cancelsTouchesInView = false
            tap.delegate = self
            expandTapGesture = tap
        }
        guard let expandTap = expandTapGesture else { return }
        if let doubleTapGesture {
            expandTap.require(toFail: doubleTapGesture)
        }
        if let shell = shellView, isManagedHostAttached,
           !(shell.gestureRecognizers?.contains(expandTap) ?? false) {
            shell.addGestureRecognizer(expandTap)
        }
        updateExpandTapGestureEnabled()
    }

    private func updateExpandTapGestureEnabled() {
        expandTapGesture?.isEnabled = detailExpandEnabled && !expanded && !fullScreenRequested && isManagedHostAttached
    }

    @objc
    private func handleExpandTap(_ gesture: UITapGestureRecognizer) {
        if gesture.state != .recognized || !detailExpandEnabled {
            return
        }
        if expanded || fullScreenRequested {
            return
        }
        if !isPointInExpandZone(gesture.location(in: shellView)) {
            return
        }
        fireEvent("expandclick", params: ["detail": [String: Any]()])
    }

    // MARK: - Double tap

    private func ensureDoubleTapGestureIfNeeded() {
        if doubleTapGesture == nil {
            let tap = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
            tap.numberOfTapsRequired = 2
            tap.cancelsTouchesInView = false
            tap.delegate = self
            doubleTapGesture = tap
        }
        guard let shell = shellView, isManagedHostAttached, let doubleTap = doubleTapGesture else {
            return
        }
        if !(shell.gestureRecognizers?.contains(doubleTap) ?? false) {
            shell.addGestureRecognizer(doubleTap)
        }
    }

    @objc
    private func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
        if gesture.state != .recognized {
            return
        }
        suppressNextDragEnd = true
        fireEvent("doubletap", params: [
            "detail": ["hostId": activeSlotId ?? ""]
        ])
    }

    // MARK: - Drag

    private func ensurePanGestureCreated() {
        if panGesture != nil {
            return
        }
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePanGesture(_:)))
        pan.cancelsTouchesInView = false
        pan.delaysTouchesBegan = false
        pan.delegate = self
        panGesture = pan
    }

    private func installPanGestureIfNeeded() {
        ensurePanGestureCreated()
        guard let pan = panGesture, let shell = shellView, let hostView = currentHostView(), isManagedHostAttached else {
            return
        }
        if let currentHost = pan.view, currentHost !== hostView {
            currentHost.removeGestureRecognizer(pan)
        }
        if shell.gestureRecognizers?.contains(pan) ?? false {
            shell.removeGestureRecognizer(pan)
        }
        if pan.view !== hostView {
            hostView.addGestureRecognizer(pan)
        }
        updatePanGestureEnabled()
        ensureExpandTapGestureIfNeeded()
    }

    private func removePanGestureIfNeeded() {
        guard let pan = panGesture else { return }
        pan.view?.removeGestureRecognizer(pan)
        if let shell = shellView, shell.gestureRecognizers?.contains(pan) ?? false {
            shell.removeGestureRecognizer(pan)
        }
    }

    private func updatePanGestureEnabled() {
        panGesture?.isEnabled = isManagedHostAttached && draggable && !expanded && !isAnimating
    }

    public func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer === expandTapGesture {
            return detailExpandEnabled && !expanded && !fullScreenRequested && isManagedHostAttached
        }
        if gestureRecognizer !== panGesture {
            return true
        }
        return draggable && !expanded && !isAnimating && isManagedHostAttached
    }

    public func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        gestureRecognizer === panGesture || otherGestureRecognizer === panGesture
    }

    public func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        if gestureRecognizer === expandTapGesture {
            guard let shell = shellView else { return false }
            return isPointInExpandZone(touch.location(in: shell))
        }
        guard let pan = panGesture, gestureRecognizer === pan, pan.isEnabled else {
            return true
        }
        guard let shell = shellView, let hostView = pan.view, shell.superview === hostView else {
            return false
        }
        if isTouchInExpandZone(touch, in: hostView) {
            return false
        }
        return shell.frame.contains(touch.location(in: hostView))
    }

    @objc
    private func handlePanGesture(_ gesture: UIPanGestureRecognizer) {
        guard let shell = shellView, draggable, !expanded, !isAnimating, isManagedHostAttached else {
            return
        }
        guard let hostView = currentHostView() else {
            return
        }

        if gesture.state == .began {
            isPanActive = true
        }

        // Began/Changed/Ended consume translation; Failed does not move the shell.
        if gesture.state == .began || gesture.state == .changed || gesture.state == .ended {
            let translation = gesture.translation(in: hostView)
            var frame = shell.frame
            frame.origin.x += translation.x
            frame.origin.y += translation.y

            let bounds = hostView.bounds
            frame.origin.x = max(bounds.minX, min(frame.origin.x, bounds.maxX - frame.width))
            frame.origin.y = max(bounds.minY, min(frame.origin.y, bounds.maxY - frame.height))

            shell.frame = frame
            compactFrame = frame
            syncContentToShell()
            gesture.setTranslation(.zero, in: hostView)
        }

        if gesture.state == .ended || gesture.state == .cancelled {
            if suppressNextDragEnd {
                suppressNextDragEnd = false
            } else {
                let styleFrame = styleSpaceFrame(fromHostFrame: shell.frame)
                if needCallback {
                    fireEvent("dragend", params: [
                        "detail": ["frame": framePayload(styleFrame)]
                    ])
                }
                suppressStylePositionSyncUntil = CACurrentMediaTime() + 0.4
            }
        }

        if gesture.state == .ended || gesture.state == .cancelled || gesture.state == .failed {
            isPanActive = false
        }
    }

    // MARK: - Attach / Frame

    private func ensureShellView() {
        if let shell = shellView {
            shell.contentView = view
            return
        }
        let shell = OverlayShellView(frame: .zero)
        shell.backgroundColor = .clear
        shell.clipsToBounds = true
        shell.layer.cornerRadius = 0
        shell.layer.borderWidth = 0
        shell.contentView = view
        shellView = shell
    }

    private func syncContentToShell() {
        guard let shell = shellView, isContentHostedInShell(view) else {
            layoutMockVideoHostIfNeeded()
            return
        }
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        if view.frame != shell.bounds {
            view.frame = shell.bounds
        }
        layoutMockVideoHostIfNeeded()
    }

    private func attachViewToTopHostIfNeeded() {
        if pinned {
            enterPinnedWindowMode()
        } else {
            enterUnpinnedInPageMode()
        }
    }

    private func enterPinnedWindowMode() {
        isViewFrameSyncWithCalculated = false
        isPanActive = false
        ensureShellAttachedToHost()
        bringShellToFront()
        installPanGestureIfNeeded()
        updatePanGestureEnabled()
        ensureDoubleTapGestureIfNeeded()
        applyFullScreenAttributeIfNeeded()
        checkAndFireSourceDetachedIfNeeded()
    }

    /// Back to the bottom of the Weex parent; content keeps its :style frame and page siblings stay above it.
    private func enterUnpinnedInPageMode() {
        let contentView = view
        let shell = shellView

        removePanGestureIfNeeded()
        isPanActive = false
        expanded = false

        guard let pageParent = originalSuperview else {
            // Without the original parent, keep the content visible but never intercept touches.
            shell?.isUserInteractionEnabled = false
            contentView.isUserInteractionEnabled = false
            return
        }

        // Keep the current size; unpin only changes the hierarchy and never grows to the full page.
        var targetFrame = calculatedFrame
        if targetFrame.isEmpty, let shell, let parent = shell.superview {
            targetFrame = parent.convert(shell.frame, to: pageParent)
        }
        if targetFrame.isEmpty, !compactFrame.isEmpty {
            if let hostView = topHostView() {
                targetFrame = hostView.convert(compactFrame, to: pageParent)
            } else {
                targetFrame = compactFrame
            }
        }
        if targetFrame.isEmpty {
            targetFrame = contentView.bounds.width > 1 ? contentView.frame : CGRect(x: 0, y: 0, width: 82, height: 82)
            if let parent = contentView.superview, parent !== pageParent {
                targetFrame = parent.convert(contentView.frame, to: pageParent)
            }
        }

        unwrapScreenShieldInShellIfNeeded()
        unregisterAsActiveOverlayShieldTarget()
        if let shell, contentView.superview === shell {
            contentView.removeFromSuperview()
        }
        shell?.removeFromSuperview()

        if contentView.superview !== pageParent {
            contentView.removeFromSuperview()
        }
        pageParent.insertSubview(contentView, at: 0)

        contentView.frame = targetFrame
        contentView.isHidden = false
        contentView.alpha = 1
        contentView.isUserInteractionEnabled = true
        isViewFrameSyncWithCalculated = true
        attachedToTopHost = false
        hostMode = .inPage
        updatePanGestureEnabled()
    }

    private func ensureInPageBackgroundOrdering() {
        let contentView = view
        guard let pageParent = originalSuperview, !pinned, !attachedToTopHost else {
            return
        }
        if contentView.superview !== pageParent {
            contentView.removeFromSuperview()
            pageParent.insertSubview(contentView, at: 0)
        } else if pageParent.subviews.first !== contentView {
            pageParent.insertSubview(contentView, at: 0)
        }

        let calc = calculatedFrame
        if !calc.isEmpty, !framesEqualApprox(contentView.frame, calc) {
            contentView.frame = calc
        }
        contentView.isHidden = false
        contentView.alpha = 1
    }

    /// Ensures the shell is mounted on the window host and carries the content (pinned=true).
    private func ensureShellAttachedToHost() {
        let contentView = view
        guard let hostView = topHostView() else {
            fireFailed(.noWindow, message: "NO_WINDOW")
            return
        }

        let wasAttached = attachedToTopHost
        ensureShellView()
        guard let shell = shellView else {
            fireFailed(.attachFail, message: "ATTACH_FAIL")
            return
        }

        if originalSuperview == nil, let parent = contentView.superview,
           !isContentHostedInShell(contentView), parent !== hostView {
            originalSuperview = parent
        }

        if !isContentHostedInShell(contentView) {
            contentView.removeFromSuperview()
            (screenShieldContentHostInShell() ?? shell).addSubview(contentView)
        }

        // Prefer the frame computed from Weex :style so a stale compactFrame never hides dynamic size/position.
        let styleFrame = self.styleFrame(in: hostView)
        var frame: CGRect
        if !expanded, !styleFrame.isEmpty {
            frame = styleFrame
            compactFrame = styleFrame
        } else if expanded || fullScreenRequested {
            frame = fullScreenFrame(in: hostView)
        } else {
            frame = resolvedCompactFrame(in: hostView)
            if compactFrame.isEmpty {
                compactFrame = frame
            } else {
                frame = compactFrame
            }
        }

        if shell.superview !== hostView {
            if let parent = shell.superview {
                frame = parent.convert(shell.frame, to: hostView)
                if expanded || fullScreenRequested {
                    frame = fullScreenFrame(in: hostView)
                } else if !styleFrame.isEmpty {
                    frame = styleFrame
                }
            }
            shell.autoresizingMask = []
            hostView.addSubview(shell)
            shell.frame = frame
        } else if !isAnimating {
            if expanded || fullScreenRequested {
                shell.frame = fullScreenFrame(in: hostView)
            } else if !styleFrame.isEmpty {
                shell.frame = styleFrame
                compactFrame = styleFrame
            } else if !compactFrame.isEmpty {
                shell.frame = compactFrame
            } else {
                shell.frame = frame
            }
        }

        shell.layer.cornerRadius = 0
        shell.layer.borderWidth = 0
        if !expanded, !fullScreenRequested {
            compactFrame = shell.frame
        }
        syncContentToShell()
        contentView.isUserInteractionEnabled = true
        shell.isUserInteractionEnabled = true

        isViewFrameSyncWithCalculated = false
        attachedToTopHost = true
        registerAsActiveOverlayShieldTarget()
        hostMode = .window

        // Only refresh draggable/need-callback here to avoid re-entering the pinned state machine.
        if let value = attributes["draggable"] {
            draggable = boolValue(value, default: false)
        }
        if let value = attributes["need-callback"] ?? attributes["needCallback"] {
            needCallback = boolValue(value, default: false)
        }

        if !wasAttached, !hasFiredAttached {
            hasFiredAttached = true
            fireAttached(frame: shell.frame)
            fireSizeChanged(expanded: expanded, type: 1)
        }
    }

    private func applyManagedFrameIfNeeded() {
        if isPanActive {
            return
        }
        guard let shell = shellView, let hostView = shell.superview, !isAnimating else {
            return
        }
        if expanded || fullScreenRequested {
            let fullFrame = fullScreenFrame(in: hostView)
            if !framesEqualApprox(shell.frame, fullFrame) {
                shell.frame = fullFrame
                syncContentToShell()
            }
            return
        }
        if !framesEqualApprox(shell.frame, compactFrame) {
            shell.frame = compactFrame
            syncContentToShell()
        }
    }

    /// Syncs the latest Weex calculatedFrame onto the window-hosted shell (compact state only).
    private func syncShellFrameFromStyleIfNeeded() {
        if isPanActive || isAnimating || expanded || fullScreenRequested {
            return
        }
        if !isManagedHostAttached {
            return
        }
        if hostMode == .slot, !pinned {
            return
        }
        guard let shell = shellView, let hostView = currentHostView() else {
            return
        }

        let styleFrame = self.styleFrame(in: hostView)
        if styleFrame.isEmpty {
            return
        }

        let sizeChanged = abs(shell.frame.width - styleFrame.width) >= 0.5
            || abs(shell.frame.height - styleFrame.height) >= 0.5
        let originChanged = abs(shell.frame.minX - styleFrame.minX) >= 0.5
            || abs(shell.frame.minY - styleFrame.minY) >= 0.5

        // Right after a drag the style still carries the old origin; only sync size and keep the drop position.
        if originChanged, CACurrentMediaTime() < suppressStylePositionSyncUntil {
            if sizeChanged {
                var kept = styleFrame
                kept.origin = shell.frame.origin
                compactFrame = kept
                shell.frame = kept
                syncContentToShell()
                fireSizeChanged(expanded: false, type: 1)
            }
            return
        }

        let frameChanged = !framesEqualApprox(shell.frame, styleFrame)
        compactFrame = styleFrame
        if !frameChanged {
            return
        }

        shell.frame = styleFrame
        syncContentToShell()

        // sizechange fires only on a real size change and is not gated by need-callback.
        if sizeChanged {
            fireSizeChanged(expanded: false, type: 1)
        }
    }

    private func framesEqualApprox(_ a: CGRect, _ b: CGRect) -> Bool {
        abs(a.minX - b.minX) < 0.5
            && abs(a.minY - b.minY) < 0.5
            && abs(a.width - b.width) < 0.5
            && abs(a.height - b.height) < 0.5
    }

    private func bringShellToFront() {
        guard let shell = shellView, let hostView = shell.superview else { return }
        hostView.bringSubviewToFront(shell)
    }

    private func currentStatusBarInset(for hostView: UIView?) -> CGFloat {
        guard !statusBarOffset, let hostView else { return 0 }
        return hostView.safeAreaInsets.top
    }

    /// Weex :style space to host (window) space. Only the origin is converted; size comes straight from
    /// calculatedFrame because convert(rect) mistakes x for the right edge while the width is animating.
    private func styleFrame(in hostView: UIView?) -> CGRect {
        guard let hostView else { return .zero }
        let calculated = calculatedFrame
        if calculated.isEmpty {
            return .zero
        }
        var origin = calculated.origin
        if let layoutParent = originalSuperview, layoutParent !== hostView {
            origin = layoutParent.convert(origin, to: hostView)
        }
        var frame = CGRect(origin: origin, size: calculated.size)
        if !statusBarOffset, hostMode == .window {
            frame.origin.y += currentStatusBarInset(for: hostView)
        }
        return frame
    }

    /// Host (window) frame back to Weex :style space (dragend / write-back); inverse of styleFrame(in:).
    private func styleSpaceFrame(fromHostFrame hostFrame: CGRect) -> CGRect {
        guard let hostView = shellView?.superview else { return hostFrame }
        var origin = hostFrame.origin
        if let layoutParent = originalSuperview, layoutParent !== hostView {
            origin = hostView.convert(origin, to: layoutParent)
        }
        return CGRect(origin: origin, size: hostFrame.size)
    }

    private func resolvedCompactFrame(in hostView: UIView) -> CGRect {
        let styleFrame = self.styleFrame(in: hostView)
        if !styleFrame.isEmpty {
            return styleFrame
        }
        if !compactFrame.isEmpty {
            return compactFrame
        }
        if let shell = shellView, shell.superview === hostView, !expanded {
            return shell.frame
        }
        return defaultSmallFrame(in: hostView)
    }

    private func fullScreenFrame(in hostView: UIView) -> CGRect {
        guard let window = hostView.window ?? normalApplicationWindow() else {
            return hostView.bounds
        }
        return hostView.convert(window.bounds, from: window)
    }

    private func defaultSmallFrame(in targetView: UIView) -> CGRect {
        var size = CGSize(width: 120, height: 180)
        let calculated = calculatedFrame
        if !calculated.isEmpty {
            size = calculated.size
        }
        var x = targetView.bounds.width - size.width - 16
        if !calculated.isEmpty {
            x = calculated.origin.x
        }
        var y: CGFloat = 120
        if !calculated.isEmpty {
            y = calculated.origin.y
        }
        return CGRect(x: x, y: y, width: size.width, height: size.height)
    }

    private func offScreenFullFrame(in hostView: UIView, matching fullFrame: CGRect) -> CGRect {
        CGRect(x: fullFrame.minX, y: hostView.bounds.maxY, width: fullFrame.width, height: fullFrame.height)
    }

    // MARK: - Window helpers

    private func topHostView() -> UIView? {
        if let window = normalApplicationWindow() {
            return window
        }
        let uniController: UIViewController? = DCUniMPSDKEngine.getUniMPViewController()
        return uniController?.view
    }

    private func normalApplicationWindow() -> UIWindow? {
        let uniController: UIViewController? = DCUniMPSDKEngine.getUniMPViewController()
        if let window = uniController?.view.window {
            return window
        }
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for scene in scenes where scene.activationState != .unattached {
            for window in scene.windows where !window.isHidden && window.isKeyWindow {
                return window
            }
        }
        return scenes.flatMap(\.windows).first(where: \.isKeyWindow)
    }

    private func runOnMainThread(_ block: @escaping () -> Void) {
        if Thread.isMainThread {
            block()
        } else {
            DispatchQueue.main.async(execute: block)
        }
    }

    // MARK: - Events

    private func framePayload(_ frame: CGRect) -> [String: Any] {
        [
            "x": frame.minX,
            "y": frame.minY,
            "w": frame.width,
            "h": frame.height
        ]
    }

    private func fireAttached(frame: CGRect) {
        fireEvent("attached", params: [
            "detail": [
                "code": 0,
                "frame": framePayload(frame)
            ]
        ])
    }

    private func fireFailed(_ code: OverlayCode, message: String) {
        fireEvent("failed", params: [
            "detail": ["code": code.rawValue, "msg": message]
        ])
    }

    private func fireSizeChanged(expanded: Bool, type: Int) {
        var frame = CGRect.zero
        if let shell = shellView, isManagedHostAttached {
            frame = styleSpaceFrame(fromHostFrame: shell.frame)
        } else if !calculatedFrame.isEmpty {
            frame = calculatedFrame
        }
        fireEvent("sizechange", params: [
            "detail": [
                "expanded": expanded,
                "type": type,
                "fullScreen": fullScreenRequested,
                "frame": framePayload(frame)
            ]
        ])
    }

    private func fireHostChange(mode: String, hostId: String, reason: String) {
        fireEvent("hostchange", params: [
            "detail": [
                "mode": mode,
                "hostId": hostId,
                "reason": reason
            ]
        ])
    }

    private func fireHostFailed(_ code: OverlayCode, hostId: String, message: String) {
        fireEvent("hostfailed", params: [
            "detail": [
                "code": code.rawValue,
                "hostId": hostId,
                "msg": message
            ]
        ])
    }

    private func checkAndFireSourceDetachedIfNeeded() {
        if hasFiredSourceDetached || !pinned || !attachedToTopHost {
            return
        }
        guard let placeholder = originalSuperview else {
            return
        }
        if placeholder.window != nil || placeholder.superview != nil {
            return
        }
        hasFiredSourceDetached = true
        fireEvent("sourcedetached", params: [
            "detail": ["reason": "placeholder_detached"]
        ])
    }

    // MARK: - Screen shield

    private func registerAsActiveOverlayShieldTarget() {
        Self.activeOverlayForShield = self
        if Self.overlayScreenShieldWanted {
            installScreenShieldOnShellAndHost()
        }
    }

    private func unregisterAsActiveOverlayShieldTarget() {
        if Self.activeOverlayForShield === self {
            unwrapScreenShieldInShellIfNeeded()
            Self.activeOverlayForShield = nil
        }
    }

    private func isContentHostedInShell(_ contentView: UIView?) -> Bool {
        guard let shell = shellView else { return false }
        var cursor = contentView
        while let current = cursor {
            if current === shell { return true }
            cursor = current.superview
        }
        return false
    }

    private func screenShieldContentHostInShell() -> UIView? {
        guard let shell = shellView else { return nil }
        for sub in shell.subviews where sub is OverlaySecureField {
            return sub.viewWithTag(overlayShieldContainerTag) ?? sub.subviews.first ?? sub
        }
        return shell
    }

    /// Host that owns both the Uni underlay and the overlay shell (usually the UIWindow).
    private func screenShieldHostBaseView() -> UIView? {
        guard let shell = shellView else { return nil }
        return shell.window ?? shell.superview ?? topHostView()
    }

    private func hasScreenShieldInShell() -> Bool {
        guard let shell = shellView else { return false }
        if shell.subviews.contains(where: { $0 is OverlaySecureField }) {
            return true
        }
        // Host-level wraps on underlay siblings also count as an active shield.
        for sub in screenShieldHostBaseView()?.subviews ?? [] {
            if sub is OverlaySecureField { return true }
            if sub.subviews.contains(where: { $0 is OverlaySecureField }) { return true }
        }
        return false
    }

    private func unwrapScreenShield(fromBaseView baseView: UIView?) -> Bool {
        guard let baseView,
              let shield = baseView.subviews.first(where: { $0 is OverlaySecureField }) as? OverlaySecureField else {
            return false
        }
        restoreContent(fromScreenShield: shield, toParent: baseView)
        shield.delegate = nil
        shield.removeFromSuperview()
        return true
    }

    @discardableResult
    private func unwrapScreenShieldInShellIfNeeded() -> Bool {
        let shell = shellView
        var removed = unwrapScreenShield(fromBaseView: shell)

        // The secure wrap blanks only its own subtree; also unwrap the sibling/host wraps installed with it.
        if let host = screenShieldHostBaseView(), host !== shell {
            removed = unwrapScreenShield(fromBaseView: host) || removed
            for sub in host.subviews where sub !== shell {
                removed = unwrapScreenShield(fromBaseView: sub) || removed
            }
        }
        if removed {
            shell?.setNeedsLayout()
            shell?.layoutIfNeeded()
        }
        return removed
    }

    private func restoreContent(fromScreenShield shield: UIView, toParent parent: UIView) {
        var container = shield.viewWithTag(overlayShieldContainerTag)
        if container == nil, !shield.subviews.isEmpty {
            container = shield.subviews.first(where: {
                !($0 is UIImageView) && !NSStringFromClass(Swift.type(of: $0)).contains("UIText")
            }) ?? shield.subviews.last
        }
        for child in container?.subviews ?? [] {
            if NSStringFromClass(Swift.type(of: child)).contains("UIText") { continue }
            parent.addSubview(child)
        }
    }

    /// Wraps all children of `baseView` into the secure text-field container.
    private func installScreenShield(onBaseView baseView: UIView?) -> Bool {
        guard let baseView else { return false }
        if baseView.subviews.first is OverlaySecureField {
            return true
        }
        let shield = OverlaySecureField(frame: baseView.bounds)
        shield.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        // White field + white plate below: screenshots show white instead of the default black.
        shield.backgroundColor = .white
        guard let secureContainer = shield.subviews.first else {
            return false
        }
        secureContainer.tag = overlayShieldContainerTag
        secureContainer.isUserInteractionEnabled = true
        secureContainer.frame = shield.bounds
        secureContainer.autoresizingMask = [.flexibleWidth, .flexibleHeight]

        for sub in baseView.subviews {
            secureContainer.addSubview(sub)
        }

        // Non-secure plate under the secure container stays visible when the system blanks secure content.
        let whitePlate = UIImageView(image: OverlaySnapshotImaging.solidWhiteImage())
        whitePlate.frame = shield.bounds
        whitePlate.contentMode = .scaleToFill
        whitePlate.isUserInteractionEnabled = false
        whitePlate.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        whitePlate.tag = overlayShieldPlateTag
        // Re-toggle secure entry so the hierarchy is recognized with the plate as a sibling.
        shield.isSecureTextEntry = false
        shield.insertSubview(whitePlate, at: 0)
        if secureContainer.superview !== shield {
            shield.addSubview(secureContainer)
        }
        shield.isSecureTextEntry = true
        shield.insertSubview(whitePlate, belowSubview: secureContainer)

        baseView.insertSubview(shield, at: 0)
        return true
    }

    /// Wraps the overlay shell AND the Uni underlay siblings on the host window; wrapping only the shell
    /// would blank the call UI while leaving the page underneath visible in screenshots.
    @discardableResult
    private func installScreenShieldOnShellAndHost() -> Bool {
        guard let shell = shellView, isManagedHostAttached else {
            return false
        }
        var ok = installScreenShield(onBaseView: shell)
        if let host = screenShieldHostBaseView(), host !== shell {
            for sub in host.subviews {
                if sub === shell || sub is OverlaySecureField { continue }
                ok = installScreenShield(onBaseView: sub) || ok
            }
        }
        Self.overlayScreenShieldWanted = true
        shell.setNeedsLayout()
        shell.layoutIfNeeded()
        return ok
    }

    private func installScreenShieldIfWanted() {
        if !Self.overlayScreenShieldWanted { return }
        installScreenShieldOnShellAndHost()
    }

    // MARK: - Snapshot

    private func deliverSnapshot(
        _ image: UIImage?,
        options: [AnyHashable: Any]?,
        hadShield: Bool,
        callback: WXModuleKeepAliveCallback?
    ) {
        deliverSnapshotImage(image, options: options, callback: callback)
        // removeScreenShield clears the wanted flag; do not re-arm after reporting in that case.
        if hadShield, Self.overlayScreenShieldWanted {
            installScreenShieldIfWanted()
        }
    }

    private func composeSnapshotWithVideos(
        remote remoteVideo: UIImage?,
        local localVideo: UIImage?,
        remoteRect: CGRect,
        localRect: CGRect,
        mirrorLocalPip: Bool,
        target: UIView,
        options: [AnyHashable: Any]?,
        hadShield: Bool,
        callback: WXModuleKeepAliveCallback?
    ) {
        if remoteVideo == nil, localVideo == nil, hasVisibleRtcVideo(in: target) {
            invokeSnapshotFailCallback(callback, message: "SNAPSHOT_FAIL")
            return
        }
        var uiImage = captureOverlayUIImage(from: target)
        if let image = uiImage, OverlaySnapshotImaging.imageLooksMostlyBlack(image) {
            uiImage = nil
        }
        let canvasSize = target.bounds.size
        var maskedUi = uiImage
        if uiImage != nil, remoteVideo != nil, !remoteRect.isEmpty {
            maskedUi = OverlaySnapshotImaging.clearingDarkPixels(uiImage, in: remoteRect, threshold: 100, canvasSize: canvasSize)
        }
        if maskedUi != nil, localVideo != nil, !localRect.isEmpty {
            maskedUi = OverlaySnapshotImaging.clearingRect(maskedUi, rect: localRect, canvasSize: canvasSize)
        }
        var composed = OverlaySnapshotImaging.composite(
            remote: remoteVideo,
            local: localVideo,
            remoteRect: remoteRect,
            localRect: localRect,
            ui: maskedUi,
            canvasSize: canvasSize,
            mirrorLocalPip: mirrorLocalPip
        )
        if let image = composed, OverlaySnapshotImaging.imageLooksMostlyBlack(image) {
            if let remoteVideo, !OverlaySnapshotImaging.imageLooksMostlyBlack(remoteVideo) {
                composed = remoteVideo
            } else if hasVisibleRtcVideo(in: target) {
                invokeSnapshotFailCallback(callback, message: "SNAPSHOT_FAIL")
                return
            } else {
                composed = OverlaySnapshotImaging.composeSnapshotImage(from: target)
            }
        }
        deliverSnapshot(composed ?? uiImage ?? remoteVideo ?? localVideo, options: options, hadShield: hadShield, callback: callback)
    }

    private func deliverSnapshotImage(
        _ image: UIImage?,
        options: [AnyHashable: Any]?,
        callback: WXModuleKeepAliveCallback?
    ) {
        guard let image else {
            invokeSnapshotFailCallback(callback, message: "SNAPSHOT_FAIL")
            return
        }
        if OverlaySnapshotImaging.imageLooksMostlyBlack(image) {
            invokeSnapshotFailCallback(callback, message: "SNAPSHOT_FAIL")
            return
        }

        let fileName = "overlay_snap_\(Int64(Date().timeIntervalSince1970 * 1000)).jpg"
        let path = (NSTemporaryDirectory() as NSString).appendingPathComponent(fileName)
        guard let data = image.jpegData(compressionQuality: 0.92),
              data.count >= 1024,
              (data as NSData).write(toFile: path, atomically: true) else {
            invokeSnapshotFailCallback(callback, message: "SNAPSHOT_FAIL")
            return
        }

        var saveAlbum = false
        if let value = options?["saveToAlbum"] {
            if let number = value as? NSNumber {
                saveAlbum = number.boolValue
            } else if let string = value as? String {
                saveAlbum = (string as NSString).boolValue
            }
        }
        if saveAlbum {
            UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
        }

        invokeSnapshotCallback(callback, code: 0, msg: "", path: path, w: image.size.width, h: image.size.height)
    }

    private func invokeSnapshotCallback(
        _ callback: WXModuleKeepAliveCallback?,
        code: Int,
        msg: String,
        path: String,
        w: CGFloat,
        h: CGFloat
    ) {
        callback?([
            "code": code,
            "msg": msg,
            "path": path,
            "w": w,
            "h": h
        ], false)
    }

    private func invokeSnapshotFailCallback(_ callback: WXModuleKeepAliveCallback?, message: String) {
        invokeSnapshotCallback(callback, code: -1, msg: message, path: "", w: 0, h: 0)
    }

    /// Captures only the overlay UI with GPU video layers temporarily hidden so they do not paint black blocks.
    private func captureOverlayUIImage(from target: UIView) -> UIImage? {
        let size = target.bounds.size
        if size.width < 1 || size.height < 1 {
            return nil
        }
        let savedTargetBackground = target.backgroundColor
        target.backgroundColor = .clear
        if view !== target {
            view.backgroundColor = .clear
        }
        let hiddenViews = hideVideoRenderViews(in: target)
        let image = OverlaySnapshotImaging.composeSnapshotImage(from: target)
        hiddenViews.forEach { $0.isHidden = false }
        target.backgroundColor = savedTargetBackground

        guard let image, !OverlaySnapshotImaging.imageLooksMostlyBlack(image) else {
            return nil
        }
        return image
    }

    private func forEachView(in root: UIView, _ body: (UIView) -> Bool) {
        var stack = [root]
        while let current = stack.popLast() {
            if body(current) { return }
            stack.append(contentsOf: current.subviews)
        }
    }

    private func hideVideoRenderViews(in root: UIView) -> [UIView] {
        var hidden: [UIView] = []
        forEachView(in: root) { current in
            if isRtcVideoRenderView(current), !current.isHidden {
                current.isHidden = true
                hidden.append(current)
            }
            return false
        }
        return hidden
    }

    private func hasVisibleRtcVideo(in root: UIView) -> Bool {
        var found = false
        forEachView(in: root) { current in
            if isRtcVideoRenderView(current), !current.isHidden {
                found = true
            }
            return found
        }
        return found
    }

    private func isRtcVideoRenderView(_ candidate: UIView) -> Bool {
        if candidate === mockVideoHost {
            return true
        }
        if candidate is RtcSurfaceView {
            return true
        }
        let name = NSStringFromClass(Swift.type(of: candidate))
        return name.contains("RtcView") || name.contains("RtcSurface")
    }

    private func rtcVideoLayers(in root: UIView) -> [OverlayRtcLayer] {
        var layers: [OverlayRtcLayer] = []
        forEachView(in: root) { current in
            if isRtcVideoRenderView(current), !current.isHidden {
                let frame = current.convert(current.bounds, to: root)
                let area = frame.width * frame.height
                if area > 1 {
                    layers.append(OverlayRtcLayer(view: current, frame: frame, area: area))
                }
            }
            return false
        }
        layers.sort { $0.area > $1.area }
        return layers
    }

    private func pipRtcLayer(in layers: [OverlayRtcLayer], rootArea: CGFloat) -> OverlayRtcLayer? {
        var pip: OverlayRtcLayer?
        for layer in layers where layer.area > 2500 && layer.area < rootArea * 0.45 {
            if let current = pip, layer.area >= current.area {
                continue
            }
            pip = layer
        }
        return pip
    }

    private func assignRemoteAndLocalRtcLayers(
        _ layers: [OverlayRtcLayer],
        rootArea: CGFloat
    ) -> (remote: OverlayRtcLayer?, local: OverlayRtcLayer?) {
        let pip = pipRtcLayer(in: layers, rootArea: rootArea)
        var remote = layers.first(where: { $0.view !== pip?.view })
        if remote == nil {
            remote = layers.first
        }
        var local: OverlayRtcLayer?
        if let pip, pip.view !== remote?.view {
            local = pip
        } else if layers.count > 1 {
            local = layers.first(where: { $0.view !== remote?.view })
        }
        return (remote, local)
    }

    private func fetchRtcVideoSnapshotsForCompose(
        root: UIView,
        options: [AnyHashable: Any]?,
        completion: @escaping (UIImage?, UIImage?, CGRect, CGRect, Bool) -> Void
    ) {
        let layers = rtcVideoLayers(in: root)
        if layers.isEmpty {
            completion(nil, nil, .zero, .zero, false)
            return
        }

        let rootArea = root.bounds.width * root.bounds.height
        let assigned = assignRemoteAndLocalRtcLayers(layers, rootArea: rootArea)
        let remoteRect = assigned.remote?.frame ?? .zero
        let localRect = assigned.local?.frame ?? .zero
        let remoteView = assigned.remote?.view
        let localView = assigned.local?.view
        var localUid = agoraUid(forRtcRenderView: localView)
        if localUid == UInt.max {
            localUid = resolvedLocalAgoraUid(from: options)
        }

        captureBackgroundVideo(for: remoteView, pipView: localView, layers: layers, options: options) { [weak self] remoteImage, _ in
            guard let localView else {
                completion(remoteImage, nil, remoteRect, localRect, false)
                return
            }
            guard let self else { return }
            self.captureVideoFrame(for: localView, uid: localUid) { [weak self] localImage, localUsedEngine in
                let mirror = localUsedEngine && (self?.shouldMirrorLocalPip(options) ?? false)
                completion(remoteImage, localImage, remoteRect, localRect, mirror)
            }
        }
    }

    private func captureBackgroundVideo(
        for view: UIView?,
        pipView: UIView?,
        layers: [OverlayRtcLayer],
        options: [AnyHashable: Any]?,
        completion: @escaping (UIImage?, Bool) -> Void
    ) {
        let candidates = agoraBackgroundUidCandidates(for: view, pipView: pipView, layers: layers, options: options)
        if candidates.isEmpty || !canFetchAgoraVideoSnapshot() {
            completion(nil, false)
            return
        }
        tryBackgroundUid(candidates, index: 0, completion: completion)
    }

    private func tryBackgroundUid(_ candidates: [UInt], index: Int, completion: @escaping (UIImage?, Bool) -> Void) {
        if index >= candidates.count {
            completion(nil, false)
            return
        }
        fetchAgoraVideoSnapshot(uid: candidates[index]) { [weak self] engineImage in
            guard let self else {
                completion(nil, false)
                return
            }
            if let engineImage, OverlaySnapshotImaging.isAcceptableEngineSnapshot(engineImage) {
                completion(engineImage, true)
                return
            }
            self.tryBackgroundUid(candidates, index: index + 1, completion: completion)
        }
    }

    private func captureVideoFrame(for view: UIView, uid: UInt, completion: @escaping (UIImage?, Bool) -> Void) {
        captureRtcComponentSnapshot(for: view) { [weak self] componentImage in
            if OverlaySnapshotImaging.isAcceptableRtcSnapshot(componentImage) {
                completion(componentImage, false)
                return
            }
            guard let self, self.canFetchAgoraVideoSnapshot(), uid != UInt.max else {
                completion(nil, false)
                return
            }
            self.fetchAgoraVideoSnapshot(uid: uid) { [weak self] engineImage in
                guard self != nil else {
                    completion(nil, false)
                    return
                }
                let image = OverlaySnapshotImaging.isAcceptableEngineSnapshot(engineImage) ? engineImage : nil
                completion(image, image != nil)
            }
        }
    }

    private func captureRtcComponentSnapshot(for view: UIView?, completion: @escaping (UIImage?) -> Void) {
        let component: WXComponent? = view?.wx_component
        guard let surface = component as? AgoraRtcSurfaceView else {
            completion(nil)
            return
        }
        let path = (NSTemporaryDirectory() as NSString).appendingPathComponent(
            "overlay_rtc_\(Int64(Date().timeIntervalSince1970 * 1000)).jpg"
        )
        try? FileManager.default.removeItem(atPath: path)
        let params: NSDictionary = ["filePath": path, "quality": 92]
        surface.captureSnapshot(params) { _, _ in
            let image = UIImage(contentsOfFile: path)
            try? FileManager.default.removeItem(atPath: path)
            if let image, image.size.width > 1, image.size.height > 1,
               OverlaySnapshotImaging.isAcceptableRtcSnapshot(image) {
                completion(image)
                return
            }
            completion(nil)
        }
    }

    private func shouldMirrorLocalPip(_ options: [AnyHashable: Any]?) -> Bool {
        if let options {
            if let flag = options["mirrorLocalPip"], !(flag is NSNull) {
                if let number = flag as? NSNumber { return number.boolValue }
                if let string = flag as? String { return (string as NSString).boolValue }
            }
            var mode: Int?
            if let number = options["localMirrorMode"] as? NSNumber {
                mode = number.intValue
            } else if let string = options["localMirrorMode"] as? String {
                mode = (string as NSString).integerValue
            }
            if mode == 2 { return false }
            if mode == 1 { return true }
        }
        // Local preview mirrors the front camera by default while engine snapshots are unmirrored.
        return true
    }

    // MARK: - Agora snapshot

    private func agoraModule() -> AgoraRtcEngineModule? {
        weexInstance?.module(for: AgoraRtcEngineModule.classForCoder()) as? AgoraRtcEngineModule
    }

    private func canFetchAgoraVideoSnapshot() -> Bool {
        if weexInstance == nil {
            return false
        }
        return agoraModule() != nil
    }

    /// Agora writes takeSnapshot output under the uni-app _doc/files directory.
    private func overlaySnapshotFilesDirectory() -> String {
        var docPath: String? = weexInstance?.dc_docPath
        if docPath?.isEmpty ?? true {
            docPath = NSSearchPathForDirectoriesInDomains(.documentDirectory, .userDomainMask, true).first
        }
        guard let docPath, !docPath.isEmpty else {
            return NSTemporaryDirectory()
        }
        let filesDir = (docPath as NSString).appendingPathComponent("files")
        try? FileManager.default.createDirectory(atPath: filesDir, withIntermediateDirectories: true, attributes: nil)
        return filesDir
    }

    private func invokeAgoraTakeSnapshot(uid: Int, filePath: String) -> Int {
        if filePath.isEmpty {
            return -1
        }
        let filesDir = (filePath as NSString).deletingLastPathComponent
        let fileName = (filePath as NSString).lastPathComponent
        let module = agoraModule()
        // RtcEngineManager.takeSnapshot force-unwraps its engine, so the module route requires a live engine.
        if let module, module.engine != nil, !filesDir.isEmpty, !fileName.isEmpty {
            let args: NSDictionary = [
                "uid": NSNumber(value: uid),
                "filePath": filesDir,
                "fileName": fileName
            ]
            let params: NSDictionary = ["method": "takeSnapshot", "args": args]
            module.callMethod(params) { _ in }
            return 0
        }
        guard let engine = module?.engine else {
            return -1
        }
        return Int(engine.takeSnapshot(uid, filePath: filePath))
    }

    private func resolvedLocalAgoraUid(from options: [AnyHashable: Any]?) -> UInt {
        (options?["localUid"] as? NSNumber)?.uintValue ?? 0
    }

    private func resolvedAgoraSnapshotUid(from options: [AnyHashable: Any]?) -> UInt {
        if let value = options?["uid"] as? NSNumber, value.uintValue > 0 {
            return value.uintValue
        }
        if let remote = options?["remoteUid"] as? NSNumber, remote.uintValue > 0 {
            return remote.uintValue
        }
        return (options?["uid"] as? NSNumber)?.uintValue ?? 0
    }

    private func agoraUid(fromComponent component: WXComponent?) -> UInt {
        guard let component else { return UInt.max }
        let attrs = component.attributes
        if let direct = attrs["uid"] as? NSNumber {
            return direct.uintValue
        }
        let data = attrs["data"]
        if let dict = data as? [AnyHashable: Any] {
            if let uid = dict["uid"] as? NSNumber {
                return uid.uintValue
            }
        } else if let string = data as? String,
                  let json = string.data(using: .utf8), !json.isEmpty,
                  let parsed = try? JSONSerialization.jsonObject(with: json) as? [AnyHashable: Any],
                  let uid = parsed["uid"] as? NSNumber {
            return uid.uintValue
        }
        return UInt.max
    }

    private func agoraUid(forRtcRenderView view: UIView?) -> UInt {
        var current = view
        while let candidate = current {
            let component: WXComponent? = candidate.wx_component
            let uid = agoraUid(fromComponent: component)
            if uid != UInt.max {
                return uid
            }
            current = candidate.superview
        }
        return UInt.max
    }

    private func agoraBackgroundUidCandidates(
        for backgroundView: UIView?,
        pipView: UIView?,
        layers: [OverlayRtcLayer],
        options: [AnyHashable: Any]?
    ) -> [UInt] {
        var candidates: [UInt] = []
        let append: (UInt) -> Void = { uid in
            if uid == UInt.max || candidates.contains(uid) { return }
            candidates.append(uid)
        }
        let pipUid = pipView.map { agoraUid(forRtcRenderView: $0) } ?? UInt.max
        let optionUid = resolvedAgoraSnapshotUid(from: options)
        if optionUid > 0 {
            append(optionUid)
        }
        append(agoraUid(forRtcRenderView: backgroundView))
        for layer in layers {
            let uid = agoraUid(forRtcRenderView: layer.view)
            if uid != UInt.max, uid > 0, uid != pipUid {
                append(uid)
            }
        }
        return candidates
    }

    private func fetchAgoraVideoSnapshot(uid: UInt, completion: @escaping (UIImage?) -> Void) {
        let filesDir = overlaySnapshotFilesDirectory()
        let fileName = "overlay_agora_\(Int64(Date().timeIntervalSince1970 * 1000)).jpg"
        let fullPath = (filesDir as NSString).appendingPathComponent(fileName)
        try? FileManager.default.removeItem(atPath: fullPath)

        let ret = invokeAgoraTakeSnapshot(uid: Int(truncatingIfNeeded: uid), filePath: fullPath)
        if ret != 0 {
            completion(nil)
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + overlayAgoraSnapshotInitialDelay) { [weak self] in
            guard let self else {
                completion(nil)
                return
            }
            self.pollSnapshotFile(
                atPath: fullPath,
                attempts: overlayAgoraSnapshotMaxAttempts,
                interval: overlayAgoraSnapshotPollInterval
            ) { image in
                try? FileManager.default.removeItem(atPath: fullPath)
                completion(image)
            }
        }
    }

    private func pollSnapshotFile(
        atPath path: String,
        attempts: Int,
        interval: TimeInterval,
        completion: @escaping (UIImage?) -> Void
    ) {
        if attempts <= 0 || path.isEmpty {
            completion(nil)
            return
        }
        if FileManager.default.fileExists(atPath: path),
           let attrs = try? FileManager.default.attributesOfItem(atPath: path),
           let size = attrs[.size] as? NSNumber, size.uint64Value > 2048,
           let image = UIImage(contentsOfFile: path),
           image.size.width > 1, image.size.height > 1 {
            completion(image)
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + interval) { [weak self] in
            guard let self else {
                completion(nil)
                return
            }
            self.pollSnapshotFile(atPath: path, attempts: attempts - 1, interval: interval, completion: completion)
        }
    }

    // MARK: - Mock call video (front camera stands in for the Agora video layer)

    private func setupMockCallVideoSession() throws {
        teardownMockCallVideo()

        let contentView = view
        let host = UIView(frame: contentView.bounds)
        host.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.isUserInteractionEnabled = false
        host.backgroundColor = .black
        contentView.insertSubview(host, at: 0)
        mockVideoHost = host

        let session = AVCaptureSession()
        if session.canSetSessionPreset(.vga640x480) {
            session.sessionPreset = .vga640x480
        }

        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
            ?? AVCaptureDevice.default(for: .video) else {
            throw NSError(domain: "overlay-view", code: -2, userInfo: [NSLocalizedDescriptionKey: "NO_CAMERA"])
        }

        let input = try AVCaptureDeviceInput(device: device)
        if !session.canAddInput(input) {
            throw NSError(domain: "overlay-view", code: -3, userInfo: [NSLocalizedDescriptionKey: "CAMERA_INPUT_FAIL"])
        }
        session.addInput(input)

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        preview.frame = host.bounds
        host.layer.addSublayer(preview)

        let videoOutput = AVCaptureVideoDataOutput()
        videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        videoOutput.alwaysDiscardsLateVideoFrames = true
        let videoQueue = DispatchQueue(label: "overlay.mock.video.output")
        videoOutput.setSampleBufferDelegate(self, queue: videoQueue)
        if session.canAddOutput(videoOutput) {
            session.addOutput(videoOutput)
            mockVideoOutput = videoOutput
            mockVideoQueue = videoQueue
        }

        mockCaptureSession = session
        mockPreviewLayer = preview
        latestMockVideoFrame = nil
        mockCameraIsFront = device.position == .front

        DispatchQueue.global(qos: .userInitiated).async {
            session.startRunning()
            DispatchQueue.main.async { [weak self] in
                self?.layoutMockVideoHostIfNeeded()
            }
        }
    }

    private func teardownMockCallVideo() {
        mockVideoOutput?.setSampleBufferDelegate(nil, queue: nil)
        if mockCaptureSession?.isRunning ?? false {
            mockCaptureSession?.stopRunning()
        }
        mockPreviewLayer?.removeFromSuperlayer()
        mockVideoHost?.removeFromSuperview()
        mockPreviewLayer = nil
        mockVideoHost = nil
        mockCaptureSession = nil
        mockVideoOutput = nil
        mockVideoQueue = nil
        latestMockVideoFrame = nil
        mockCameraIsFront = false
        mockCallVideoActive = false
    }

    private func layoutMockVideoHostIfNeeded() {
        guard let host = mockVideoHost else { return }
        let contentView = view
        host.frame = contentView.bounds
        mockPreviewLayer?.frame = host.bounds
        if host.superview !== contentView {
            contentView.insertSubview(host, at: 0)
        } else {
            contentView.sendSubviewToBack(host)
        }
    }

    public func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        guard let frame = OverlaySnapshotImaging.image(from: sampleBuffer, frontCamera: mockCameraIsFront) else {
            return
        }
        DispatchQueue.main.async { [weak self] in
            self?.latestMockVideoFrame = frame
        }
    }
}
