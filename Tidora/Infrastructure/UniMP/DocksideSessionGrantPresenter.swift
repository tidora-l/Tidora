import SwiftUI
import UIKit

/// Presents Continue-to-Dockside over the active UniMP and returns a grant payload via UniMP callback.
@MainActor
final class DocksideSessionGrantPresenter {
    static let shared = DocksideSessionGrantPresenter()

    private var hostingController: UIHostingController<KnowledgePlazaAccessSheet>?

    private init() {}

    func presentGrant(
        displayName: String,
        avatarImage: UIImage?,
        completion: @escaping (_ payload: [String: Any]) -> Void
    ) {
        dismissIfNeeded()

        let sheet = KnowledgePlazaAccessSheet(
            displayName: displayName,
            avatarImage: avatarImage,
            onContinue: { [weak self] in
                KnowledgePlazaProfileShareConsent.authorized = true
                self?.dismissIfNeeded()
                completion(Self.makeGrantedPayload(displayName: displayName))
            },
            onCancel: { [weak self] in
                self?.dismissIfNeeded()
                completion([
                    "ok": false,
                    "code": "CANCELLED",
                    "message": "Continue cancelled",
                ])
            }
        )

        let host = UIHostingController(rootView: sheet)
        host.modalPresentationStyle = .pageSheet
        if let sheetController = host.sheetPresentationController {
            sheetController.detents = [.medium(), .large()]
            sheetController.prefersGrabberVisible = true
        }
        hostingController = host

        guard let presenter = Self.topViewController() else {
            completion([
                "ok": false,
                "code": "PRESENT_FAILED",
                "message": "Unable to present Dockside continue sheet",
            ])
            return
        }
        presenter.present(host, animated: true)
    }

    private func dismissIfNeeded() {
        hostingController?.dismiss(animated: true)
        hostingController = nil
    }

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
