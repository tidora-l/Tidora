import SwiftUI

private enum ChallengesRoute: Hashable {
    case records
    case detail(String)
}

struct ChallengesView: View {
    @Bindable var viewModel: ChallengesViewModel
    @State private var showCreate = false
    @State private var showJoin = false
    @State private var path: [ChallengesRoute] = []

    private var activeChallengeID: String? {
        viewModel.activeChallenge?.id
    }

    var body: some View {
        NavigationStack(path: $path) {
            rootContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
                .navigationDestination(for: ChallengesRoute.self) { route in
                    switch route {
                    case .records:
                        ChallengeRecordsView(viewModel: viewModel) { challengeID in
                            path.append(.detail(challengeID))
                        }
                    case .detail(let challengeID):
                        ChallengeDetailView(
                            viewModel: viewModel,
                            challengeID: challengeID,
                            locksToMatchup: false
                        )
                    }
                }
                .onAppear {
                    viewModel.onAppear()
                    clearStaleDetailPathIfNeeded()
                }
                .onChange(of: activeChallengeID) { _, newValue in
                    if newValue != nil {
                        // Active matchup owns the root — drop any stale push stack.
                        path = path.filter {
                            if case .records = $0 { return true }
                            return false
                        }
                    }
                }
                .sheet(isPresented: $showCreate) {
                    CreateChallengeSheet(viewModel: viewModel) { _ in
                        path = []
                    }
                }
                .sheet(isPresented: $showJoin) {
                    JoinChallengeSheet(viewModel: viewModel) { _ in
                        path = []
                    }
                }
                .overlay(alignment: .top) {
                    if let toast = viewModel.toastMessage {
                        Text(toast)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.ink)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .background(WorkbenchTheme.surface)
                            .clipShape(Capsule())
                            .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
                            .padding(.top, 8)
                            .transition(.move(edge: .top).combined(with: .opacity))
                            .onAppear {
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
                                    viewModel.toastMessage = nil
                                }
                            }
                    }
                }
                .alert(
                    "Something went wrong",
                    isPresented: Binding(
                        get: { viewModel.errorMessage != nil },
                        set: { if !$0 { viewModel.errorMessage = nil } }
                    )
                ) {
                    Button("OK", role: .cancel) { viewModel.errorMessage = nil }
                } message: {
                    Text(viewModel.errorMessage ?? "")
                }
                .alert(
                    "Report received",
                    isPresented: Binding(
                        get: { viewModel.reportAcceptedMessage != nil },
                        set: { if !$0 { viewModel.reportAcceptedMessage = nil } }
                    )
                ) {
                    Button("OK", role: .cancel) { viewModel.reportAcceptedMessage = nil }
                } message: {
                    Text(viewModel.reportAcceptedMessage ?? "")
                }
        }
    }

    @ViewBuilder
    private var rootContent: some View {
        if let activeID = activeChallengeID {
            ChallengeDetailView(
                viewModel: viewModel,
                challengeID: activeID,
                locksToMatchup: true,
                onOpenRecords: { path.append(.records) }
            )
        } else {
            landing
                .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var landing: some View {
        VStack(spacing: 28) {
            header
                .padding(.horizontal, 16)
                .padding(.top, 12)

            Spacer(minLength: 0)

            Image("vs-vs")
                .resizable()
                .scaledToFit()
                .frame(width: 148, height: 148)
                .accessibilityHidden(true)

            VStack(spacing: 12) {
                Button {
                    viewModel.resetCreateDraft()
                    showCreate = true
                } label: {
                    Text("Create Challenge")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(WorkbenchTheme.deepSea)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)

                Button {
                    viewModel.joinCodeDraft = ""
                    showJoin = true
                } label: {
                    Text("Join Challenge")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(WorkbenchTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .stroke(WorkbenchTheme.hairline, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: 320)
            .padding(.horizontal, 24)

            Spacer(minLength: 0)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("MATCHUP")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(1.1)
                    .foregroundStyle(WorkbenchTheme.secondary)
                Text("Challenges")
                    .font(.system(size: 32, weight: .bold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
            }

            Spacer(minLength: 8)

            Button {
                path.append(.records)
            } label: {
                Image(systemName: "list.bullet.rectangle")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.deepSea)
                    .frame(width: 40, height: 40)
                    .background(WorkbenchTheme.surface)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(WorkbenchTheme.hairline, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Challenge Records")
        }
    }

    private func clearStaleDetailPathIfNeeded() {
        // Active matchup is shown as root, so a leftover `.detail` push is unnecessary.
        path.removeAll {
            if case .detail = $0 { return true }
            return false
        }
    }
}
