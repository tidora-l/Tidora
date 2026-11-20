import SwiftUI

struct ChallengeOutcomeSheet: View {
    let challenge: FishingChallenge
    let currentUserID: String
    var onConfirm: () -> Void

    private var result: ChallengeResultSnapshot? { challenge.result }

    private var didWin: Bool {
        guard let result, !result.isDraw else { return false }
        return result.winnerParticipantID == currentUserID
    }

    private var isDraw: Bool { result?.isDraw == true }

    private var title: String {
        if isDraw { return "Challenge draw" }
        return didWin ? "Challenge success" : "Challenge failure"
    }

    private var subtitle: String {
        if isDraw {
            return "Both anglers finished with the same recorded catch count."
        }
        if didWin {
            return "You won this matchup. Tap confirm to open the PK log detail."
        }
        return "You lost this matchup. Tap confirm to open the PK log detail."
    }

    private var badgeName: String {
        if isDraw { return "challenge_success" }
        return didWin ? "challenge_success" : "challenge_fail"
    }

    var body: some View {
        VStack(spacing: 18) {
            Image(badgeName)
                .resizable()
                .scaledToFit()
                .frame(width: 168, height: 168)
                .accessibilityHidden(true)

            Text(title)
                .font(.system(size: 24, weight: .bold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)

            Text(subtitle)
                .font(.system(size: 14))
                .foregroundStyle(WorkbenchTheme.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 8)

            if let result {
                HStack(spacing: 18) {
                    scorePill(
                        name: challenge.host?.displayName ?? "Host",
                        value: result.hostRecordedCatches
                    )
                    Text("vs")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.secondary)
                    scorePill(
                        name: challenge.challenger?.displayName ?? "Challenger",
                        value: result.challengerRecordedCatches
                    )
                }
            }

            if result?.endedEarly == true {
                Text("Settled early from the fishing session")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.deepSea)
            }

            Button(action: onConfirm) {
                Text("Confirm")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(WorkbenchTheme.deepSea)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.top, 6)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
        .background(WorkbenchTheme.surface)
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    private func scorePill(name: String, value: Int) -> some View {
        VStack(spacing: 4) {
            Text(name)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(WorkbenchTheme.secondary)
                .lineLimit(1)
            Text("\(value)")
                .font(.system(size: 22, weight: .bold, design: .rounded))
                .foregroundStyle(WorkbenchTheme.ink)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
