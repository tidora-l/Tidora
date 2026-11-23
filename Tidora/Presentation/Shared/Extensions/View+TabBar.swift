import SwiftUI
import UIKit

extension View {
    /// Hides the root tab bar while this view wants it hidden.
    /// Uses SwiftUI tab-bar toolbar (avoids UIKit transform drift that left the bar mid-screen).
    func hidesTabBar(_ hidden: Bool) -> some View {
        modifier(TabBarHiddenModifier(hidden: hidden))
    }
}

private struct TabBarHiddenModifier: ViewModifier {
    let hidden: Bool

    func body(content: Content) -> some View {
        content
            // Prefer `.visible` when showing so a sibling tab that still mounts
            // `.hidden` cannot leave the bar offset/invisible after return home.
            .toolbar(hidden ? .hidden : .visible, for: .tabBar)
            .background(TabBarChromeResetController(shouldShow: !hidden))
    }
}

/// Clears leftover UIKit chrome (transform / alpha / isHidden) from older hide logic
/// and from interrupted animations when returning to a root that should show the bar.
private struct TabBarChromeResetController: UIViewControllerRepresentable {
    let shouldShow: Bool

    func makeUIViewController(context: Context) -> Controller {
        Controller(shouldShow: shouldShow)
    }

    func updateUIViewController(_ uiViewController: Controller, context: Context) {
        uiViewController.shouldShow = shouldShow
        uiViewController.resetIfNeeded()
    }

    final class Controller: UIViewController {
        var shouldShow: Bool

        init(shouldShow: Bool) {
            self.shouldShow = shouldShow
            super.init(nibName: nil, bundle: nil)
            view.isUserInteractionEnabled = false
            view.backgroundColor = .clear
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            resetIfNeeded()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            resetIfNeeded()
        }

        func resetIfNeeded() {
            guard shouldShow else { return }
            guard let tabBar = resolveTabBarController()?.tabBar else { return }

            tabBar.layer.removeAllAnimations()
            tabBar.transform = .identity
            tabBar.alpha = 1
            tabBar.isHidden = false
            tabBar.isUserInteractionEnabled = true
            tabBar.superview?.setNeedsLayout()
            tabBar.superview?.layoutIfNeeded()
        }

        private func resolveTabBarController() -> UITabBarController? {
            if let tabBarController { return tabBarController }

            var current: UIViewController? = parent
            while let vc = current {
                if let tab = vc as? UITabBarController { return tab }
                if let tab = vc.tabBarController { return tab }
                current = vc.parent
            }
            return nil
        }
    }
}
