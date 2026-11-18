import SwiftUI
import UIKit

/// Presents Continue-to-Dockside over the active UniMP and returns a grant payload via UniMP callback.
@MainActor
final class DocksideSessionGrantPresenter: NSObject, UIAdaptivePresentationControllerDelegate {
    static let shared = DocksideSessionGrantPresenter()

    private var hostingController: UIHostingController<KnowledgePlazaAccessSheet>?
    private var pendingCompletion: (([String: Any]) -> Void)?

    private override init() {
        super.init()
    }

    func presentGrant(
        displayName: String,
        avatarImage: UIImage?,
        completion: @escaping (_ payload: [String: Any]) -> Void
    ) {
        resolvePendingRequest(
            payload: Self.cancelledPayload,
            dismissSheet: true
        )

        guard let presenter = Self.topViewController() else {
            completion([
                "ok": false,
                "code": "PRESENT_FAILED",
                "message": "Unable to present Dockside continue sheet",
            ])
            return
        }
        pendingCompletion = completion

        let sheet = KnowledgePlazaAccessSheet(
            displayName: displayName,
            avatarImage: avatarImage,
            onContinue: { [weak self] in
                KnowledgePlazaProfileShareConsent.authorized = true
                self?.resolvePendingRequest(
                    payload: Self.makeGrantedPayload(displayName: displayName),
                    dismissSheet: true
                )
            },
            onCancel: { [weak self] in
                self?.resolvePendingRequest(
                    payload: Self.cancelledPayload,
                    dismissSheet: true
                )
            }
        )

        let host = UIHostingController(rootView: sheet)
        host.modalPresentationStyle = .pageSheet
        if let sheetController = host.sheetPresentationController {
            sheetController.detents = [.medium(), .large()]
            sheetController.prefersGrabberVisible = true
        }
        host.presentationController?.delegate = self
        hostingController = host
        presenter.present(host, animated: true) { [weak self, weak host] in
            host?.presentationController?.delegate = self
        }
    }

    func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
        guard let host = hostingController,
              presentationController.presentedViewController === host else { return }
        hostingController = nil
        resolvePendingRequest(
            payload: Self.cancelledPayload,
            dismissSheet: false
        )
    }

    private func resolvePendingRequest(
        payload: [String: Any],
        dismissSheet: Bool
    ) {
        guard let completion = pendingCompletion else {
            if dismissSheet {
                hostingController?.dismiss(animated: true)
                hostingController = nil
            }
            return
        }

        pendingCompletion = nil
        let host = hostingController
        hostingController = nil

        if dismissSheet, let host {
            host.dismiss(animated: true) {
                completion(payload)
            }
        } else {
            completion(payload)
        }
    }

    private static let cancelledPayload: [String: Any] = [
        "ok": false,
        "code": "CANCELLED",
        "message": "Continue cancelled",
    ]

    private static func makeGrantedPayload(displayName: String) -> [String: Any] {
        let token = SessionTokenStore(secureStore: KeychainStore()).accessToken ?? ""
        var payload: [String: Any] = [
            "ok": true,
            "accessToken": token,
            "displayName": displayName,
        ]
        if let avatar = UniMiniAppManager.hostAvatarDataURLPublic() {
            payload["avatarDataURL"] = avatar
        }
        if let cover = UniMiniAppManager.hostCoverDataURLPublic() {
            payload["coverDataURL"] = cover
        }
        return payload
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
