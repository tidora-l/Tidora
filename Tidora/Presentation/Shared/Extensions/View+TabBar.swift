import SwiftUI
import UIKit

extension View {
    /// Animates the root tab bar with push/pop and interactive swipe transitions.
    func hidesTabBar(_ hidden: Bool) -> some View {
        background(TabBarVisibilityController(hidden: hidden))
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
            guard desiredHidden != hidden || appliedHidden == nil else { return }
            desiredHidden = hidden
            guard viewIfLoaded?.window != nil else { return }
            apply(hidden: hidden, animated: true)
        }

        private func apply(hidden: Bool, animated: Bool) {
            guard let tabBarController else { return }
            let tabBar = tabBarController.tabBar
            guard appliedHidden != hidden || tabBar.isHidden != hidden else {
                tabBar.isUserInteractionEnabled = true
                return
            }

            let distance = tabBar.bounds.height
                + tabBarController.view.safeAreaInsets.bottom
                + 8
            let offscreen = CGAffineTransform(translationX: 0, y: distance)

            tabBar.layer.removeAllAnimations()
            tabBar.isUserInteractionEnabled = true
            tabBar.isHidden = false

            if !hidden, appliedHidden == true {
                tabBar.alpha = 0
                tabBar.transform = offscreen
            }

            let updates = {
                tabBar.alpha = hidden ? 0 : 1
                tabBar.transform = hidden ? offscreen : .identity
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
                    withDuration: 0.4,
                    delay: 0,
                    usingSpringWithDamping: 0.9,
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
            guard let tabBar = tabBarController?.tabBar else { return }
            appliedHidden = hidden
            tabBar.isUserInteractionEnabled = true
            tabBar.isHidden = hidden
            tabBar.alpha = 1
            tabBar.transform = .identity
            tabBar.superview?.setNeedsLayout()
            tabBar.superview?.layoutIfNeeded()
        }
    }
}
