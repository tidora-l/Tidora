import SwiftUI

/// Centered modal shell used by challenge join-request and public-detail popups.
struct ChallengePKPopupChrome<Content: View>: View {
    var title: String
    var subtitle: String? = nil
    /// Asset name for the top badge (PK mark, success, fail, …).
    var badgeImageName: String = "challenge_pk_badge"
    var badgeSize: CGFloat = 92
    /// When false, backdrop taps and the X button are hidden (forced choice flows).
    var allowsDismiss: Bool = true
    var onClose: () -> Void
    @ViewBuilder var content: () -> Content

    var body: some View {
        ZStack {
            Color.black.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture {
                    guard allowsDismiss else { return }
                    onClose()
                }

            VStack(spacing: 0) {
                Image(badgeImageName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: badgeSize, height: badgeSize)
                    .padding(.top, 8)
                    .accessibilityHidden(true)

                Text(title)
                    .font(.system(size: 22, weight: .bold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .multilineTextAlignment(.center)
                    .padding(.top, 10)
                    .padding(.horizontal, 20)

                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 13))
                        .foregroundStyle(WorkbenchTheme.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 6)
                        .padding(.horizontal, 22)
                }

                content()
                    .padding(.top, 16)
                    .padding(.horizontal, 18)
                    .padding(.bottom, 18)
            }
            .frame(maxWidth: 360)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .shadow(color: .black.opacity(0.18), radius: 28, y: 14)
            .overlay(alignment: .topTrailing) {
                if allowsDismiss {
                    Button(action: onClose) {
                        Image(systemName: "xmark")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(WorkbenchTheme.secondary)
                            .frame(width: 30, height: 30)
                            .background(WorkbenchTheme.pageBackground)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .padding(12)
                    .accessibilityLabel("Close")
                }
            }
            .padding(.horizontal, 28)
        }
    }
}
