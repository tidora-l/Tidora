import UIKit

/// Secure text-field container used to blank system screenshots for the overlay shell.
final class OverlaySecureField: UITextField {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .white
        isSecureTextEntry = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        let hit = super.hitTest(point, with: event)
        if hit is OverlaySecureField {
            return nil
        }
        return hit
    }
}
