import SwiftUI
import UIKit

struct CallView: View {
    @StateObject var viewModel: CallViewModel
    var onClose: () -> Void

    private let controlIconSize: CGFloat = 58
    private let hangUpSize: CGFloat = 68

    var body: some View {
        ZStack {
            backgroundLayer
            videoLayer
            VStack(spacing: 0) {
                topBar
                Spacer(minLength: 0)
                if case let .failed(message) = viewModel.phase {
                    Text(message)
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 12)
                        .background(Color.black.opacity(0.45), in: Capsule())
                        .padding(.bottom, 16)
                }
                bottomControls
            }
            .padding(.bottom, 28)
        }
        .ignoresSafeArea()
        .statusBarHidden(false)
        .task {
            await viewModel.startIfNeeded()
        }
        .onChange(of: viewModel.phase) { _, phase in
            if case .ended = phase {
                onClose()
            }
        }
        .onDisappear {
            viewModel.stopRingtone()
        }
    }

    // MARK: - Layers

    private var backgroundLayer: some View {
        LinearGradient(
            colors: [
                Color(red: 0.07, green: 0.09, blue: 0.12),
                Color(red: 0.10, green: 0.14, blue: 0.18),
                Color(red: 0.05, green: 0.06, blue: 0.08)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
    }

    @ViewBuilder
    private var videoLayer: some View {
        if viewModel.mode == .video, let session = viewModel.session, hasRemotePeer {
            ZStack {
                AgoraVideoContainer(view: session.remoteCanvasView)
                    .ignoresSafeArea()

                VStack {
                    HStack {
                        Spacer()
                        AgoraVideoContainer(view: session.localCanvasView)
                            .frame(width: 104, height: 148)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(Color.white.opacity(0.35), lineWidth: 1)
                            )
                            .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                            .padding(.top, 64)
                            .padding(.trailing, 16)
                    }
                    Spacer()
                }
            }
        } else {
            ZStack {
                waitingStage
                if viewModel.mode == .video, let session = viewModel.session {
                    VStack {
                        HStack {
                            Spacer()
                            AgoraVideoContainer(view: session.localCanvasView)
                                .frame(width: 104, height: 148)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                                        .stroke(Color.white.opacity(0.35), lineWidth: 1)
                                )
                                .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
                                .padding(.top, 64)
                                .padding(.trailing, 16)
                        }
                        Spacer()
                    }
                }
            }
        }
    }

    private var waitingStage: some View {
        VStack(spacing: 20) {
            Spacer()
            peerAvatar
            Text(viewModel.peerName)
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(.white)
            Text(statusLabel)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(Color.white.opacity(0.72))
            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
    }

    private var peerAvatar: some View {
        ZStack {
            Circle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 168, height: 168)
            Circle()
                .fill(Color(red: 0.18, green: 0.32, blue: 0.36))
                .frame(width: 132, height: 132)
            if let url = viewModel.peerAvatarURL, !url.isEmpty {
                CachedRemoteImage(
                    urlString: url,
                    contentMode: .fill,
                    placeholder: Color.clear
                )
                .frame(width: 132, height: 132)
                .clipShape(Circle())
            } else {
                Text(initials)
                    .font(.system(size: 44, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
            }
        }
    }

    // MARK: - Chrome

    private var topBar: some View {
        VStack(spacing: 6) {
            if viewModel.mode == .video, hasRemotePeer {
                Text(viewModel.peerName)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                Text(statusLabel)
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.78))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 58)
        .padding(.bottom, 18)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0.55), Color.black.opacity(0)],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
        )
    }

    private var bottomControls: some View {
        VStack(spacing: 22) {
            HStack(spacing: 22) {
                if let session = viewModel.session {
                    roundControl(
                        systemName: session.isMuted ? "mic.slash.fill" : "mic.fill",
                        label: session.isMuted ? "Unmute" : "Mute",
                        active: session.isMuted
                    ) {
                        session.toggleMute()
                    }
                    roundControl(
                        systemName: session.isSpeakerOn ? "speaker.wave.2.fill" : "speaker.fill",
                        label: "Audio",
                        active: false
                    ) {
                        session.toggleSpeaker()
                    }
                    if viewModel.mode == .video {
                        roundControl(
                            systemName: session.isCameraOff ? "video.slash.fill" : "video.fill",
                            label: session.isCameraOff ? "Camera" : "Stop",
                            active: session.isCameraOff
                        ) {
                            session.toggleCamera()
                        }
                        roundControl(
                            systemName: "arrow.triangle.2.circlepath.camera.fill",
                            label: "Flip",
                            active: false
                        ) {
                            session.switchCamera()
                        }
                    }
                }
            }

            Button {
                viewModel.hangUp()
                onClose()
            } label: {
                Image(systemName: isFailed ? "xmark" : "phone.down.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: hangUpSize, height: hangUpSize)
                    .background(Color(red: 0.90, green: 0.22, blue: 0.24))
                    .clipShape(Circle())
                    .shadow(color: Color.black.opacity(0.28), radius: 8, y: 3)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isFailed ? "Close" : "End call")
        }
        .padding(.top, 28)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [Color.black.opacity(0), Color.black.opacity(0.62)],
                startPoint: .top,
                endPoint: .bottom
            )
            .allowsHitTesting(false)
        )
    }

    private func roundControl(
        systemName: String,
        label: String,
        active: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                Image(systemName: systemName)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(active ? .black : .white)
                    .frame(width: controlIconSize, height: controlIconSize)
                    .background(active ? Color.white : Color.white.opacity(0.18))
                    .clipShape(Circle())
                Text(label)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.85))
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - State

    private var hasRemotePeer: Bool {
        viewModel.session?.remoteUid != nil
    }

    private var isFailed: Bool {
        if case .failed = viewModel.phase { return true }
        return false
    }

    private var statusLabel: String {
        if let error = viewModel.session?.lastError, !error.isEmpty {
            return error
        }
        switch viewModel.phase {
        case .preparing:
            return "Connecting…"
        case .inCall:
            if viewModel.session?.remoteUid != nil {
                return viewModel.mode == .video ? "Connected" : "Voice call"
            }
            if viewModel.session?.connectionState == "peerLeft" {
                return "Call ended by peer"
            }
            return "Calling…"
        case let .failed(message):
            return message
        case .ended:
            return "Call ended"
        }
    }

    private var initials: String {
        let parts = viewModel.peerName.split(separator: " ")
        let chars = parts.prefix(2).compactMap { $0.first.map(String.init) }
        let value = chars.joined()
        return value.isEmpty ? "A" : value.uppercased()
    }
}

private struct AgoraVideoContainer: UIViewRepresentable {
    let view: UIView

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = .black
        view.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            view.topAnchor.constraint(equalTo: container.topAnchor),
            view.bottomAnchor.constraint(equalTo: container.bottomAnchor)
        ])
        return container
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}
