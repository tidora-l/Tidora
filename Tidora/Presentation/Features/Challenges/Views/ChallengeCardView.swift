import SwiftUI

struct ChallengeCardView: View {
    let challenge: FishingChallenge
    var showsApplyHint: Bool = false

    private var status: ChallengeLifecycleStatus {
        challenge.lifecycleStatus()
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
                .fill(statusColor)
                .frame(width: 4)
                .padding(.vertical, 4)

            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(status.title.uppercased())
                            .font(.system(size: 10, weight: .bold))
                            .tracking(0.9)
                            .foregroundStyle(statusColor)

                        Text(challenge.name)
                            .font(.system(size: 18, weight: .bold, design: .serif))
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

                Divider().overlay(WorkbenchTheme.hairline)

                HStack(spacing: 0) {
                    metaBlock(title: "When", value: shortWhen)
                    metaBlock(title: "Rule", value: challenge.winRule.shortTitle)
                    metaBlock(title: "Species", value: speciesText)
                }

                if showsApplyHint {
                    Text("Public · open slot · request to join")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                }
            }
            .padding(.leading, 14)
            .padding(.trailing, 16)
            .padding(.vertical, 16)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(WorkbenchTheme.hairline, lineWidth: 1)
        )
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
                initialsBubble(participant.displayName, index: index)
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

    private func initialsBubble(_ name: String, index: Int) -> some View {
        let initials = name.split(separator: " ").prefix(2).compactMap { $0.first }.map(String.init).joined()
        return Text(initials.isEmpty ? "?" : initials.uppercased())
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 32, height: 32)
            .background(
                Circle().fill(index == 0 ? WorkbenchTheme.deepSea : Color(red: 0.18, green: 0.36, blue: 0.42))
            )
            .overlay(Circle().stroke(WorkbenchTheme.surface, lineWidth: 2))
            .zIndex(Double(2 - index))
    }
}
