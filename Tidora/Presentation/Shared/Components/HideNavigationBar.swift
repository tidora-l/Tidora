import SwiftUI
import UIKit

/// Forces the hosting UINavigationController bar hidden while this view is on screen,
/// and keeps the edge swipe-back gesture working without the system bar.
struct HideNavigationBar: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Controller {
        Controller()
    }

    func updateUIViewController(_ uiViewController: Controller, context: Context) {
        uiViewController.hideNavigationBar()
    }

    final class Controller: UIViewController, UIGestureRecognizerDelegate {
        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            hideNavigationBar(animated: animated)
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            hideNavigationBar(animated: false)
            navigationController?.interactivePopGestureRecognizer?.isEnabled = true
            navigationController?.interactivePopGestureRecognizer?.delegate = self
        }

        func hideNavigationBar(animated: Bool = false) {
            guard let navigationController, !navigationController.isNavigationBarHidden else { return }
            navigationController.setNavigationBarHidden(true, animated: animated)
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            (navigationController?.viewControllers.count ?? 0) > 1
        }
    }
}

extension View {
    func hideSystemNavigationBar() -> some View {
        background(HideNavigationBar())
            .toolbar(.hidden, for: .navigationBar)
            .toolbarBackground(.hidden, for: .navigationBar)
            .navigationBarBackButtonHidden(true)
    }

    /// Standard chrome for module sub-pages: top and bottom system bars hidden, custom header with back.
    func tidoraSubpage<Trailing: View>(
        _ title: String,
        eyebrow: String? = nil,
        showsBack: Bool = true,
        onBack: (() -> Void)? = nil,
        @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        VStack(spacing: 0) {
            TidoraSubpageHeader(
                title: title,
                eyebrow: eyebrow,
                showsBack: showsBack,
                onBack: onBack,
                trailing: trailing()
            )
            self
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
        .hideSystemNavigationBar()
        // Only hide on sub-pages. Never force-show from a root that stays mounted.
        .toolbar(showsBack ? .hidden : .automatic, for: .tabBar)
        .hidesTabBar(showsBack)
    }

    func tidoraSubpage(
        _ title: String,
        eyebrow: String? = nil,
        showsBack: Bool = true,
        onBack: (() -> Void)? = nil
    ) -> some View {
        tidoraSubpage(title, eyebrow: eyebrow, showsBack: showsBack, onBack: onBack) { EmptyView() }
    }
}

struct TidoraSubpageHeader<Trailing: View>: View {
    let title: String
    var eyebrow: String?
    var showsBack: Bool = true
    var onBack: (() -> Void)?
    var trailing: Trailing
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        HStack(spacing: 12) {
            if showsBack {
                Button {
                    if let onBack {
                        onBack()
                    } else {
                        dismiss()
                    }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .frame(width: 36, height: 36)
                        .background(WorkbenchTheme.surface)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
            }

            VStack(alignment: .leading, spacing: 2) {
                if let eyebrow, !eyebrow.isEmpty {
                    Text(eyebrow)
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(1.1)
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
                Text(title)
                    .font(.system(size: 22, weight: .bold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }

            Spacer(minLength: 0)

            trailing
        }
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.pageBackground)
    }
}
