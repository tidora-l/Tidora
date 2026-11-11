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

extension View {
    /// Dismisses the keyboard when the user taps outside the focused text field.
    func dismissKeyboardOnOutsideTap() -> some View {
        simultaneousGesture(
            TapGesture().onEnded { _ in
                KeyboardDismiss.hide()
            }
        )
    }
}
