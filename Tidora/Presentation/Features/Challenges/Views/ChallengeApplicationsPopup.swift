import SwiftUI
import UIKit

struct ChallengeApplicationsPopup: View {
    let challenge: FishingChallenge
    var isBusy: Bool
    var currentUserID: String = ""
    var currentUserAvatar: UIImage? = nil
    var onAccept: (String) -> Void
    var onDecline: (String) -> Void
    var onClose: () -> Void

    private var pending: [ChallengeApplication] {
        challenge.applications.filter { $0.status == .pending }
    }

    var body: some View {
        ChallengePKPopupChrome(
            title: "Join requests",
            subtitle: pending.isEmpty
                ? "No pending requests right now."
                : "Review anglers who asked to join this public matchup.",
            onClose: onClose
        ) {
            if pending.isEmpty {
                emptyState
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 10) {
                        ForEach(pending) { application in
                            applicationRow(application)
                        }
                    }
                }
                .frame(maxHeight: 320)
            }
        }
    }

    private var emptyState: some View {
        ChallengeListEmptyState(
            title: "Inbox clear",
            iconSize: 110,
            verticalPadding: 20
        )
    }

    private func applicationAvatarURL(_ application: ChallengeApplication) -> String? {
        let stored = application.avatarURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return stored.isEmpty ? nil : stored
    }

    private func applicationRow(_ application: ChallengeApplication) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                ChallengeUserAvatar(
                    name: application.displayName,
                    localImage: application.applicantID == currentUserID ? currentUserAvatar : nil,
                    remoteURL: applicationAvatarURL(application),
                    size: 36,
                    fontSize: 13,
                    showsRing: false
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text(application.displayName)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .lineLimit(1)
                    Text("Pending")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.amber)
                }
                Spacer(minLength: 0)
            }

            if let message = application.message, !message.isEmpty {
                Text(message)
                    .font(.system(size: 13))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 8) {
                Button {
                    onAccept(application.id)
                } label: {
                    Text(isBusy ? "Working…" : "Accept")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(WorkbenchTheme.deepSea.opacity(isBusy ? 0.55 : 1))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(isBusy)

                Button {
                    onDecline(application.id)
                } label: {
                    Text("Decline")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(WorkbenchTheme.pageBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(isBusy)
            }
        }
        .padding(14)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

}
