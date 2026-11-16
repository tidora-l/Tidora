import SwiftUI

struct AnglerView: View {
    @Bindable var viewModel: AnglerViewModel

    var body: some View {
        NavigationStack {
            ZStack {
                VStack(spacing: 0) {
                    pageHeader
                        .padding(.horizontal, 16)
                        .padding(.top, 12)
                        .padding(.bottom, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(WorkbenchTheme.pageBackground)

                    ScrollView {
                        VStack(alignment: .leading, spacing: 22) {
                            profileCard

                            if viewModel.showFirstTripEmptyState {
                                firstTripCard
                            }

                            AnglerPersonalBestsSection(
                                longest: viewModel.longestCatch,
                                heaviest: viewModel.heaviestCatch,
                                system: viewModel.measurementSystem,
                                onSelect: viewModel.openBest
                            )

                            accountLinks
                            supportLink
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 6)
                        .padding(.bottom, 32)
                    }
                }
                .background(WorkbenchTheme.pageBackground.ignoresSafeArea())

                if let best = viewModel.selectedCatchBest {
                    AnglerBestCatchPopup(
                        best: best,
                        system: viewModel.measurementSystem,
                        onClose: {
                            viewModel.selectedCatchBest = nil
                        },
                        onOpenTripLog: {
                            viewModel.selectedCatchBest = nil
                            _ = viewModel.openTrip(for: best)
                        }
                    )
                    .zIndex(20)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { viewModel.onAppear() }
            .sheet(isPresented: $viewModel.showEditProfile) {
                AnglerEditProfileSheet(
                    initialName: viewModel.displayName,
                    currentAvatar: viewModel.avatarImage,
                    onSave: viewModel.saveLocalProfile,
                    onClearAvatar: viewModel.clearLocalAvatar
                )
            }
            .sheet(item: $viewModel.openedTrip) { trip in
                SavedTripDetailView(
                    trip: trip,
                    weatherSnapshot: viewModel.weatherSnapshot(for: trip.id)
                )
            }
        }
    }

    private var pageHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("PROFILE")
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.1)
                .foregroundStyle(WorkbenchTheme.secondary)
            Text("Angler")
                .font(.system(size: 32, weight: .bold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var profileCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 16) {
                Group {
                    if let avatar = viewModel.avatarImage {
                        Image(uiImage: avatar)
                            .resizable()
                            .scaledToFill()
                    } else {
                        PaperPlaceholderImage()
                    }
                }
                .frame(width: 72, height: 72)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1.5))

                VStack(alignment: .leading, spacing: 6) {
                    Text(viewModel.displayName)
                        .font(.system(size: 22, weight: .bold, design: .serif))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text("Your journal. Your waters.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.72))
                }

                Spacer(minLength: 0)

                Button {
                    viewModel.showEditProfile = true
                } label: {
                    Text("Edit")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(WorkbenchTheme.mint)
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 8)

            Text("Your journal is stored on this iPhone.")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.55))
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [
                    WorkbenchTheme.deepSea,
                    Color(red: 0.08, green: 0.22, blue: 0.28),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var firstTripCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your story starts with your first trip.")
                .font(.system(size: 16, weight: .semibold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)
            Text("Open Workbench to log a session, then personal bests and Insights will fill in.")
                .font(.system(size: 13))
                .foregroundStyle(WorkbenchTheme.secondary)

            Button {
                viewModel.openWorkbench()
            } label: {
                Text("Open Workbench")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(WorkbenchTheme.mint)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var accountLinks: some View {
        VStack(spacing: 10) {
            NavigationLink {
                AnglerAccountMeetupsView(viewModel: viewModel)
            } label: {
                settingsRow(title: "Account & Meetups", subtitle: accountSubtitle)
            }
            .buttonStyle(.plain)

            NavigationLink {
                AnglerPrivacyDataView(viewModel: viewModel)
            } label: {
                settingsRow(
                    title: "Privacy & Data",
                    subtitle: "Private by default · manage local records"
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var accountSubtitle: String {
        if viewModel.isSignedIn {
            return viewModel.accountEmail.isEmpty ? "Signed in" : viewModel.accountEmail
        }
        return "Sign in · meetups · account controls"
    }

    private var supportLink: some View {
        NavigationLink {
            AnglerSupportAboutView(viewModel: viewModel)
        } label: {
            settingsRow(
                title: "Support & About",
                subtitle: viewModel.appVersionText
            )
        }
        .buttonStyle(.plain)
    }

    private func settingsRow(title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
            WorkbenchIcon(icon: .chevron, size: 14, color: WorkbenchTheme.secondary)
        }
        .padding(16)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
