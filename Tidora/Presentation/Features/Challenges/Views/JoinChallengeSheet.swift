import SwiftUI

struct JoinChallengeSheet: View {
    @Bindable var viewModel: ChallengesViewModel
    var onJoined: (FishingChallenge) -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var codeFocused: Bool
    @State private var isLoadingPublic = false
    @State private var publicLoadToken = 0
    @State private var detailChallenge: FishingChallenge?
    @State private var joiningChallengeID: String?
    @State private var isJoiningWithCode = false

    private var trimmedCode: String {
        viewModel.joinCodeDraft.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canJoinWithCode: Bool {
        trimmedCode.count >= 4 && !viewModel.isBusy && !isJoiningWithCode
    }

    var body: some View {
        NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 22) {
                    inviteCodeSection
                    publicSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 28)
            }
            .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
            .navigationTitle("Join Challenge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .task {
                await viewModel.refresh(showBusy: false, force: false)
                startPublicLoad()
            }
            .dismissKeyboardOnOutsideTap()
            .overlay {
                if let challenge = detailChallenge {
                    ChallengePublicDetailPopup(
                        challenge: challenge,
                        viewerUserID: viewModel.currentUserID,
                        isBusy: joiningChallengeID == challenge.id && viewModel.isBusy,
                        onJoin: {
                            Task { await requestJoin(challenge) }
                        },
                        onClose: { detailChallenge = nil }
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
                    .zIndex(30)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: detailChallenge?.id)
        }
    }

    // MARK: - Invite code

    private var inviteCodeSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionEyebrow("Invite code")
            Text("Have a private code from the host? Enter it below.")
                .font(.system(size: 13))
                .foregroundStyle(WorkbenchTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                Image(systemName: "ticket")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .frame(width: 18)

                TextField("ABC123", text: $viewModel.joinCodeDraft)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .focused($codeFocused)
                    .submitLabel(.go)
                    .onSubmit {
                        guard canJoinWithCode else { return }
                        Task { await joinWithCode() }
                    }

                Button {
                    Task { await joinWithCode() }
                } label: {
                    Group {
                        if isJoiningWithCode {
                            ProgressView()
                                .controlSize(.small)
                                .tint(.white)
                        } else {
                            Text("Join")
                                .font(.system(size: 14, weight: .bold))
                        }
                    }
                    .foregroundStyle(.white)
                    .frame(minWidth: 64)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(canJoinWithCode ? WorkbenchTheme.deepSea : WorkbenchTheme.deepSea.opacity(0.35))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .disabled(!canJoinWithCode)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(
                        codeFocused ? WorkbenchTheme.mint.opacity(0.65) : WorkbenchTheme.hairline,
                        lineWidth: 1
                    )
            )

            Text("6-character codes · case-insensitive")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(WorkbenchTheme.secondary.opacity(0.9))
        }
    }

    // MARK: - Public list

    private var publicSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionEyebrow("Public challenges")

            Text("Open seats you can request. The host chooses one challenger.")
                .font(.system(size: 13))
                .foregroundStyle(WorkbenchTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if isLoadingPublic && viewModel.discoverChallenges.isEmpty {
                publicLoadingState
            } else if viewModel.discoverChallenges.isEmpty {
                ChallengeListEmptyState(
                    title: "No open public challenges",
                    iconSize: 120,
                    verticalPadding: 28
                )
            } else {
                VStack(spacing: 12) {
                    ForEach(viewModel.discoverChallenges) { challenge in
                        ChallengeCardView(
                            challenge: challenge,
                            style: .publicCompact,
                            isJoinBusy: joiningChallengeID == challenge.id && viewModel.isBusy,
                            onJoin: {
                                Task { await requestJoin(challenge) }
                            },
                            onOpenDetail: {
                                detailChallenge = challenge
                            },
                            viewerUserID: viewModel.currentUserID,
                            viewerLocalAvatar: viewModel.localAvatarImage
                        )
                    }
                }
                .opacity(isLoadingPublic ? 0.72 : 1)
                .animation(.easeInOut(duration: 0.25), value: isLoadingPublic)
            }
        }
    }

    private func sectionEyebrow(_ title: String) -> some View {
        Text(title.uppercased())
            .font(.system(size: 11, weight: .bold))
            .tracking(1.1)
            .foregroundStyle(WorkbenchTheme.secondary)
    }

    private var publicLoadingState: some View {
        VStack(spacing: 12) {
            ForEach(0..<2, id: \.self) { index in
                ChallengeCardSkeleton()
                    .opacity(index == 0 ? 1 : 0.72)
            }
        }
        .accessibilityLabel("Loading public challenges")
    }

    // MARK: - Actions

    private func joinWithCode() async {
        guard canJoinWithCode else { return }
        isJoiningWithCode = true
        defer { isJoiningWithCode = false }
        if let challenge = await viewModel.joinWithInviteCode() {
            onJoined(challenge)
            dismiss()
        }
    }

    private func requestJoin(_ challenge: FishingChallenge) async {
        joiningChallengeID = challenge.id
        await viewModel.applyToChallenge(challenge.id, message: nil)
        joiningChallengeID = nil
        guard viewModel.errorMessage == nil else { return }
        // Stay on the join list — CTA becomes "Request sent" until the host accepts.
        if detailChallenge?.id == challenge.id {
            detailChallenge = viewModel.challenges.first(where: { $0.id == challenge.id }) ?? challenge
        }
    }

    private func startPublicLoad() {
        publicLoadToken += 1
        let token = publicLoadToken
        isLoadingPublic = true
        Task {
            await viewModel.refresh(showBusy: false, force: false)
            guard token == publicLoadToken else { return }
            isLoadingPublic = false
        }
    }
}
