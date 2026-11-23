import SwiftUI

struct ChallengePublicDetailPopup: View {
    let challenge: FishingChallenge
    var viewerUserID: String = ""
    var isBusy: Bool
    var onJoin: () -> Void
    var onClose: () -> Void

    private var joinRelation: ChallengeViewerJoinRelation {
        challenge.viewerJoinRelation(for: viewerUserID)
    }

    private var speciesText: String {
        if challenge.speciesScope == .anySpecies { return "Any species" }
        let joined = challenge.speciesNames.joined(separator: ", ")
        return joined.isEmpty ? "Specified" : joined
    }

    private var methodText: String {
        challenge.locksMethod
            ? (challenge.requiredMethodName ?? "Locked")
            : "Angler choice"
    }

    private var baitText: String {
        if challenge.locksBait,
           let id = challenge.requiredBaitCategoryID,
           let category = BaitCategory(rawValue: id) {
            return category.title
        }
        return challenge.locksBait ? "Locked" : "Angler choice"
    }

    private var whenText: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d · HH:mm"
        return "\(formatter.string(from: challenge.startsAt)) – \(formatter.string(from: challenge.endsAt))"
    }

    var body: some View {
        ChallengePKPopupChrome(
            title: challenge.name,
            subtitle: "Public matchup · \(challenge.participants.count)/\(challenge.capacity) seated",
            onClose: onClose
        ) {
            VStack(alignment: .leading, spacing: 12) {
                detailRow(title: "When", value: whenText)
                detailRow(title: "Win by", value: challenge.winRule.title)
                detailRow(title: "Species", value: speciesText)
                detailRow(title: "Method", value: methodText)
                detailRow(title: "Bait", value: baitText)
                detailRow(
                    title: "Photos",
                    value: challenge.requiresCatchPhoto ? "Catch photo required" : "Optional"
                )

                joinAction
                    .padding(.top, 6)
            }
        }
    }

    @ViewBuilder
    private var joinAction: some View {
        switch joinRelation {
        case .joined:
            statusBanner(
                title: "You're in this matchup",
                tint: WorkbenchTheme.mint.opacity(0.2),
                foreground: WorkbenchTheme.deepSea
            )
        case .requestPending:
            statusBanner(
                title: "Request sent · waiting for host",
                tint: WorkbenchTheme.amber.opacity(0.18),
                foreground: Color(red: 0.62, green: 0.38, blue: 0.08)
            )
        case .available:
            Button(action: onJoin) {
                Text(isBusy ? "Sending…" : "Request to join")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(WorkbenchTheme.deepSea.opacity(isBusy ? 0.55 : 1))
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(isBusy)
        }
    }

    private func statusBanner(title: String, tint: Color, foreground: Color) -> some View {
        Text(title)
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(tint)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func detailRow(title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.secondary)
                .frame(width: 72, alignment: .leading)
            Text(value)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
