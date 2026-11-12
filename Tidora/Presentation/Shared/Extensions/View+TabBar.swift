import SwiftUI

extension View {
    /// Hides or shows the root TabView bar with a natural ease transition.
    func hidesTabBar(_ hidden: Bool) -> some View {
        toolbar(hidden ? .hidden : .visible, for: .tabBar)
            .animation(.easeInOut(duration: 0.32), value: hidden)
    }
}
