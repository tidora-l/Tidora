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
                                ChallengeCardView(challenge: challenge)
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
        .task { await viewModel.refresh() }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "tray")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(WorkbenchTheme.secondary.opacity(0.55))
            Text("No finished PK logs yet")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(WorkbenchTheme.secondary)
            Text("Only completed matchups appear here")
                .font(.system(size: 13))
                .foregroundStyle(WorkbenchTheme.secondary.opacity(0.8))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
