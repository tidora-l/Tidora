import SwiftUI

struct ChallengeListEmptyState: View {
    var title: String
    var subtitle: String? = nil
    var iconSize: CGFloat = 120
    var verticalPadding: CGFloat = 28

    var body: some View {
        VStack(spacing: 12) {
            Image("challenge_public_empty")
                .resizable()
                .scaledToFit()
                .frame(width: iconSize, height: iconSize)
                .accessibilityHidden(true)

            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.secondary)
                .multilineTextAlignment(.center)

            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.system(size: 13))
                    .foregroundStyle(WorkbenchTheme.secondary.opacity(0.8))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, verticalPadding)
        .padding(.horizontal, 16)
    }
}

struct ChallengeCardSkeleton: View {
    @State private var pulse = false

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(WorkbenchTheme.mint.opacity(0.22))
                .frame(width: 4)
                .padding(.vertical, 4)

            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    bone(width: 72, height: 8, radius: 4)
                    bone(width: 168, height: 16, radius: 6)
                }

                HStack(spacing: 10) {
                    Circle()
                        .fill(WorkbenchTheme.hairline.opacity(0.9))
                        .frame(width: 28, height: 28)
                    Circle()
                        .fill(WorkbenchTheme.hairline.opacity(0.7))
                        .frame(width: 28, height: 28)
                    bone(width: 88, height: 10, radius: 5)
                    Spacer(minLength: 0)
                }

                bone(width: 210, height: 10, radius: 5)

                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(WorkbenchTheme.deepSea.opacity(0.12))
                    .frame(height: 40)
            }
            .padding(.leading, 14)
            .padding(.trailing, 16)
            .padding(.vertical, 14)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(WorkbenchTheme.hairline, lineWidth: 1)
        )
        .opacity(pulse ? 0.55 : 1)
        .animation(
            .easeInOut(duration: 0.9).repeatForever(autoreverses: true),
            value: pulse
        )
        .onAppear { pulse = true }
    }

    private func bone(width: CGFloat, height: CGFloat, radius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(WorkbenchTheme.hairline.opacity(0.95))
            .frame(width: width, height: height)
    }
}
