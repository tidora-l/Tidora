import SwiftUI

struct ChallengeRecordsView: View {
    @Bindable var viewModel: ChallengesViewModel
    var onBack: (() -> Void)? = nil
    var onOpenChallenge: (String) -> Void

    private var records: [FishingChallenge] {
        viewModel.completedChallengeRecords
    }

    var body: some View {
        Group {
            if records.isEmpty {
                emptyState
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 12) {
                        ForEach(records) { challenge in
                            Button {
                                onOpenChallenge(challenge.id)
                            } label: {
                                ChallengeCardView(
                                    challenge: challenge,
                                    viewerUserID: viewModel.currentUserID,
                                    viewerLocalAvatar: viewModel.localAvatarImage
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
        .tidoraSubpage("Challenge Records", eyebrow: "MATCHUP", onBack: onBack)
        .task { await viewModel.refresh(showBusy: false, force: false) }
    }

    private var emptyState: some View {
        ChallengeListEmptyState(
            title: "No finished PK logs yet",
            subtitle: "Finished results and early-exit awaiting entries appear here",
            iconSize: 140,
            verticalPadding: 8
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
