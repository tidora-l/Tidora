import SwiftUI

/// Toggles a presentation (fullScreenCover / sheet) without the system slide-up animation.
@MainActor
func withoutPresentationAnimation(_ body: () -> Void) {
    var transaction = Transaction()
    transaction.disablesAnimations = true
    withTransaction(transaction, body)
}

/// Content for a transparent fullScreenCover that slides in from the trailing edge like a push,
/// and supports an edge swipe to go back. Present with `withoutPresentationAnimation`.
struct SlideInCover<Content: View>: View {
    @Binding var isPresented: Bool
    var edgeSwipeEnabled: Bool = true
    @ViewBuilder var content: (_ close: @escaping () -> Void) -> Content

    @State private var offsetX: CGFloat = 0
    @State private var width: CGFloat = 0
    @State private var hasAppeared = false

    var body: some View {
        GeometryReader { geo in
            content(close)
                .frame(width: geo.size.width, height: geo.size.height)
                .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
                .shadow(color: .black.opacity(hasAppeared ? 0.12 : 0), radius: 12, x: -4)
                .offset(x: offsetX)
                .overlay(alignment: .leading) {
                    if edgeSwipeEnabled {
                        Color.clear
                            .frame(width: 22)
                            .contentShape(Rectangle())
                            .gesture(edgeSwipe)
                    }
                }
                .onAppear {
                    width = geo.size.width
                    offsetX = geo.size.width
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.92)) {
                        offsetX = 0
                        hasAppeared = true
                    }
                }
        }
        .ignoresSafeArea(.keyboard)
        .presentationBackground(.clear)
    }

    private func close() {
        withAnimation(.easeInOut(duration: 0.26)) {
            offsetX = width
            hasAppeared = false
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.27) {
            withoutPresentationAnimation { isPresented = false }
        }
    }

    private var edgeSwipe: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                offsetX = max(0, value.translation.width)
            }
            .onEnded { value in
                let shouldClose = value.translation.width > width * 0.33
                    || value.predictedEndTranslation.width > width * 0.6
                if shouldClose {
                    close()
                } else {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) {
                        offsetX = 0
                    }
                }
            }
    }
}
