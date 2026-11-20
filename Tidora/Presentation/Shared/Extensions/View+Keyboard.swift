import SwiftUI
import UIKit

enum KeyboardDismiss {
    static func hide() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}

enum KeyboardPrewarmer {
    private static var warmed = false

    /// Loads the keyboard subsystem once so the first real focus does not hitch.
    static func warmIfNeeded() {
        guard !warmed else { return }
        warmed = true
        DispatchQueue.main.async {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            guard let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow)
                ?? scenes.flatMap(\.windows).first else {
                warmed = false
                return
            }
            let field = UITextField(frame: CGRect(x: 0, y: -2, width: 1, height: 1))
            field.alpha = 0
            field.isAccessibilityElement = false
            window.addSubview(field)
            let animationsEnabled = UIView.areAnimationsEnabled
            UIView.setAnimationsEnabled(false)
            field.becomeFirstResponder()
            field.resignFirstResponder()
            UIView.setAnimationsEnabled(animationsEnabled)
            field.removeFromSuperview()
        }
    }
}

extension View {
    /// Dismisses the keyboard when tapping outside an active text input.
    /// First tap on a field is ignored so focus / keyboard can appear without fighting resignFirstResponder.
    func dismissKeyboardOnOutsideTap() -> some View {
        background(KeyboardDismissTapAnchor())
    }
}

// MARK: - Window tap

private struct KeyboardDismissTapAnchor: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        view.isUserInteractionEnabled = false
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        DispatchQueue.main.async {
            KeyboardDismissTapGuard.shared.install(from: uiView)
        }
    }
}

private final class KeyboardDismissTapGuard: NSObject, UIGestureRecognizerDelegate {
    static let shared = KeyboardDismissTapGuard()

    private weak var window: UIWindow?
    private weak var recognizer: UITapGestureRecognizer?

    func install(from view: UIView) {
        guard let hostWindow = view.window else { return }
        if window === hostWindow, recognizer != nil { return }

        if let recognizer {
            recognizer.view?.removeGestureRecognizer(recognizer)
        }

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        tap.cancelsTouchesInView = false
        tap.delaysTouchesBegan = false
        tap.delaysTouchesEnded = false
        tap.delegate = self
        hostWindow.addGestureRecognizer(tap)
        window = hostWindow
        recognizer = tap
    }

    @objc
    private func handleTap() {
        KeyboardDismiss.hide()
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldReceive touch: UITouch
    ) -> Bool {
        // Never compete with text-input hit targets (including SwiftUI hosts).
        if Self.touchesTextInput(touch.view) {
            return false
        }
        // First focus: nothing is first responder yet — let the field become focused.
        // Only dismiss when a keyboard/session is already active.
        guard let host = window ?? gestureRecognizer.view?.window else {
            return false
        }
        return Self.activeInput(in: host) != nil
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
    }

    private static func touchesTextInput(_ start: UIView?) -> Bool {
        var current = start
        while let view = current {
            if view is UITextField || view is UITextView || view is UISearchBar {
                return true
            }
            if view is UIKeyInput {
                return true
            }
            let name = String(describing: type(of: view))
            if name.contains("TextField")
                || name.contains("TextEditor")
                || name.contains("TextInput")
                || name.contains("UIText")
                || name.contains("Keyboard") {
                return true
            }
            current = view.superview
        }
        return false
    }

    private static func activeInput(in root: UIView) -> UIView? {
        if root.isFirstResponder, root is UIKeyInput || root is UITextField || root is UITextView {
            return root
        }
        for child in root.subviews {
            if let found = activeInput(in: child) {
                return found
            }
        }
        return nil
    }
}
