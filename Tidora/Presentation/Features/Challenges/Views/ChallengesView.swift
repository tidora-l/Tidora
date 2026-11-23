import SwiftUI

struct ChallengesView: View {
    @Bindable var viewModel: ChallengesViewModel
    @State private var showCreate = false
    @State private var showJoin = false
    @State private var showRecords = false
    @State private var recordsPath: [String] = []

    private var activeChallengeID: String? {
        viewModel.activeChallenge?.id
    }

    var body: some View {
        NavigationStack {
            rootContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
                .onAppear {
                    viewModel.onAppear()
                }
                .onChange(of: activeChallengeID) { _, activeID in
                    // Host accepted (or invite join) — leave create/join sheets for matchup detail.
                    guard activeID != nil else { return }
                    showJoin = false
                    showCreate = false
                }
                .sheet(isPresented: $showCreate) {
                    CreateChallengeSheet(viewModel: viewModel) { _ in }
                }
                .sheet(isPresented: $showJoin) {
                    JoinChallengeSheet(viewModel: viewModel) { _ in
                        // Invite-code join seats the angler immediately → matchup detail.
                        showJoin = false
                    }
                }
                // Records live outside the tab's stack so the tab bar never shows on them.
                .fullScreenCover(isPresented: $showRecords, onDismiss: { recordsPath = [] }) {
                    SlideInCover(
                        isPresented: $showRecords,
                        edgeSwipeEnabled: recordsPath.isEmpty
                    ) { close in
                        recordsFlow(close: close)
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
                        get: { !showRecords && viewModel.errorMessage != nil },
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
                .overlay {
                    if let challenge = viewModel.pendingOutcomeChallenge {
                        ChallengeOutcomeSheet(
                            challenge: challenge,
                            currentUserID: viewModel.currentUserID
                        ) {
                            if let id = viewModel.acknowledgeOutcome() {
                                openRecords(detailID: id)
                            }
                        }
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                        .zIndex(40)
                    }
                }
                .animation(.easeInOut(duration: 0.2), value: viewModel.pendingOutcomeChallengeID)
        }
    }

    private func recordsFlow(close: @escaping () -> Void) -> some View {
        NavigationStack(path: $recordsPath) {
            ChallengeRecordsView(viewModel: viewModel, onBack: close) { challengeID in
                recordsPath.append(challengeID)
            }
            .navigationDestination(for: String.self) { challengeID in
                ChallengeDetailView(
                    viewModel: viewModel,
                    challengeID: challengeID,
                    locksToMatchup: false
                )
            }
        }
        .alert(
            "Something went wrong",
            isPresented: Binding(
                get: { showRecords && viewModel.errorMessage != nil },
                set: { if !$0 { viewModel.errorMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { viewModel.errorMessage = nil }
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    private func openRecords(detailID: String? = nil) {
        recordsPath = detailID.map { [$0] } ?? []
        withoutPresentationAnimation { showRecords = true }
    }

    @ViewBuilder
    private var rootContent: some View {
        if viewModel.isBusy && viewModel.challenges.isEmpty && activeChallengeID == nil {
            PageLoadingView(style: .embedded, message: "Loading challenges…")
                .toolbar(.hidden, for: .navigationBar)
        } else if let activeID = activeChallengeID {
            ChallengeDetailView(
                viewModel: viewModel,
                challengeID: activeID,
                locksToMatchup: true,
                onOpenRecords: { openRecords() }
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
                openRecords()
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
}
