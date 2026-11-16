import SwiftUI

private enum JoinChallengeTab: String, CaseIterable, Identifiable {
    case inviteCode
    case publicList

    var id: String { rawValue }

    var title: String {
        switch self {
        case .inviteCode: return "Invite code"
        case .publicList: return "Public"
        }
    }
}

struct JoinChallengeSheet: View {
    @Bindable var viewModel: ChallengesViewModel
    var onJoined: (FishingChallenge) -> Void
    @Environment(\.dismiss) private var dismiss
    @FocusState private var codeFocused: Bool
    @State private var tab: JoinChallengeTab = .inviteCode

    var body: some View {
        NavigationStack {
            Group {
                switch tab {
                case .inviteCode:
                    inviteCodeContent
                case .publicList:
                    publicListContent
                }
            }
            .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
            .navigationTitle("Join Challenge")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ForEach(JoinChallengeTab.allCases) { item in
                            Button {
                                tab = item
                            } label: {
                                if tab == item {
                                    Label(item.title, systemImage: "checkmark")
                                } else {
                                    Text(item.title)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Text(tab.title)
                                .font(.system(size: 15, weight: .semibold))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 11, weight: .bold))
                        }
                        .foregroundStyle(WorkbenchTheme.deepSea)
                    }
                    .accessibilityLabel("Join method")
                }
            }
            .task {
                await viewModel.refresh()
            }
            .onChange(of: tab) { _, newTab in
                codeFocused = newTab == .inviteCode
            }
            .dismissKeyboardOnOutsideTap()
        }
    }

    private var inviteCodeContent: some View {
        VStack(spacing: 0) {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Enter invite code")
                            .font(.system(size: 24, weight: .bold, design: .serif))
                            .foregroundStyle(WorkbenchTheme.ink)
                        Text("For private challenges created with Invite code. Ask the host for their 6-character code.")
                            .font(.system(size: 14))
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }

                    TextField("ABC123", text: $viewModel.joinCodeDraft)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .multilineTextAlignment(.center)
                        .padding(.vertical, 22)
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity)
                        .background(WorkbenchTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(
                                    codeFocused ? WorkbenchTheme.mint.opacity(0.7) : WorkbenchTheme.hairline,
                                    lineWidth: 1.5
                                )
                        )
                        .focused($codeFocused)

                    Text("Codes are case-insensitive.")
                        .font(.system(size: 12))
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
                .padding(20)
            }

            Button {
                Task {
                    if let challenge = await viewModel.joinWithInviteCode() {
                        onJoined(challenge)
                        dismiss()
                    }
                }
            } label: {
                Text("Join with code")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(WorkbenchTheme.deepSea)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isBusy)
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
        }
        .onAppear { codeFocused = true }
    }

    private var publicListContent: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Public challenges")
                        .font(.system(size: 24, weight: .bold, design: .serif))
                        .foregroundStyle(WorkbenchTheme.ink)
                    Text("Open challenges created as Public. Request a seat — the host picks one challenger.")
                        .font(.system(size: 14))
                        .foregroundStyle(WorkbenchTheme.secondary)
                }

                if viewModel.discoverChallenges.isEmpty {
                    emptyPublicState
                } else {
                    ForEach(viewModel.discoverChallenges) { challenge in
                        VStack(alignment: .leading, spacing: 10) {
                            ChallengeCardView(
                                challenge: challenge,
                                showsApplyHint: true
                            )

                            Button {
                                Task {
                                    await viewModel.applyToChallenge(challenge.id, message: nil)
                                    if viewModel.errorMessage == nil {
                                        onJoined(challenge)
                                        dismiss()
                                    }
                                }
                            } label: {
                                Text(viewModel.isBusy ? "Sending…" : "Request to join")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 12)
                                    .background(WorkbenchTheme.deepSea)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .disabled(viewModel.isBusy)
                        }
                    }
                }
            }
            .padding(20)
            .padding(.bottom, 12)
        }
    }

    private var emptyPublicState: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("No public challenges yet")
                .font(.system(size: 17, weight: .semibold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)
            Text("When someone creates a Public challenge with an open seat, it will show up here.")
                .font(.system(size: 14))
                .foregroundStyle(WorkbenchTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(WorkbenchTheme.hairline, lineWidth: 1)
        )
    }
}
