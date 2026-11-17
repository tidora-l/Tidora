import SwiftUI

struct AnglerAccountMeetupsView: View {
    @Bindable var viewModel: AnglerViewModel
    @State private var showLogoutConfirm = false
    @State private var showDeleteConfirm = false
    @State private var clearLocalOnDelete = true

    var body: some View {
        List {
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
                    .disabled(viewModel.isSyncing || viewModel.isLoggingOut || viewModel.isDeletingAccount)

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

            Section("Meetups") {
                AnglerSettingsIconRow(
                    icon: "person.3.fill",
                    tint: WorkbenchTheme.amber,
                    title: "My Meetups",
                    value: "Coming soon",
                    showsChevron: false
                )
                Label {
                    Text("Meetup invites and schedules will appear here.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } icon: {
                    Image(systemName: "calendar.badge.clock")
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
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
                    .disabled(viewModel.isLoggingOut || viewModel.isDeletingAccount)
                } footer: {
                    Text("Log out invalidates this session on the server and clears the signed-in state on this iPhone. Local trip records are kept.")
                }

                Section {
                    Toggle(isOn: $clearLocalOnDelete) {
                        Label("Also clear local trip records", systemImage: "internaldrive")
                    }
                    .tint(WorkbenchTheme.mint)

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
                    .disabled(viewModel.isLoggingOut || viewModel.isDeletingAccount)
                } header: {
                    Text("Delete Account")
                } footer: {
                    Text("Permanently deletes your Tidora cloud account and synced cloud data. This cannot be undone. Local records are cleared only if you enable the toggle above.")
                }
            }
        }
        .scrollContentBackground(.hidden)
        .tidoraSubpage("Account & Meetups", eyebrow: "ANGLER")
        .confirmationDialog("Log out of Tidora?", isPresented: $showLogoutConfirm, titleVisibility: .visible) {
            Button("Log Out", role: .destructive) {
                viewModel.logout()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your local trip journal stays on this iPhone.")
        }
        .confirmationDialog(
            "Delete your Tidora account?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete Account", role: .destructive) {
                viewModel.deleteAccount(clearLocalRecords: clearLocalOnDelete)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(
                clearLocalOnDelete
                    ? "Cloud account and this iPhone’s trip records will be removed."
                    : "Cloud account will be removed. Local trip records on this iPhone will remain."
            )
        }
    }
}

struct AnglerPrivacyDataView: View {
    @Bindable var viewModel: AnglerViewModel
    @State private var showClearConfirm = false
    @State private var clearError: String?

    var body: some View {
        List {
            Section("Privacy") {
                AnglerSettingsIconRow(
                    icon: "lock.shield.fill",
                    tint: WorkbenchTheme.deepSea,
                    title: "Private by default",
                    value: "Trip records stay on this iPhone",
                    showsChevron: false
                )
                AnglerSettingsIconRow(
                    icon: "mappin.and.ellipse",
                    tint: WorkbenchTheme.amber,
                    title: "Shared spots",
                    value: "Exact coordinates can be reduced before publishing",
                    showsChevron: false
                )
            }

            Section {
                AnglerSettingsIconRow(
                    icon: "iphone",
                    tint: WorkbenchTheme.deepSea,
                    title: "On-device journal",
                    value: "Stored on this iPhone",
                    showsChevron: false
                )
                if viewModel.isSignedIn {
                    AnglerSettingsIconRow(
                        icon: "icloud.fill",
                        tint: WorkbenchTheme.mint,
                        title: "Cloud sync",
                        value: "Completed trips may upload to your account",
                        showsChevron: false
                    )
                } else {
                    AnglerSettingsIconRow(
                        icon: "icloud.slash",
                        tint: WorkbenchTheme.secondary,
                        title: "Cloud sync",
                        value: "Off while signed out",
                        showsChevron: false
                    )
                }
            } header: {
                Text("Storage")
            }

            Section {
                Button(role: .destructive) {
                    showClearConfirm = true
                } label: {
                    AnglerSettingsIconRow(
                        icon: "trash.fill",
                        tint: Color.red.opacity(0.85),
                        title: "Clear Local Trip Records",
                        showsChevron: false,
                        titleColor: .red
                    )
                }
            } footer: {
                Text("This removes completed and active trips stored on this iPhone only. It does not delete your cloud account.")
            }

            if let clearError {
                Section {
                    Text(clearError)
                        .foregroundStyle(.red)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .tidoraSubpage("Privacy & Data", eyebrow: "ANGLER")
        .confirmationDialog(
            "Clear all local trip records?",
            isPresented: $showClearConfirm,
            titleVisibility: .visible
        ) {
            Button("Clear Local Records", role: .destructive) {
                do {
                    try viewModel.clearLocalTripRecords()
                    clearError = nil
                } catch {
                    clearError = error.localizedDescription
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This cannot be undone on this device. Cloud data, if any, is unchanged.")
        }
    }
}

struct AnglerSupportAboutView: View {
    let viewModel: AnglerViewModel

    var body: some View {
        List {
            Section {
                Link(destination: viewModel.supportURL) {
                    AnglerSettingsIconRow(
                        icon: "bubble.left.and.bubble.right.fill",
                        tint: WorkbenchTheme.mint,
                        title: "Contact Support",
                        showsChevron: true
                    )
                }
                AnglerSettingsIconRow(
                    icon: "exclamationmark.bubble.fill",
                    tint: WorkbenchTheme.secondary,
                    title: "Reports & Blocked Users",
                    value: "Coming soon",
                    showsChevron: false
                )
                Text("Coming soon for meetup safety tools.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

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

            Section("Uni Mini Program") {
                NavigationLink {
                    KnowledgePlazaUniMPTestView()
                } label: {
                    AnglerSettingsIconRow(
                        icon: "square.stack.3d.up.fill",
                        tint: WorkbenchTheme.amber,
                        title: "Knowledge Plaza (UniMP Test)",
                        value: "SDK \(UniMiniAppConfig.sdkVersion) · open / args / close",
                        showsChevron: true
                    )
                }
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
