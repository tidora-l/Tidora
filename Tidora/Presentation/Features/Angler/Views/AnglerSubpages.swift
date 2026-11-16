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
                    LabeledContent("Name", value: viewModel.displayName)
                    if !viewModel.accountEmail.isEmpty {
                        LabeledContent("Email", value: viewModel.accountEmail)
                    }
                    Button {
                        viewModel.syncNow()
                    } label: {
                        HStack {
                            Text("Sync Now")
                            Spacer()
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
                    Text("Sign in to sync trips and join meetups.")
                        .foregroundStyle(.secondary)
                    Text("Sign in with Apple is coming in a later release. Use email login from the welcome screen for now.")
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
                Text("My Meetups")
                Text("Meetup invites and schedules will appear here.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if viewModel.isSignedIn {
                Section {
                    Button {
                        showLogoutConfirm = true
                    } label: {
                        HStack {
                            Text("Log Out")
                            Spacer()
                            if viewModel.isLoggingOut {
                                ProgressView().controlSize(.small)
                            }
                        }
                    }
                    .foregroundStyle(.red)
                    .disabled(viewModel.isLoggingOut || viewModel.isDeletingAccount)
                } footer: {
                    Text("Log out invalidates this session on the server and clears the signed-in state on this iPhone. Local trip records are kept.")
                }

                Section {
                    Toggle("Also clear local trip records", isOn: $clearLocalOnDelete)
                    Button {
                        showDeleteConfirm = true
                    } label: {
                        HStack {
                            Text("Delete Account")
                            Spacer()
                            if viewModel.isDeletingAccount {
                                ProgressView().controlSize(.small)
                            }
                        }
                    }
                    .foregroundStyle(.red)
                    .disabled(viewModel.isLoggingOut || viewModel.isDeletingAccount)
                } header: {
                    Text("Delete Account")
                } footer: {
                    Text("Permanently deletes your Tidora cloud account and synced cloud data. This cannot be undone. Local records are cleared only if you enable the toggle above.")
                }
            }
        }
        .navigationTitle("Account & Meetups")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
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
                Text("Trip records stay private by default on this iPhone.")
                Text("When you share a spot, exact coordinates can be reduced before publishing.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section {
                Text("Your journal is stored on this iPhone.")
                if viewModel.isSignedIn {
                    Text("Signed-in sync may upload completed trips to your Tidora account.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Text("You are not signed in, so cloud sync is off.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Storage")
            }

            Section {
                Button("Clear Local Trip Records", role: .destructive) {
                    showClearConfirm = true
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
        .navigationTitle("Privacy & Data")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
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
                Link("Contact Support", destination: viewModel.supportURL)
                Text("Reports & Blocked Users")
                    .foregroundStyle(.secondary)
                Text("Coming soon for meetup safety tools.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Legal") {
                Link("Terms of Use", destination: viewModel.termsURL)
                Link("Privacy Policy", destination: viewModel.privacyURL)
            }

            Section("App") {
                LabeledContent("Version", value: viewModel.appVersionText)
            }
        }
        .navigationTitle("Support & About")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
    }
}
