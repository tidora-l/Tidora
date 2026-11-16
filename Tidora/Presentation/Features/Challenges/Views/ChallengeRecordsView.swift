import SwiftUI

struct ChallengeRecordsView: View {
    @Bindable var viewModel: ChallengesViewModel
    var onOpenChallenge: (String) -> Void

    var body: some View {
        Group {
            if viewModel.myChallenges.isEmpty {
                emptyState
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 12) {
                        ForEach(viewModel.myChallenges) { challenge in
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
        .navigationTitle("Challenge Records")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(WorkbenchTheme.pageBackground, for: .navigationBar)
        .task { await viewModel.refresh() }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "tray")
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(WorkbenchTheme.secondary.opacity(0.55))
            Text("No challenge records")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(WorkbenchTheme.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
