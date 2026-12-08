import SwiftUI

struct AnglerAccountView: View {
    @Bindable var viewModel: AnglerViewModel
    @State private var showLogoutConfirm = false
    @State private var showDeleteConfirm = false
    @State private var showChangePasswordSheet = false

    var body: some View {
        List {
            Section {
                Toggle(isOn: Binding(
                    get: { viewModel.saveCatchPhotosToAlbum },
                    set: { viewModel.setSaveCatchPhotosToAlbum($0) }
                )) {
                    HStack(spacing: 12) {
                        Image(systemName: "photo.on.rectangle.angled")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 30, height: 30)
                            .background(WorkbenchTheme.mint)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Save catch photos to album")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(WorkbenchTheme.ink)
                            Text("Also copy each fishing catch photo into Photos")
                                .font(.system(size: 12))
                                .foregroundStyle(WorkbenchTheme.secondary)
                        }
                    }
                }
                .tint(WorkbenchTheme.mint)
            } header: {
                Text("Catch Photos")
            } footer: {
                Text("When enabled, every catch photo you log while fishing is saved to this iPhone’s photo library. Requires Photos add permission.")
            }

            Section {
                if viewModel.isSignedIn {
                    AnglerSettingsIconRow(
                        icon: "person.fill",
                        tint: WorkbenchTheme.deepSea,
                        title: "Name",
                        value: viewModel.displayName
                    )
                    if !viewModel.accountEmail.isEmpty {
                        AnglerSettingsIconRow(
                            icon: "envelope.fill",
                            tint: WorkbenchTheme.deepSea,
                            title: "Email",
                            value: viewModel.accountEmail
                        )
                    }
                    Button {
                        showChangePasswordSheet = true
                    } label: {
                        AnglerSettingsIconRow(
                            icon: "key.fill",
                            tint: WorkbenchTheme.amber,
                            title: "Change Password",
                            showsChevron: true
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.isSyncing || viewModel.isLoggingOut || viewModel.isDeletingAccount || viewModel.isChangingPassword)

                    Button {
                        viewModel.syncNow()
                    } label: {
                        AnglerSettingsIconRow(
                            icon: "arrow.triangle.2.circlepath",
                            tint: WorkbenchTheme.mint,
                            title: "Sync Now",
                            value: viewModel.isSyncing ? "Syncing…" : nil,
                            showsChevron: false,
                            titleColor: WorkbenchTheme.deepSea
                        ) {
                            if viewModel.isSyncing {
                                ProgressView().controlSize(.small)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.isSyncing || viewModel.isLoggingOut || viewModel.isDeletingAccount || viewModel.isChangingPassword)

                    if let status = viewModel.statusMessage {
                        Text(status)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    AnglerSettingsIconRow(
                        icon: "person.crop.circle.badge.questionmark",
                        tint: WorkbenchTheme.secondary,
                        title: "Not signed in",
                        value: "Use email login from the welcome screen"
                    )
                    Text("Sign in with Apple is coming in a later release.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Account")
            } footer: {
                Text(
                    viewModel.isSignedIn
                        ? "Signed in. Local journal remains on this iPhone even if you sign out."
                        : "Not signed in. Your journal stays private on this device."
                )
            }

            if viewModel.isSignedIn {
                Section {
                    Button {
                        showLogoutConfirm = true
                    } label: {
                        AnglerSettingsIconRow(
                            icon: "rectangle.portrait.and.arrow.right",
                            tint: Color.red.opacity(0.85),
                            title: "Log Out",
                            showsChevron: false,
                            titleColor: .red
                        ) {
                            if viewModel.isLoggingOut {
                                ProgressView().controlSize(.small)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.isLoggingOut || viewModel.isDeletingAccount)
                } footer: {
                    Text("Log out invalidates this session on the server and clears the signed-in state on this iPhone. Local trip records are kept.")
                }

                Section {
                    Button {
                        showDeleteConfirm = true
                    } label: {
                        AnglerSettingsIconRow(
                            icon: "trash.fill",
                            tint: Color.red.opacity(0.85),
                            title: "Delete Account",
                            showsChevron: false,
                            titleColor: .red
                        ) {
                            if viewModel.isDeletingAccount {
                                ProgressView().controlSize(.small)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.isLoggingOut || viewModel.isDeletingAccount)
                } header: {
                    Text("Delete Account")
                } footer: {
                    Text("Permanently deletes your Tidora cloud account, synced cloud data, and trip records on this iPhone. This cannot be undone.")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .sheet(isPresented: $showChangePasswordSheet) {
            AnglerChangePasswordSheet(isBusy: viewModel.isChangingPassword) { current, newPassword in
                let error = await viewModel.changePassword(
                    currentPassword: current,
                    newPassword: newPassword
                )
                if error == nil {
                    showChangePasswordSheet = false
                }
                return error
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
        .tidoraSubpage("Account", eyebrow: "ANGLER")
        .overlay {
            if showLogoutConfirm {
                AnglerConfirmOverlay(
                    icon: "rectangle.portrait.and.arrow.right",
                    iconTint: Color(red: 0.72, green: 0.28, blue: 0.26),
                    eyebrow: "Account",
                    title: "Log out of Tidora?",
                    message: "This ends your signed-in session on this iPhone. Your local trip journal stays on the device.",
                    confirmTitle: viewModel.isLoggingOut ? "Logging Out…" : "Log Out",
                    isBusy: viewModel.isLoggingOut,
                    onConfirm: { viewModel.logout() },
                    onCancel: { showLogoutConfirm = false }
                )
                .transition(.opacity)
                .zIndex(40)
            }

            if showDeleteConfirm {
                AnglerConfirmOverlay(
                    icon: "trash.fill",
                    iconTint: Color(red: 0.72, green: 0.22, blue: 0.24),
                    eyebrow: "Danger Zone",
                    title: "Delete your account?",
                    message: "This permanently deletes your Tidora cloud account and clears trip records on this iPhone. This cannot be undone.",
                    confirmTitle: viewModel.isDeletingAccount ? "Deleting…" : "Delete Account",
                    isBusy: viewModel.isDeletingAccount,
                    onConfirm: {
                        viewModel.deleteAccount(clearLocalRecords: true)
                    },
                    onCancel: { showDeleteConfirm = false }
                )
                .transition(.opacity)
                .zIndex(41)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: showLogoutConfirm)
        .animation(.easeInOut(duration: 0.2), value: showDeleteConfirm)
        .onChange(of: viewModel.isSignedIn) { _, signedIn in
            if !signedIn {
                showLogoutConfirm = false
                showDeleteConfirm = false
            }
        }
    }
}

struct AnglerBlockedUsersView: View {
    @Bindable var viewModel: AnglerViewModel
    @State private var pendingUnblock: BlockedUserItem?

    var body: some View {
        Group {
            if !viewModel.isSignedIn {
                blockedUsersList {
                    Section {
                        AnglerSettingsIconRow(
                            icon: "person.crop.circle.badge.questionmark",
                            tint: WorkbenchTheme.secondary,
                            title: "Sign in required",
                            value: "Sign in to view and manage blocked anglers",
                            showsChevron: false
                        )
                    }
                }
            } else if viewModel.isLoadingBlockedUsers && viewModel.blockedUsers.isEmpty {
                PageLoadingView(style: .embedded, size: 120, message: "Loading blocked users…")
            } else if viewModel.blockedUsers.isEmpty {
                blockedUsersEmptyState
            } else {
                blockedUsersList {
                    Section {
                        ForEach(viewModel.blockedUsers) { item in
                            HStack(spacing: 12) {
                                Image(systemName: "person.fill")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: 30, height: 30)
                                    .background(
                                        WorkbenchTheme.deepSea,
                                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    )

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.user.displayName)
                                        .font(.system(size: 16, weight: .semibold))
                                        .foregroundStyle(WorkbenchTheme.ink)
                                    if let createdAt = item.createdAt {
                                        Text(blockedDateText(createdAt))
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(WorkbenchTheme.secondary)
                                    }
                                }

                                Spacer(minLength: 0)

                                Button("Unblock") {
                                    pendingUnblock = item
                                }
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(WorkbenchTheme.deepSea)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(WorkbenchTheme.mint.opacity(0.35))
                                .clipShape(Capsule())
                                .buttonStyle(.plain)
                            }
                            .padding(.vertical, 2)
                        }
                    } header: {
                        Text("Blocked")
                    } footer: {
                        Text("Unblock removes the restriction so you can interact again where the app allows.")
                    }

                    if let status = viewModel.statusMessage {
                        Section {
                            Text(status)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .tidoraSubpage("Blocked Users", eyebrow: "ANGLER")
        .task {
            await viewModel.loadBlockedUsers()
        }
        .refreshable {
            await viewModel.loadBlockedUsers()
        }
        .confirmationDialog(
            "Unblock this angler?",
            isPresented: Binding(
                get: { pendingUnblock != nil },
                set: { if !$0 { pendingUnblock = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let pendingUnblock {
                Button("Unblock \(pendingUnblock.user.displayName)", role: .destructive) {
                    Task {
                        await viewModel.unblockUser(userID: pendingUnblock.user.id)
                        self.pendingUnblock = nil
                    }
                }
            }
            Button("Cancel", role: .cancel) {
                pendingUnblock = nil
            }
        } message: {
            Text("They will be removed from your block list.")
        }
    }

    private var blockedUsersEmptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.mint)
            Text("Blocked users from challenges will appear here")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(WorkbenchTheme.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func blockedUsersList<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        List {
            content()
        }
        .scrollContentBackground(.hidden)
    }

    private func blockedDateText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return "Blocked \(formatter.string(from: date))"
    }
}

struct AnglerSupportAboutView: View {
    let viewModel: AnglerViewModel

    var body: some View {
        List {
            Section("Legal") {
                Link(destination: viewModel.termsURL) {
                    AnglerSettingsIconRow(
                        icon: "doc.text.fill",
                        tint: WorkbenchTheme.deepSea,
                        title: "Terms of Use",
                        showsChevron: true
                    )
                }
                Link(destination: viewModel.privacyURL) {
                    AnglerSettingsIconRow(
                        icon: "hand.raised.fill",
                        tint: WorkbenchTheme.deepSea,
                        title: "Privacy Policy",
                        showsChevron: true
                    )
                }
            }

            Section("App") {
                AnglerSettingsIconRow(
                    icon: "info.circle.fill",
                    tint: WorkbenchTheme.secondary,
                    title: "Version",
                    value: viewModel.appVersionText,
                    showsChevron: false
                )
            }
        }
        .scrollContentBackground(.hidden)
        .tidoraSubpage("Support & About", eyebrow: "ANGLER")
    }
}

private struct AnglerSettingsIconRow<Trailing: View>: View {
    let icon: String
    let tint: Color
    let title: String
    var value: String? = nil
    var showsChevron = false
    var titleColor: Color = WorkbenchTheme.ink
    @ViewBuilder var trailing: () -> Trailing

    init(
        icon: String,
        tint: Color,
        title: String,
        value: String? = nil,
        showsChevron: Bool = false,
        titleColor: Color = WorkbenchTheme.ink,
        @ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }
    ) {
        self.icon = icon
        self.tint = tint
        self.title = title
        self.value = value
        self.showsChevron = showsChevron
        self.titleColor = titleColor
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 30, height: 30)
                .background(tint, in: RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(titleColor)
                if let value, !value.isEmpty {
                    Text(value)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.secondary)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 0)

            trailing()

            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }
        }
        .contentShape(Rectangle())
    }
}
