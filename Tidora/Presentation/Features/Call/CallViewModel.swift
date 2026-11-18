import AVFoundation
import Combine
import Foundation

@MainActor
final class CallViewModel: ObservableObject {
    enum Phase: Equatable {
        case preparing
        case inCall
        case failed(String)
        case ended
    }

    @Published private(set) var phase: Phase = .preparing
    @Published private(set) var statusText = "Connecting…"
    @Published var session: AgoraCallSession?

    let peerName: String
    let peerAvatarURL: String?
    let mode: AgoraCallMode
    private let conversationId: String?
    private let peerId: String?
    private let rtcRemote: RtcRemote
    private let ringtone = CallRingtonePlayer()
    private var didStart = false
    private var cancellables = Set<AnyCancellable>()

    init(
        peerName: String,
        peerAvatarURL: String?,
        mode: AgoraCallMode,
        conversationId: String?,
        peerId: String?,
        rtcRemote: RtcRemote
    ) {
        self.peerName = peerName
        self.peerAvatarURL = peerAvatarURL
        self.mode = mode
        self.conversationId = conversationId
        self.peerId = peerId
        self.rtcRemote = rtcRemote
    }

    func startIfNeeded() async {
        guard !didStart else { return }
        didStart = true
        phase = .preparing
        statusText = "Preparing call…"

        do {
            try await requestPermissions()
            let token = try await rtcRemote.fetchToken(
                mode: mode.rawValue,
                conversationId: conversationId,
                peerId: peerId
            )
            let call = AgoraCallSession(mode: mode)
            session = call
            bindSession(call)
            call.start(
                appId: token.appId,
                token: token.token,
                channelName: token.channelName,
                uid: token.uid
            )
            phase = .inCall
            statusText = "Calling…"
            ringtone.start()
        } catch {
            stopRingtone()
            let message = (error as? LocalizedError)?.errorDescription
                ?? error.localizedDescription
            phase = .failed(message.isEmpty ? "Unable to start call" : message)
            statusText = "Call failed"
        }
    }

    func hangUp() {
        stopRingtone()
        session?.hangUp()
        phase = .ended
        statusText = "Call ended"
    }

    func stopRingtone() {
        ringtone.stop()
    }

    private func bindSession(_ call: AgoraCallSession) {
        cancellables.removeAll()

        call.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)

        call.$remoteUid
            .receive(on: RunLoop.main)
            .sink { [weak self] remoteUid in
                guard let self else { return }
                if remoteUid != nil {
                    self.stopRingtone()
                    self.statusText = self.mode == .video ? "Connected" : "Voice call"
                }
            }
            .store(in: &cancellables)

        call.$connectionState
            .receive(on: RunLoop.main)
            .sink { [weak self] state in
                guard let self else { return }
                if state == "peerLeft" || state == "ended" || state == "failed" {
                    self.stopRingtone()
                }
            }
            .store(in: &cancellables)
    }

    private func requestPermissions() async throws {
        let mic = await AVCaptureDevice.requestAccess(for: .audio)
        guard mic else {
            throw CallSetupError.microphoneDenied
        }
        if mode == .video {
            let camera = await AVCaptureDevice.requestAccess(for: .video)
            guard camera else {
                throw CallSetupError.cameraDenied
            }
        }
    }
}

enum CallSetupError: LocalizedError {
    case microphoneDenied
    case cameraDenied

    var errorDescription: String? {
        switch self {
        case .microphoneDenied:
            return "Microphone permission is required for calls."
        case .cameraDenied:
            return "Camera permission is required for video calls."
        }
    }
}
