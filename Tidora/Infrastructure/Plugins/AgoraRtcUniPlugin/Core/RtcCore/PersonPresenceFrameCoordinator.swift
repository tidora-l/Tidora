//
//  PersonPresenceFrameCoordinator.swift
//  AgoraRtcUniPlugin
//
//  On-demand local camera frame capture + Vision human-body detection for
//  uni-app presence checks. Does not modify encoded streams or remote video.
//

import AgoraRtcKit
import CoreImage
import Foundation
import Vision

private let kDefaultThreshold: Float = 0.40
private let kFrameWaitSeconds: TimeInterval = 3.0
private let kMaxBodyCount = 5
private let kMaxDetectEdge: CGFloat = 640

final class PersonPresenceFrameCoordinator: NSObject {
    static let shared = PersonPresenceFrameCoordinator()

    private let stateLock = NSLock()
    private weak var engine: AgoraRtcEngineKit?
    private var observer: PersonPresenceVideoFrameObserver?

    private var activeSession: UInt64 = 0
    private var inFlight = false
    private var cancelled = false
    private var waitingForFrame = false
    private var threshold: Float = kDefaultThreshold
    private var pendingCallback: Callback?
    private var frameTimeoutWorkItem: DispatchWorkItem?

    private let detectQueue = DispatchQueue(label: "agora.person.presence.detect", qos: .userInitiated)
    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    func bindEngine(_ engine: AgoraRtcEngineKit?) {
        stateLock.lock()
        let previous = self.engine
        self.engine = engine
        let clearing = engine == nil
        if clearing {
            tearDownSessionLocked()
        }
        stateLock.unlock()
        if clearing {
            previous?.setVideoFrameDelegate(nil)
        }
    }

    func detectPersonPresenceFromFrame(_ params: NSDictionary, _ callback: Callback) {
        if #unavailable(iOS 15.0) {
            deliverFailure(error: "unavailable", callback: callback)
            return
        }

        let parsedThreshold = parseThreshold(params["threshold"])
        if let invalid = parsedThreshold.invalidReason {
            deliverFailure(error: invalid, callback: callback)
            return
        }
        if params["filePath"] != nil || params["path"] != nil {
            deliverFailure(error: "invalid_params", callback: callback)
            return
        }

        stateLock.lock()
        if inFlight {
            stateLock.unlock()
            deliverFailure(error: "detection_in_progress", callback: callback)
            return
        }
        guard engine != nil else {
            stateLock.unlock()
            deliverFailure(error: "engine_unavailable", callback: callback)
            return
        }

        activeSession += 1
        let session = activeSession
        inFlight = true
        cancelled = false
        waitingForFrame = true
        threshold = parsedThreshold.value
        pendingCallback = callback

        let obs = PersonPresenceVideoFrameObserver(coordinator: self, session: session)
        observer = obs
        let engineToUse = engine
        stateLock.unlock()

        engineToUse?.setVideoFrameDelegate(obs)
        scheduleFrameTimeout(session: session)
    }

    func cancelPersonPresenceFromFrame(_ callback: Callback) {
        stateLock.lock()
        let hadWork = inFlight
        if hadWork {
            activeSession += 1
            cancelled = true
        }
        waitingForFrame = false
        frameTimeoutWorkItem?.cancel()
        frameTimeoutWorkItem = nil
        let session = activeSession
        let cb = pendingCallback
        pendingCallback = nil
        inFlight = false
        let engineToClear = engine
        observer = nil
        stateLock.unlock()

        engineToClear?.setVideoFrameDelegate(nil)
        if hadWork, let cb = cb {
            deliverFailure(error: "detection_cancelled", callback: cb, session: session)
        }
        callback.success(["ok": true, "cancelled": hadWork])
    }

    func releaseDetector(_ callback: Callback) {
        stateLock.lock()
        let engineToClear = engine
        tearDownSessionLocked()
        stateLock.unlock()
        engineToClear?.setVideoFrameDelegate(nil)
        callback.success(["ok": true])
    }

    fileprivate func handleVideoFrame(_ videoFrame: AgoraOutputVideoFrame, sourceType: AgoraVideoSourceType, session: UInt64) -> Bool {
        guard sourceType == .camera else { return true }
        guard let pixelBuffer = videoFrame.pixelBuffer else { return true }

        stateLock.lock()
        guard inFlight, waitingForFrame, session == activeSession, !cancelled else {
            stateLock.unlock()
            return true
        }
        waitingForFrame = false
        frameTimeoutWorkItem?.cancel()
        frameTimeoutWorkItem = nil
        let cb = pendingCallback
        let useThreshold = threshold
        stateLock.unlock()

        // Agora invokes this on the capture thread and synchronizes setVideoFrameDelegate
        // with that same thread. Clearing the delegate here deadlocks the live pipeline.
        let copied = copyPixelBuffer(pixelBuffer)
        DispatchQueue.main.async { [weak self] in
            self?.clearFrameDelegate()
        }
        detectQueue.async { [weak self] in
            guard let self = self else { return }
            if self.isSessionCancelled(session) {
                return
            }
            let outcome: [String: Any]
            if #available(iOS 15.0, *) {
                outcome = self.runDetection(on: copied, threshold: useThreshold)
            } else {
                outcome = self.failurePayload(error: "unavailable")
            }
            DispatchQueue.main.async {
                self.stateLock.lock()
                let stale = session != self.activeSession || self.cancelled
                if !stale {
                    self.inFlight = false
                    self.pendingCallback = nil
                }
                self.stateLock.unlock()
                if stale {
                    return
                }
                cb?.success(outcome)
            }
        }
        return true
    }

    fileprivate func onFrameTimeout(session: UInt64) {
        stateLock.lock()
        guard inFlight, waitingForFrame, session == activeSession else {
            stateLock.unlock()
            return
        }
        let cb = pendingCallback
        pendingCallback = nil
        inFlight = false
        waitingForFrame = false
        stateLock.unlock()

        clearFrameDelegate()
        if let cb = cb {
            deliverFailure(error: "frame_timeout", callback: cb, session: session)
        }
    }

    private func scheduleFrameTimeout(session: UInt64) {
        let work = DispatchWorkItem { [weak self] in
            self?.onFrameTimeout(session: session)
        }
        frameTimeoutWorkItem?.cancel()
        frameTimeoutWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + kFrameWaitSeconds, execute: work)
    }

    /// Caller must not hold `stateLock` and must not be the video-frame callback thread.
    private func clearFrameDelegate() {
        stateLock.lock()
        let engineToClear = engine
        observer = nil
        stateLock.unlock()
        engineToClear?.setVideoFrameDelegate(nil)
    }

    /// Caller must hold `stateLock`. Does not touch the SDK.
    private func tearDownSessionLocked() {
        cancelled = true
        waitingForFrame = false
        frameTimeoutWorkItem?.cancel()
        frameTimeoutWorkItem = nil
        pendingCallback = nil
        inFlight = false
        observer = nil
    }

    private func isSessionCancelled(_ session: UInt64) -> Bool {
        stateLock.lock()
        let stale = session != activeSession || cancelled
        stateLock.unlock()
        return stale
    }

    @available(iOS 15.0, *)
    private func runDetection(on pixelBuffer: CVPixelBuffer?, threshold: Float) -> [String: Any] {
        guard let pixelBuffer = pixelBuffer else {
            return failurePayload(error: "frame_timeout")
        }
        guard let scaled = scalePixelBuffer(pixelBuffer, maxEdge: kMaxDetectEdge) else {
            return failurePayload(error: "unavailable")
        }

        let request = VNDetectHumanRectanglesRequest()
        request.upperBodyOnly = false
        let handler = VNImageRequestHandler(cvPixelBuffer: scaled, orientation: .up, options: [:])
        do {
            try handler.perform([request])
        } catch {
            return failurePayload(error: "unavailable")
        }

        let observations: [VNHumanObservation] = request.results ?? []
        var hits: [VNHumanObservation] = []
        var peak: Float = 0
        for obs in observations {
            let conf = obs.confidence
            if conf >= threshold {
                hits.append(obs)
                peak = max(peak, conf)
            }
        }
        let count = min(hits.count, kMaxBodyCount)
        let present = count > 0
        return [
            "result": present,
            "confidence": present ? Double(peak) : 0,
            "reason": present ? "body" : "none",
            "detail": ["body": count],
        ]
    }

    private func copyPixelBuffer(_ source: CVPixelBuffer) -> CVPixelBuffer? {
        var copy: CVPixelBuffer?
        let width = CVPixelBufferGetWidth(source)
        let height = CVPixelBufferGetHeight(source)
        let format = CVPixelBufferGetPixelFormatType(source)
        let attrs: [String: Any] = [
            kCVPixelBufferIOSurfacePropertiesKey as String: [:],
        ]
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            format,
            attrs as CFDictionary,
            &copy
        )
        guard status == kCVReturnSuccess, let dest = copy else { return nil }

        CVPixelBufferLockBaseAddress(source, .readOnly)
        CVPixelBufferLockBaseAddress(dest, [])
        defer {
            CVPixelBufferUnlockBaseAddress(dest, [])
            CVPixelBufferUnlockBaseAddress(source, .readOnly)
        }

        if CVPixelBufferIsPlanar(source) {
            let planeCount = CVPixelBufferGetPlaneCount(source)
            for plane in 0 ..< planeCount {
                guard let src = CVPixelBufferGetBaseAddressOfPlane(source, plane),
                      let dst = CVPixelBufferGetBaseAddressOfPlane(dest, plane) else { continue }
                let bytes = CVPixelBufferGetBytesPerRowOfPlane(source, plane) * CVPixelBufferGetHeightOfPlane(source, plane)
                memcpy(dst, src, bytes)
            }
        } else if let src = CVPixelBufferGetBaseAddress(source),
                  let dst = CVPixelBufferGetBaseAddress(dest) {
            let bytes = CVPixelBufferGetBytesPerRow(source) * height
            memcpy(dst, src, bytes)
        }
        return dest
    }

    private func scalePixelBuffer(_ source: CVPixelBuffer, maxEdge: CGFloat) -> CVPixelBuffer? {
        let width = CGFloat(CVPixelBufferGetWidth(source))
        let height = CGFloat(CVPixelBufferGetHeight(source))
        let longest = max(width, height)
        if longest <= maxEdge {
            return source
        }
        let scale = maxEdge / longest
        let targetW = Int(width * scale)
        let targetH = Int(height * scale)

        var output: CVPixelBuffer?
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            targetW,
            targetH,
            CVPixelBufferGetPixelFormatType(source),
            nil,
            &output
        )
        guard status == kCVReturnSuccess, let dest = output else { return nil }

        let image = CIImage(cvPixelBuffer: source)
        let scaled = image.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        ciContext.render(scaled, to: dest)
        return dest
    }

    private struct ParsedThreshold {
        let value: Float
        let invalidReason: String?
    }

    private func parseThreshold(_ raw: Any?) -> ParsedThreshold {
        if raw == nil {
            return ParsedThreshold(value: kDefaultThreshold, invalidReason: nil)
        }
        let number: Float?
        if let n = raw as? NSNumber {
            number = n.floatValue
        } else if let s = raw as? NSString {
            number = Float(s as String)
        } else {
            return ParsedThreshold(value: kDefaultThreshold, invalidReason: "invalid_params")
        }
        guard let value = number, value.isFinite, value >= 0, value <= 1 else {
            return ParsedThreshold(value: kDefaultThreshold, invalidReason: "invalid_params")
        }
        return ParsedThreshold(value: value, invalidReason: nil)
    }

    private func failurePayload(error: String) -> [String: Any] {
        [
            "result": false,
            "confidence": 0,
            "reason": "none",
            "detail": ["body": 0],
            "error": error,
        ]
    }

    private func deliverFailure(error: String, callback: Callback, session: UInt64 = 0) {
        if session != 0 && isSessionCancelled(session) {
            return
        }
        callback.success(failurePayload(error: error))
    }
}

private final class PersonPresenceVideoFrameObserver: NSObject, AgoraVideoFrameDelegate {
    private weak var coordinator: PersonPresenceFrameCoordinator?
    private let session: UInt64

    init(coordinator: PersonPresenceFrameCoordinator, session: UInt64) {
        self.coordinator = coordinator
        self.session = session
    }

    func getVideoFrameProcessMode() -> AgoraVideoFrameProcessMode {
        .readOnly
    }

    func getVideoFormatPreference() -> AgoraVideoFormat {
        .cvPixelNV12
    }

    func getObservedFramePosition() -> AgoraVideoFramePosition {
        // Pre-encoder runs on the live encode path. Observing it stalls the broadcast.
        .postCapture
    }

    func onCapture(_ videoFrame: AgoraOutputVideoFrame, sourceType: AgoraVideoSourceType) -> Bool {
        coordinator?.handleVideoFrame(videoFrame, sourceType: sourceType, session: session) ?? true
    }

    func onPreEncode(_ videoFrame: AgoraOutputVideoFrame, sourceType: AgoraVideoSourceType) -> Bool {
        coordinator?.handleVideoFrame(videoFrame, sourceType: sourceType, session: session) ?? true
    }
}
