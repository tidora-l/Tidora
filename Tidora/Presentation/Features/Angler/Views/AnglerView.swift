import PhotosUI
import SwiftUI
import UIKit

struct AnglerView: View {
    @Bindable var viewModel: AnglerViewModel
    @State private var coverItem: PhotosPickerItem?
    @State private var isOpeningKnowledgePlaza = false
    @State private var pullDistance: CGFloat = 0
    @State private var isPullRefreshing = false

    private let pullRefreshTrigger: CGFloat = 78

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                ZStack(alignment: .bottomTrailing) {
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 16) {
                            coverHeader(topInset: proxy.safeAreaInsets.top, width: proxy.size.width)
                                .background {
                                    GeometryReader { geo in
                                        Color.clear.preference(
                                            key: AnglerScrollOffsetKey.self,
                                            value: geo.frame(in: .named("anglerScroll")).minY
                                        )
                                    }
                                }
                            atlasCard
                                .padding(.horizontal, 16)
                                .offset(y: -36)

                            VStack(alignment: .leading, spacing: 12) {
                                if viewModel.showFirstTripEmptyState {
                                    firstTripCard
                                }
                                accountLinks
                                supportLink
                            }
                            .padding(.horizontal, 16)
                            .padding(.top, -20)
                        }
                        .frame(width: proxy.size.width, alignment: .leading)
                        .padding(.bottom, 120)
                    }
                    .coordinateSpace(name: "anglerScroll")
                    .onPreferenceChange(AnglerScrollOffsetKey.self) { value in
                        pullDistance = max(0, value)
                        guard !isPullRefreshing, value >= pullRefreshTrigger else { return }
                        isPullRefreshing = true
                        Task {
                            await viewModel.refreshFromPull()
                            await MainActor.run {
                                isPullRefreshing = false
                                pullDistance = 0
                            }
                        }
                    }
                    .overlay(alignment: .top) {
                        pullRefreshIndicator(topInset: proxy.safeAreaInsets.top)
                    }
                    // Must stay last so cover still bleeds under the status bar.
                    .ignoresSafeArea(edges: .top)

                    knowledgeFAB
                        .padding(.trailing, 18)
                        .padding(.bottom, 96)
                }
                .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear { viewModel.onAppear() }
            .onChange(of: coverItem) { _, item in
                Task { await loadCover(item) }
            }
            .sheet(isPresented: $viewModel.showEditProfile) {
                AnglerEditProfileSheet(
                    initialName: viewModel.displayName,
                    initialSignature: viewModel.signature,
                    currentAvatar: viewModel.avatarImage,
                    onSave: viewModel.saveLocalProfile,
                    onClearAvatar: viewModel.clearLocalAvatar
                )
            }
            .navigationDestination(isPresented: $viewModel.showFishAtlas) {
                FishAtlasView(stats: viewModel.atlasSpeciesStats)
            }
            .sheet(item: $viewModel.openedTrip) { trip in
                SavedTripDetailView(
                    trip: trip,
                    weatherSnapshot: viewModel.weatherSnapshot(for: trip.id),
                    onDelete: {
                        Task { await viewModel.deleteTripRecord(id: trip.id) }
                    }
                )
            }
            .overlay(alignment: .top) {
                if let status = viewModel.statusMessage {
                    Text(status)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(WorkbenchTheme.surface)
                        .clipShape(Capsule())
                        .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
                        .padding(.top, 8)
                        .onAppear {
                            DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
                                if viewModel.statusMessage == status {
                                    viewModel.statusMessage = nil
                                }
                            }
                        }
                }
            }
        }
    }

    @ViewBuilder
    private func pullRefreshIndicator(topInset: CGFloat) -> some View {
        let progress = min(max(pullDistance / pullRefreshTrigger, 0), 1)
        let visible = isPullRefreshing || pullDistance > 10
        if visible {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(.white)
                .scaleEffect(isPullRefreshing ? 1.05 : 0.82 + 0.23 * progress)
                .opacity(isPullRefreshing ? 1 : Double(0.35 + 0.65 * progress))
                .frame(maxWidth: .infinity)
                .padding(.top, topInset + 10)
                .allowsHitTesting(false)
                .accessibilityLabel("Refreshing")
        }
    }

    private func coverHeader(topInset: CGFloat, width: CGFloat) -> some View {
        let coverHeight = 190 + topInset
        return ZStack(alignment: .bottomLeading) {
            Color.clear

            LinearGradient(
                colors: [.black.opacity(0.05), .black.opacity(0.62)],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("ANGLER")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(.white.opacity(0.82))
                    Spacer()
                    coverControls
                }

                HStack(alignment: .center, spacing: 12) {
                    avatar
                    VStack(alignment: .leading, spacing: 4) {
                        Text(viewModel.displayName)
                            .font(.system(size: 24, weight: .bold, design: .serif))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                        Text(profileSubtitle)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.white.opacity(0.78))
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                        if !viewModel.signature.isEmpty {
                            Text(viewModel.signature)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(.white.opacity(0.7))
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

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
                    .fixedSize()
                    .layoutPriority(1)
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 58)
            .padding(.top, topInset + 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
        }
        .frame(width: width, height: coverHeight)
        .background(alignment: .center) {
            coverArtwork
                .frame(width: width, height: coverHeight, alignment: .center)
                .clipped()
                // Overscroll at the top: zoom the cover from its bottom edge so it fills the gap.
                .visualEffect { content, geometry in
                    let overscroll = max(0, geometry.frame(in: .named("anglerScroll")).minY)
                    let scale = (coverHeight + overscroll) / coverHeight
                    return content.scaleEffect(scale, anchor: .bottom)
                }
        }
    }

    @ViewBuilder
    private var coverArtwork: some View {
        if let image = viewModel.homeBackgroundImage {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
        } else {
            // No default cover image — solid wash until the user picks one.
            WorkbenchTheme.deepSea
        }
    }

    private var coverControls: some View {
        HStack(spacing: 8) {
            PhotosPicker(selection: $coverItem, matching: .images) {
                Label(viewModel.homeBackgroundImage == nil ? "Cover" : "Change", systemImage: "photo")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(.black.opacity(0.42), in: Capsule())
                    .overlay(Capsule().strokeBorder(.white.opacity(0.35), lineWidth: 1))
            }
            .buttonStyle(.plain)

            if viewModel.homeBackgroundImage != nil {
                Button {
                    viewModel.clearHomeBackground()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(.black.opacity(0.42), in: Circle())
                        .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Remove cover")
            }
        }
    }

    private var avatar: some View {
        Group {
            if let avatar = viewModel.avatarImage {
                Image(uiImage: avatar)
                    .resizable()
                    .scaledToFill()
            } else {
                Image("icon-app")
                    .resizable()
                    .scaledToFill()
            }
        }
        .frame(width: 72, height: 72)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(.white, lineWidth: 2))
        .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
    }

    private var profileSubtitle: String {
        if viewModel.isSignedIn {
            let email = viewModel.accountEmail.isEmpty ? "Signed in" : viewModel.accountEmail
            return email
        }
        return "Local journal on this iPhone"
    }

    private var atlasCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button {
                viewModel.showFishAtlas = true
            } label: {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("FIELD GUIDE")
                            .font(.system(size: 10, weight: .bold))
                            .tracking(1.1)
                            .foregroundStyle(Color(red: 157 / 255, green: 92 / 255, blue: 70 / 255))
                        Text("Fish Atlas")
                            .font(.system(size: 22, weight: .bold, design: .serif))
                            .foregroundStyle(WorkbenchTheme.ink)
                        Text("\(viewModel.unlockedAtlasCount) of \(max(viewModel.atlasSpeciesStats.count, 60)) unlocked")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.secondary)
                        .padding(.top, 8)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open fish atlas")

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 8) {
                    ForEach(atlasScrollSpecies) { species in
                        Button {
                            viewModel.showFishAtlas = true
                        } label: {
                            atlasPreviewTile(species)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.vertical, 16)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.08), radius: 16, y: 8)
    }

    /// Full atlas strip: unlocked species first, then locked.
    private var atlasScrollSpecies: [InsightsSpeciesStat] {
        let unlocked = viewModel.atlasSpeciesStats.filter(\.isUnlocked)
        let locked = viewModel.atlasSpeciesStats.filter { !$0.isUnlocked }
        return unlocked + locked
    }

    private func atlasPreviewTile(_ species: InsightsSpeciesStat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color(red: 244 / 255, green: 246 / 255, blue: 241 / 255))
            SpeciesIllustrationView(assetName: species.assetName, size: 46)
                .saturation(species.isUnlocked ? 1 : 0)
                .opacity(species.isUnlocked ? 1 : 0.35)
        }
        .frame(width: 72, height: 64)
    }

    private var knowledgeFAB: some View {
        Button {
            requestOpenKnowledgePlaza()
        } label: {
            ZStack {
                Image(systemName: "book.closed.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white)
                    .opacity(isOpeningKnowledgePlaza ? 0.35 : 1)

                if isOpeningKnowledgePlaza {
                    ProgressView()
                        .tint(.white)
                }
            }
            .frame(width: 58, height: 58)
            .background(
                LinearGradient(
                    colors: [WorkbenchTheme.deepSea, Color(red: 0.1, green: 0.28, blue: 0.34)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(Circle())
            .shadow(color: WorkbenchTheme.deepSea.opacity(0.35), radius: 14, y: 6)
        }
        .buttonStyle(.plain)
        .disabled(isOpeningKnowledgePlaza)
        .accessibilityLabel("Open Dockside")
    }

    private func requestOpenKnowledgePlaza() {
        guard !isOpeningKnowledgePlaza else { return }
        isOpeningKnowledgePlaza = true
        // Guest browse: no Tidora token/avatar until Dockside requests Continue-to-Dockside.
        UniMiniAppManager.shared.openKnowledgePlaza { result in
            isOpeningKnowledgePlaza = false
            switch result {
            case .success:
                break
            case let .failure(error):
                viewModel.statusMessage = error.localizedDescription
            }
        }
    }

    private var firstTripCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your story starts with your first trip.")
                .font(.system(size: 16, weight: .semibold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)
            Text("Open Workbench to log a session, then your Fish Atlas will unlock species as you land them.")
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
                AnglerAccountView(viewModel: viewModel)
            } label: {
                settingsRow(
                    icon: "person.fill",
                    tint: WorkbenchTheme.deepSea,
                    title: "Account",
                    subtitle: accountSubtitle
                )
            }
            .buttonStyle(.plain)

            NavigationLink {
                AnglerBlockedUsersView(viewModel: viewModel)
            } label: {
                settingsRow(
                    icon: "person.slash.fill",
                    tint: Color(red: 0.45, green: 0.28, blue: 0.32),
                    title: "Blocked Users",
                    subtitle: blockedUsersSubtitle
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var accountSubtitle: String {
        if viewModel.isSignedIn {
            return viewModel.accountEmail.isEmpty ? "Signed in" : viewModel.accountEmail
        }
        return "Sign in · sync · account controls"
    }

    private var blockedUsersSubtitle: String {
        if viewModel.isSignedIn {
            let count = viewModel.blockedUsers.count
            if count == 0 {
                return "No blocked anglers · manage unblock"
            }
            return count == 1 ? "1 blocked angler" : "\(count) blocked anglers"
        }
        return "Sign in to manage your block list"
    }

    private var supportLink: some View {
        NavigationLink {
            AnglerSupportAboutView(viewModel: viewModel)
        } label: {
            settingsRow(
                icon: "bubble.left.and.bubble.right.fill",
                tint: WorkbenchTheme.mint,
                title: "Support & About",
                subtitle: viewModel.appVersionText
            )
        }
        .buttonStyle(.plain)
    }

    private func settingsRow(icon: String, tint: Color, title: String, subtitle: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(tint, in: RoundedRectangle(cornerRadius: 9, style: .continuous))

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

    private func loadCover(_ item: PhotosPickerItem?) async {
        guard let item else { return }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data),
              let jpeg = ImageCompressor.jpegData(from: image, options: .cover) else {
            return
        }
        await MainActor.run {
            viewModel.setHomeBackground(jpeg)
            coverItem = nil
        }
    }
}

private struct AnglerScrollOffsetKey: PreferenceKey {
    nonisolated(unsafe) static var defaultValue: CGFloat = 0

    nonisolated static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}
