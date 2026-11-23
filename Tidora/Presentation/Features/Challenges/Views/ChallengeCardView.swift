import SwiftUI
import UIKit

struct ChallengeCardView: View {
    let challenge: FishingChallenge
    var showsApplyHint: Bool = false
    /// Compact public-list style: shorter meta row and optional join CTA on the card.
    var style: Style = .standard
    var isJoinBusy: Bool = false
    var onJoin: (() -> Void)? = nil
    var onOpenDetail: (() -> Void)? = nil

    enum Style {
        case standard
        case publicCompact
    }

    /// When set, card can show “Awaiting” for early-exit log rows still waiting on opponent.
    var viewerUserID: String? = nil
    /// Signed-in angler's on-device photo cache, used when this card includes them.
    var viewerLocalAvatar: UIImage? = nil

    private var status: ChallengeLifecycleStatus {
        challenge.lifecycleStatus()
    }

    private var isAwaitingSettlement: Bool {
        guard let viewerUserID else { return false }
        return challenge.isAwaitingOpponentSettlement(for: viewerUserID)
    }

    private var statusTitle: String {
        if isAwaitingSettlement { return "Awaiting" }
        return status.title
    }

    private var displayStatusColor: Color {
        if isAwaitingSettlement { return WorkbenchTheme.amber }
        return statusColor
    }

    private var speciesText: String {
        if challenge.speciesScope == .anySpecies {
            return "Any species"
        }
        let joined = challenge.speciesNames.joined(separator: ", ")
        return joined.isEmpty ? "Specified" : joined
    }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(displayStatusColor)
                .frame(width: 4)
                .padding(.vertical, 4)

            VStack(alignment: .leading, spacing: style == .publicCompact ? 12 : 14) {
                VStack(alignment: .leading, spacing: style == .publicCompact ? 12 : 14) {
                    HStack(alignment: .top, spacing: 12) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(statusTitle.uppercased())
                                .font(.system(size: 10, weight: .bold))
                                .tracking(0.9)
                                .foregroundStyle(displayStatusColor)

                            Text(challenge.name)
                                .font(.system(size: style == .publicCompact ? 17 : 18, weight: .bold, design: .serif))
                                .foregroundStyle(WorkbenchTheme.ink)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer(minLength: 8)

                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.secondary.opacity(0.7))
                            .padding(.top, 4)
                    }

                    opponentsRow

                    if style == .publicCompact {
                        compactMetaRow
                    } else {
                        Divider().overlay(WorkbenchTheme.hairline)

                        HStack(spacing: 0) {
                            metaBlock(title: "When", value: shortWhen)
                            metaBlock(title: "Rule", value: challenge.winRule.shortTitle)
                            metaBlock(title: "Species", value: speciesText)
                        }
                    }

                    if showsApplyHint, style != .publicCompact {
                        Text("Public · open slot · request to join")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.deepSea)
                    }
                }
                .contentShape(Rectangle())
                .modifier(OptionalTapModifier(handler: onOpenDetail))

                if style == .publicCompact {
                    publicJoinFooter
                }
            }
            .padding(.leading, 14)
            .padding(.trailing, 16)
            .padding(.vertical, style == .publicCompact ? 14 : 16)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(WorkbenchTheme.hairline, lineWidth: 1)
        )
    }

    private var compactMetaRow: some View {
        Text("\(shortWhen) · \(challenge.winRule.shortTitle) · \(speciesText)")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(WorkbenchTheme.secondary)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
    }

    private var viewerJoinRelation: ChallengeViewerJoinRelation {
        guard let viewerUserID, !viewerUserID.isEmpty else { return .available }
        return challenge.viewerJoinRelation(for: viewerUserID)
    }

    @ViewBuilder
    private var publicJoinFooter: some View {
        switch viewerJoinRelation {
        case .joined:
            joinStatusBanner(
                title: "You're in this matchup",
                tint: WorkbenchTheme.mint.opacity(0.2),
                foreground: WorkbenchTheme.deepSea
            )
        case .requestPending:
            joinStatusBanner(
                title: "Request sent · waiting for host",
                tint: WorkbenchTheme.amber.opacity(0.18),
                foreground: WorkbenchTheme.amber
            )
        case .available:
            if let onJoin {
                Button(action: onJoin) {
                    Text(isJoinBusy ? "Sending…" : "Request to join")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(WorkbenchTheme.deepSea.opacity(isJoinBusy ? 0.55 : 1))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .disabled(isJoinBusy)
            }
        }
    }

    private func joinStatusBanner(title: String, tint: Color, foreground: Color) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(tint)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func avatarURL(for participant: ChallengeParticipant) -> String? {
        let stored = participant.avatarURL?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return stored.isEmpty ? nil : stored
    }

    private var opponentsRow: some View {
        HStack(spacing: 10) {
            avatarStack
            VStack(alignment: .leading, spacing: 2) {
                Text(opponentLine)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .lineLimit(1)
                Text("1v1 · \(challenge.participants.count)/\(challenge.capacity) seated")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }
            Spacer(minLength: 0)
        }
    }

    private var avatarStack: some View {
        HStack(spacing: -8) {
            ForEach(Array(displayParticipants.enumerated()), id: \.element.id) { index, participant in
                ChallengeUserAvatar(
                    name: participant.displayName,
                    localImage: participant.id == viewerUserID ? viewerLocalAvatar : nil,
                    remoteURL: avatarURL(for: participant),
                    size: 32,
                    fontSize: 11,
                    showsRing: false
                )
                .overlay(Circle().stroke(WorkbenchTheme.surface, lineWidth: 2))
                .zIndex(Double(2 - index))
            }
            if challenge.participants.count < challenge.capacity {
                ZStack {
                    Circle()
                        .stroke(WorkbenchTheme.secondary.opacity(0.35), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
                        .frame(width: 32, height: 32)
                        .background(Circle().fill(WorkbenchTheme.pageBackground))
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
                .zIndex(0)
            }
        }
    }

    private var displayParticipants: [ChallengeParticipant] {
        Array(challenge.participants.prefix(2))
    }

    private var opponentLine: String {
        let names = challenge.participants.map(\.displayName)
        if names.isEmpty { return "Waiting for anglers" }
        if names.count == 1 { return "\(names[0]) vs open slot" }
        return "\(names[0]) vs \(names[1])"
    }

    private var shortWhen: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        let start = formatter.string(from: challenge.startsAt)
        let end = formatter.string(from: challenge.endsAt)
        if start == end { return start }
        return "\(start)–\(end)"
    }

    private var statusColor: Color {
        switch status {
        case .live: return WorkbenchTheme.mint
        case .awaitingResults: return WorkbenchTheme.amber
        case .upcoming, .recruiting: return WorkbenchTheme.deepSea
        case .completed, .cancelled: return WorkbenchTheme.secondary
        }
    }

    private func metaBlock(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title.uppercased())
                .font(.system(size: 9, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(WorkbenchTheme.secondary)
            Text(value)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

}

/// Applies `onTapGesture` only when a handler exists so parent Buttons keep working.
private struct OptionalTapModifier: ViewModifier {
    var handler: (() -> Void)?

    func body(content: Content) -> some View {
        if let handler {
            content.onTapGesture(perform: handler)
        } else {
            content
        }
    }
}
