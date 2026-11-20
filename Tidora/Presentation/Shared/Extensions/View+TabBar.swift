import SwiftUI
import UIKit

extension View {
    /// Hides the root tab bar while this view is visible.
    /// Prefer calling with `true` only on pushed sub-pages; avoid forcing `false`
    /// from a root that stays mounted under a NavigationStack (it fights children).
    func hidesTabBar(_ hidden: Bool) -> some View {
        modifier(TabBarHiddenModifier(hidden: hidden))
    }
}

private struct TabBarHiddenModifier: ViewModifier {
    let hidden: Bool

    func body(content: Content) -> some View {
        if hidden {
            content.background(TabBarVisibilityController(hidden: true))
        } else {
            content
        }
    }
}

private struct TabBarVisibilityController: UIViewControllerRepresentable {
    let hidden: Bool

    func makeUIViewController(context: Context) -> Controller {
        Controller(hidden: hidden)
    }

    func updateUIViewController(_ uiViewController: Controller, context: Context) {
        uiViewController.setDesiredHidden(hidden)
    }

    final class Controller: UIViewController {
        private(set) var desiredHidden: Bool
        private var appliedHidden: Bool?

        init(hidden: Bool) {
            desiredHidden = hidden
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
            apply(hidden: desiredHidden, animated: animated)
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            finalize(hidden: desiredHidden)
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            guard desiredHidden else { return }
            apply(hidden: false, animated: animated)
        }

        override func viewDidDisappear(_ animated: Bool) {
            super.viewDidDisappear(animated)
            guard desiredHidden else { return }
            finalize(hidden: false)
        }

        func setDesiredHidden(_ hidden: Bool) {
            desiredHidden = hidden
            guard viewIfLoaded?.window != nil else { return }
            apply(hidden: hidden, animated: true)
        }

        private func resolveTabBarController() -> UITabBarController? {
            if let tabBarController { return tabBarController }

            // Parent chain only: views inside a modal cover must not touch the tab bar beneath.
            var current: UIViewController? = parent
            while let vc = current {
                if let tab = vc as? UITabBarController { return tab }
                if let tab = vc.tabBarController { return tab }
                current = vc.parent
            }
            return nil
        }

        private func apply(hidden: Bool, animated: Bool) {
            guard let tabBarController = resolveTabBarController() else { return }
            let tabBar = tabBarController.tabBar
            guard appliedHidden != hidden || tabBar.isHidden != hidden || (hidden && tabBar.alpha > 0.01) else {
                tabBar.isUserInteractionEnabled = !hidden
                return
            }

            let distance = max(tabBar.bounds.height, 49)
                + tabBarController.view.safeAreaInsets.bottom
                + 12
            let offscreen = CGAffineTransform(translationX: 0, y: distance)

            tabBar.layer.removeAllAnimations()
            tabBar.isUserInteractionEnabled = !hidden
            // Keep the view in hierarchy while animating out so transform works.
            tabBar.isHidden = false

            if !hidden, appliedHidden == true {
                tabBar.alpha = 0
                tabBar.transform = offscreen
            }

            let updates = {
                tabBar.alpha = hidden ? 0 : 1
                tabBar.transform = hidden ? offscreen : .identity
                tabBar.isUserInteractionEnabled = !hidden
                tabBarController.view.layoutIfNeeded()
            }

            if animated, let coordinator = transitionCoordinator {
                coordinator.animate(alongsideTransition: { _ in
                    updates()
                }, completion: { [weak self] context in
                    let finalHidden = context.isCancelled ? !hidden : hidden
                    self?.finalize(hidden: finalHidden)
                })
            } else if animated {
                UIView.animate(
                    withDuration: 0.32,
                    delay: 0,
                    usingSpringWithDamping: 0.92,
                    initialSpringVelocity: 0,
                    options: [.beginFromCurrentState, .allowUserInteraction],
                    animations: updates,
                    completion: { [weak self] _ in
                        self?.finalize(hidden: hidden)
                    }
                )
            } else {
                updates()
                finalize(hidden: hidden)
            }
        }

        private func finalize(hidden: Bool) {
            guard let tabBarController = resolveTabBarController() else { return }
            let tabBar = tabBarController.tabBar
            appliedHidden = hidden
            tabBar.isHidden = hidden
            tabBar.isUserInteractionEnabled = !hidden
            tabBar.alpha = hidden ? 0 : 1
            tabBar.transform = hidden ? CGAffineTransform(translationX: 0, y: 120) : .identity
            tabBar.superview?.setNeedsLayout()
            tabBar.superview?.layoutIfNeeded()
        }
    }
}
