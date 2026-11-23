import SwiftUI

/// Center modal for final PK win / lose / draw — shown when the match is fully settled.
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
        if isDraw { return "It's a draw" }
        return didWin ? "You won" : "You lost"
    }

    private var subtitle: String {
        if isDraw {
            return "Both anglers finished with the same recorded catch count. Open the PK log for full details."
        }
        if didWin {
            return "Congratulations — you took this matchup. Open the PK log for the full scoreboard."
        }
        return "This matchup is settled. Open the PK log to review scores and trip notes."
    }

    private var badgeName: String {
        if isDraw { return "challenge_success" }
        return didWin ? "challenge_success" : "challenge_fail"
    }

    private var myScoreText: String {
        guard let result else { return ChallengeFormatting.catchLabel(nil) }
        let me = challenge.participant(userID: currentUserID)
        if me?.role == .host {
            return ChallengeFormatting.catchLabel(result.hostRecordedCatches)
        }
        if me?.role == .challenger {
            return ChallengeFormatting.catchLabel(result.challengerRecordedCatches)
        }
        if result.winnerParticipantID == currentUserID || challenge.hostUserID == currentUserID {
            return ChallengeFormatting.catchLabel(result.hostRecordedCatches)
        }
        return ChallengeFormatting.catchLabel(result.challengerRecordedCatches)
    }

    private var opponentScoreText: String {
        guard let result else { return ChallengeFormatting.catchLabel(nil) }
        let me = challenge.participant(userID: currentUserID)
        if me?.role == .host {
            return ChallengeFormatting.catchLabel(result.challengerRecordedCatches)
        }
        if me?.role == .challenger {
            return ChallengeFormatting.catchLabel(result.hostRecordedCatches)
        }
        return ChallengeFormatting.catchLabel(result.hostRecordedCatches)
    }

    private var resultStatusText: String {
        if isDraw { return "Draw" }
        return didWin ? "Victory" : "Defeat"
    }

    var body: some View {
        ChallengePKPopupChrome(
            title: title,
            subtitle: subtitle,
            badgeImageName: badgeName,
            badgeSize: 120,
            onClose: onConfirm
        ) {
            VStack(alignment: .leading, spacing: 12) {
                infoRow(title: "Your score", value: myScoreText)
                infoRow(title: "Opponent", value: opponentScoreText)
                infoRow(title: "Result", value: resultStatusText)

                if result?.endedEarly == true {
                    Text("Settled before the shared window fully closed")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Button(action: onConfirm) {
                    Text("Got it")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(WorkbenchTheme.deepSea)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .padding(.top, 4)
            }
        }
    }

    private func infoRow(title: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.secondary)
                .frame(width: 96, alignment: .leading)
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
