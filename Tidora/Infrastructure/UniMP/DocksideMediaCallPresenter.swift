import SwiftUI
import UIKit

/// Presents the native Agora call UI over the active UniMP surface.
@MainActor
final class DocksideMediaCallPresenter {
    static let shared = DocksideMediaCallPresenter()

    private var hostingController: UIHostingController<CallView>?
    /// Keep token provider alive for the whole call. APIClient only holds it weakly.
    private var tokenStore: SessionTokenStore?

    private init() {}

    func present(
        mode: AgoraCallMode,
        peerName: String,
        peerAvatarURL: String?,
        peerId: String?,
        conversationId: String?,
        completion: @escaping (_ payload: [String: Any]) -> Void
    ) {
        dismissIfNeeded()

        // App ID + Certificate live on the server. iOS only uses appId from /api/rtc/token.
        let store = SessionTokenStore(secureStore: KeychainStore())
        guard let accessToken = store.accessToken, !accessToken.isEmpty else {
            completion([
                "ok": false,
                "code": "NOT_SIGNED_IN",
                "message": "Sign in on Tidora first",
                "mode": mode.rawValue,
            ])
            return
        }
        tokenStore = store

        let apiClient = URLSessionAPIClient(tokenProvider: store)
        let remote = RtcRemote(apiClient: apiClient)
        let trimmedAvatar = peerAvatarURL?.trimmingCharacters(in: .whitespacesAndNewlines)
        let viewModel = CallViewModel(
            peerName: peerName.isEmpty ? "Angler" : peerName,
            peerAvatarURL: (trimmedAvatar?.isEmpty == false) ? trimmedAvatar : nil,
            mode: mode,
            conversationId: conversationId,
            peerId: peerId,
            rtcRemote: remote
        )

        let root = CallView(viewModel: viewModel) { [weak self] in
            self?.dismissIfNeeded()
        }
        let host = UIHostingController(rootView: root)
        host.modalPresentationStyle = .fullScreen
        hostingController = host

        guard let presenter = Self.topViewController() else {
            tokenStore = nil
            completion([
                "ok": false,
                "code": "PRESENT_FAILED",
                "message": "Unable to present call UI",
                "mode": mode.rawValue,
            ])
            return
        }

        presenter.present(host, animated: true) {
            completion([
                "ok": true,
                "mode": mode.rawValue,
                "peerId": peerId ?? "",
                "conversationId": conversationId ?? "",
            ])
        }
    }

    private func dismissIfNeeded() {
        hostingController?.dismiss(animated: true)
        hostingController = nil
        tokenStore = nil
    }

    private static func topViewController(
        base: UIViewController? = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .first(where: \.isKeyWindow)?
            .rootViewController
    ) -> UIViewController? {
        if let nav = base as? UINavigationController {
            return topViewController(base: nav.visibleViewController)
        }
        if let tab = base as? UITabBarController {
            return topViewController(base: tab.selectedViewController)
        }
        if let presented = base?.presentedViewController {
            return topViewController(base: presented)
        }
        return base
    }
}
