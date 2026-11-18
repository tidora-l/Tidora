import AgoraRtcKit
import Combine
import Foundation
import UIKit

enum AgoraCallMode: String {
    case voice
    case video
}

@MainActor
final class AgoraCallSession: NSObject, ObservableObject {
    @Published private(set) var connectionState: String = "idle"
    @Published private(set) var remoteUid: UInt?
    @Published private(set) var isMuted = false
    @Published private(set) var isSpeakerOn = true
    @Published private(set) var isCameraOff = false
    @Published private(set) var lastError: String?

    private(set) var engine: AgoraRtcEngineKit?
    private let mode: AgoraCallMode
    private let localVideoView = AgoraVideoCanvasView()
    private let remoteVideoView = AgoraVideoCanvasView()

    var localCanvasView: UIView { localVideoView }
    var remoteCanvasView: UIView { remoteVideoView }

    init(mode: AgoraCallMode) {
        self.mode = mode
        super.init()
    }

    func start(
        appId: String,
        token: String,
        channelName: String,
        uid: UInt
    ) {
        lastError = nil
        connectionState = "connecting"

        let kit = AgoraRtcEngineKit.sharedEngine(withAppId: appId, delegate: self)
        engine = kit
        kit.setChannelProfile(.communication)
        kit.enableAudio()
        kit.setDefaultAudioRouteToSpeakerphone(true)
        kit.setEnableSpeakerphone(true)

        if mode == .video {
            kit.enableVideo()
            kit.enableLocalVideo(true)
            let localCanvas = AgoraRtcVideoCanvas()
            localCanvas.uid = 0
            localCanvas.view = localVideoView
            localCanvas.renderMode = .hidden
            kit.setupLocalVideo(localCanvas)
            kit.startPreview()
        } else {
            kit.disableVideo()
        }

        let code = kit.joinChannel(
            byToken: token,
            channelId: channelName,
            info: nil,
            uid: uid
        ) { [weak self] _, _, _ in
            Task { @MainActor in
                self?.connectionState = "joined"
            }
        }

        if code != 0 {
            lastError = "Unable to join call (\(code))"
            connectionState = "failed"
        }
    }

    func toggleMute() {
        isMuted.toggle()
        engine?.muteLocalAudioStream(isMuted)
    }

    func toggleSpeaker() {
        isSpeakerOn.toggle()
        engine?.setEnableSpeakerphone(isSpeakerOn)
    }

    func toggleCamera() {
        guard mode == .video else { return }
        isCameraOff.toggle()
        engine?.muteLocalVideoStream(isCameraOff)
        if isCameraOff {
            engine?.stopPreview()
        } else {
            engine?.startPreview()
        }
    }

    func switchCamera() {
        guard mode == .video else { return }
        engine?.switchCamera()
    }

    func hangUp() {
        engine?.leaveChannel(nil)
        engine?.stopPreview()
        AgoraRtcEngineKit.destroy()
        engine = nil
        remoteUid = nil
        connectionState = "ended"
    }

    private func bindRemoteVideo(uid: UInt) {
        guard mode == .video else { return }
        let canvas = AgoraRtcVideoCanvas()
        canvas.uid = uid
        canvas.view = remoteVideoView
        canvas.renderMode = .hidden
        engine?.setupRemoteVideo(canvas)
    }
}

extension AgoraCallSession: AgoraRtcEngineDelegate {
    nonisolated func rtcEngine(_ engine: AgoraRtcEngineKit, didJoinedOfUid uid: UInt, elapsed: Int) {
        Task { @MainActor in
            self.remoteUid = uid
            self.bindRemoteVideo(uid: uid)
            self.connectionState = "connected"
        }
    }

    nonisolated func rtcEngine(_ engine: AgoraRtcEngineKit, didOfflineOfUid uid: UInt, reason: AgoraUserOfflineReason) {
        Task { @MainActor in
            if self.remoteUid == uid {
                self.remoteUid = nil
                self.connectionState = "peerLeft"
            }
        }
    }

    nonisolated func rtcEngine(_ engine: AgoraRtcEngineKit, didOccurError errorCode: AgoraErrorCode) {
        Task { @MainActor in
            self.lastError = "Call error (\(errorCode.rawValue))"
        }
    }
}

final class AgoraVideoCanvasView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        clipsToBounds = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
}
