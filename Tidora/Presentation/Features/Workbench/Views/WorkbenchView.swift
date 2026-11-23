import SwiftUI
import UIKit

struct WorkbenchView: View {
    @Bindable var viewModel: WorkbenchViewModel
    let makePastTripViewModel: () -> PastTripViewModel
    @State private var showKeepFishingConfirm = false
    @State private var showAbandonConfirm = false
    @State private var showExitMatchConfirm = false
    @State private var metricDetailKind: ReviewMetricDetailKind?
    @State private var selectedCatchDetail: CatchEntry?
    @FocusState private var reviewNotesFocus: ReviewNotesField?
    private let reviewNotesCardID = "review-notes-card"

    private enum ReviewNotesField: Hashable {
        case tide
        case notes
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                WorkbenchTheme.pageBackground.ignoresSafeArea()

                VStack(spacing: 0) {
                    if viewModel.phase == .review {
                        VStack(spacing: 0) {
                            reviewStickyHeader
                            ScrollViewReader { proxy in
                                ScrollView(showsIndicators: false) {
                                    reviewScrollContent
                                        .padding(.horizontal, 20)
                                        .padding(.top, 10)
                                        .padding(.bottom, 28)
                                }
                                .scrollDismissesKeyboard(.interactively)
                                .onChange(of: reviewNotesFocus) { _, focused in
                                    guard focused != nil else { return }
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                                        withAnimation(.easeInOut(duration: 0.28)) {
                                            proxy.scrollTo(reviewNotesCardID, anchor: .bottom)
                                        }
                                    }
                                }
                            }
                        }
                        .safeAreaInset(edge: .bottom, spacing: 0) {
                            reviewBottomBar
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            header
                            if let banner = viewModel.challengeBanner {
                                challengeStatusBanner(banner)
                            }
                        }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 20)
                            .padding(.top, 8)
                            .padding(.bottom, 12)
                            .background(WorkbenchTheme.pageBackground)

                        ScrollView(showsIndicators: false) {
                            VStack(alignment: .leading, spacing: 20) {
                                switch viewModel.phase {
                                case .ready:
                                    readyContent
                                case .fishing, .paused:
                                    liveContent
                                case .review:
                                    EmptyView()
                                case .completed:
                                    completedContent
                                }
                            }
                            .padding(.horizontal, 20)
                            .padding(.bottom, liveExitFloatingBottomPadding)
                        }
                        .scrollDismissesKeyboard(.interactively)
                        .refreshable {
                            guard viewModel.phase == .ready else { return }
                            await viewModel.refreshHomepageWeatherFromPull()
                        }
                        .overlay(alignment: .bottom) {
                            if viewModel.phase == .fishing || viewModel.phase == .paused,
                               showsLiveExitFloatingBar {
                                liveExitFloatingBar
                                    .padding(.horizontal, 20)
                                    .padding(.bottom, 8)
                                    .transition(.move(edge: .bottom).combined(with: .opacity))
                            }
                        }
                        .ignoresSafeArea(.container, edges: showsLiveExitFloatingBar ? .bottom : [])
                    }
                }

                if let toast = viewModel.toastMessage {
                    toastBanner(toast)
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .animation(.spring(response: 0.35, dampingFraction: 0.86), value: viewModel.toastMessage)
                }

                if let kind = metricDetailKind, let trip = viewModel.trip {
                    ReviewMetricDetailOverlay(kind: kind, trip: trip) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            metricDetailKind = nil
                        }
                    }
                    .zIndex(20)
                }

                if let entry = selectedCatchDetail {
                    CatchDetailOverlay(entry: entry) {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            selectedCatchDetail = nil
                        }
                    }
                    .zIndex(25)
                }

                if viewModel.showCollectCatch {
                    CollectCatchOverlay(viewModel: viewModel)
                        .zIndex(30)
                        .transition(.opacity)
                }

                if viewModel.showFishingChat {
                    FishingChatOverlay(viewModel: viewModel)
                        .zIndex(35)
                        .transition(.opacity)
                }

                if viewModel.showStartCountdown {
                    FishingStartCountdownOverlay {
                        withAnimation(.easeInOut(duration: 0.28)) {
                            viewModel.finishStartFishingCountdown()
                        }
                    }
                    .zIndex(50)
                    .transition(.opacity)
                }

                if viewModel.showChallengeTripSetupPrompt {
                    ChallengeTripSetupPopup(viewModel: viewModel)
                        .zIndex(45)
                        .transition(.opacity)
                }
            }
            .animation(.spring(response: 0.28, dampingFraction: 0.86), value: viewModel.showCollectCatch)
            .animation(.spring(response: 0.28, dampingFraction: 0.86), value: viewModel.showFishingChat)
            .animation(.spring(response: 0.28, dampingFraction: 0.86), value: viewModel.showStartCountdown)
            .animation(.spring(response: 0.28, dampingFraction: 0.86), value: viewModel.showChallengeTripSetupPrompt)
            .animation(.spring(response: 0.28, dampingFraction: 0.86), value: selectedCatchDetail?.id)
            .toolbar(.hidden, for: .navigationBar)
            .hidesTabBar(hidesBottomTabBar)
            .animation(.easeInOut(duration: 0.32), value: viewModel.phase)
            .dismissKeyboardOnOutsideTap()
            .onAppear { viewModel.onAppear() }
            .onDisappear { viewModel.onDisappear() }
            .alert("Continue Fishing?", isPresented: $showKeepFishingConfirm) {
                Button("Keep Fishing") {
                    withAnimation(.easeInOut(duration: 0.32)) {
                        viewModel.keepFishing()
                    }
                }
                Button("Stay on Review", role: .cancel) {}
            } message: {
                Text(
                    viewModel.reviewHoldStartedWhilePaused
                        ? "Return to your break? Time on this screen stays part of the same pause."
                        : "Return to fishing? Time on this screen counts as a pause until you come back."
                )
            }
            .alert("Exit Match?", isPresented: $showExitMatchConfirm) {
                Button("Keep Fishing", role: .cancel) {}
                Button("Exit Match", role: .destructive) {
                    viewModel.beginChallengeExitMatch()
                }
            } message: {
                Text("You'll open the save screen and fishing pauses. Your score locks only after you tap Save Trip. Until then you can go back to keep fishing. Your opponent can continue until the shared window ends.")
            }
            .alert("Discard This Trip?", isPresented: $showAbandonConfirm) {
                Button("Discard Trip", role: .destructive) {
                    withAnimation(.easeInOut(duration: 0.32)) {
                        viewModel.abandonReviewTrip()
                    }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This trip will not be saved and cannot be recovered.")
            }
            .sheet(item: $viewModel.activeSheet) { sheet in
                switch sheet {
                case .spotPicker:
                    SpotPickerSheet(viewModel: viewModel)
                case .switchLure:
                    SwitchLureSheet(viewModel: viewModel)
                case .switchMethod:
                    SwitchMethodSheet(viewModel: viewModel)
                case .logCatch:
                    EmptyView()
                case .tripSettings:
                    TripSettingsSheet(viewModel: viewModel)
                case .moreDetails:
                    MoreDetailsSheet(viewModel: viewModel)
                case .pastTrip:
                    PastTripView(viewModel: makePastTripViewModel()) {
                        viewModel.dismissSheet()
                    }
                case .fullTimeline:
                    FullTimelineSheet(events: viewModel.timelineEvents)
                case .weatherLocation:
                    NavigationStack {
                        MapSpotPickerView { spot in
                            viewModel.applyWeatherLocationFromMap(spot)
                        }
                    }
                }
            }
        }
        .tint(WorkbenchTheme.mint)
    }

    private var hidesBottomTabBar: Bool {
        if viewModel.showStartCountdown {
            return true
        }
        // Live PK keeps the angler on Workbench until the match ends or they exit.
        if viewModel.challengeBanner != nil || viewModel.isChallengeLinkedTrip {
            return true
        }
        switch viewModel.phase {
        case .ready:
            return false
        case .fishing, .paused, .review, .completed:
            return true
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(viewModel.headerDateText)
                .font(.system(size: 11, weight: .semibold))
                .tracking(1.1)
                .foregroundStyle(WorkbenchTheme.secondary)
            Text("Workbench")
                .font(.system(size: 32, weight: .bold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)
        }
    }

    private func challengeStatusBanner(_ banner: ChallengeWorkbenchBanner) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(banner.name)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.ink)
                .lineLimit(1)
            Text("Ends in \(viewModel.challengeBannerCountdownText) · \(banner.winRuleTitle)")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(WorkbenchTheme.deepSea)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.mint.opacity(0.18))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    // MARK: - Ready

    private var readyContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HomepageHeroLottieView(
                    weather: viewModel.homepageWeather,
                    isLoadingWeather: viewModel.isLoadingHomepageWeather,
                    fishingTip: viewModel.isHomepageTipVisible ? viewModel.homepageFishingTip : nil,
                    isLoadingTip: viewModel.isHomepageTipVisible && viewModel.isLoadingHomepageTip,
                    onDismissTip: {
                        viewModel.dismissHomepageTip()
                    },
                    onOpenChat: {
                        viewModel.openFishingChat()
                    }
                )
                Text("Make time for the water.")
                    .font(.system(size: 22, weight: .semibold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
                Text("Start a trip. Learn from every cast.")
                    .font(.system(size: 15))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }

            VStack(spacing: 0) {
                settingRow(
                    icon: .spot,
                    title: "Spot",
                    value: viewModel.selectedSpot?.name ?? "No spot selected"
                ) {
                    viewModel.present(.spotPicker)
                }
                Divider().overlay(WorkbenchTheme.hairline)
                settingRow(
                    icon: .method,
                    methodIcon: viewModel.hasChosenStartMethod
                        ? FishingMethodOption.option(named: viewModel.methodName)
                        : nil,
                    title: viewModel.allowsSwitchMethod ? "Method" : "Method · Locked",
                    value: viewModel.hasChosenStartMethod ? viewModel.methodName : "Select method",
                    valueIsPlaceholder: !viewModel.hasChosenStartMethod
                ) {
                    viewModel.present(.tripSettings)
                }
                Divider().overlay(WorkbenchTheme.hairline)
                settingRow(
                    icon: .lure,
                    baitCategory: viewModel.hasChosenStartBait ? viewModel.selectedLure.category : nil,
                    title: viewModel.allowsSwitchBait ? "Bait & Lures" : "Bait · Locked",
                    value: viewModel.hasChosenStartBait ? readyBaitValue : "Select bait",
                    valueIsPlaceholder: !viewModel.hasChosenStartBait
                ) {
                    viewModel.present(.switchLure)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: WorkbenchTheme.cardCorner))

            Button {
                viewModel.present(.moreDetails)
            } label: {
                HStack {
                    Text("More Details")
                        .font(.system(size: 14, weight: .medium))
                    Spacer()
                    Text("Tide · Notes")
                        .font(.system(size: 13))
                        .foregroundStyle(WorkbenchTheme.secondary)
                    WorkbenchIcon(icon: .chevron, size: 14, color: WorkbenchTheme.secondary)
                }
                .foregroundStyle(WorkbenchTheme.ink)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .background(WorkbenchTheme.surface.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    viewModel.beginStartFishingCountdown()
                }
            } label: {
                Text("Start Fishing")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(WorkbenchTheme.mint.opacity(viewModel.canStartFishing ? 1 : 0.55))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .buttonStyle(.plain)

            Button("Add Past Trip") {
                viewModel.present(.pastTrip)
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(WorkbenchTheme.secondary)
            .frame(maxWidth: .infinity)

            if let error = viewModel.errorMessage {
                Text(error).font(.footnote).foregroundStyle(.red)
            }
        }
    }

    private func settingRow(
        icon: WorkbenchAssetIcon,
        methodIcon: FishingMethodOption? = nil,
        baitCategory: BaitCategory? = nil,
        title: String,
        value: String,
        valueIsPlaceholder: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if let methodIcon {
                    FishingMethodIcon(method: methodIcon, size: 28)
                        .frame(width: 28)
                } else if let baitCategory {
                    BaitCategoryIcon(category: baitCategory, size: 22, color: WorkbenchTheme.deepSea)
                        .frame(width: 28)
                } else {
                    WorkbenchIcon(icon: icon, size: 20, color: WorkbenchTheme.deepSea)
                        .frame(width: 28)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.secondary)
                    Text(value)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(valueIsPlaceholder ? WorkbenchTheme.secondary : WorkbenchTheme.ink)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                WorkbenchIcon(icon: .chevron, size: 14, color: WorkbenchTheme.secondary)
            }
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Live Fishing / Paused

    private var liveContent: some View {
        let paused = viewModel.phase == .paused
        return VStack(alignment: .leading, spacing: 16) {
            spotMeta

            timerHeroCard(paused: paused)

            fishTankCard

            liveActionPad(paused: paused)

            timelineSection

            if let error = viewModel.errorMessage {
                Text(error).font(.footnote).foregroundStyle(.red)
            }
        }
    }

    private var spotMeta: some View {
        let methodText = viewModel.challengeSetupMethodReady
            ? (viewModel.trip?.methodName ?? viewModel.methodName)
            : "Select method"
        let baitText = viewModel.challengeSetupBaitReady
            ? baitDisplayName(viewModel.currentLure)
            : "Select bait"
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                viewModel.present(.spotPicker)
            } label: {
                Text(viewModel.spotTitle)
                    .font(.system(size: 20, weight: .semibold, design: .serif))
                    .foregroundStyle(
                        viewModel.trip?.spot == nil && viewModel.selectedSpot == nil
                            ? WorkbenchTheme.secondary
                            : WorkbenchTheme.ink
                    )
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                Button {
                    guard viewModel.allowsSwitchMethod else { return }
                    viewModel.present(.switchMethod)
                } label: {
                    liveMetaChip(
                        icon: .method,
                        method: viewModel.challengeSetupMethodReady
                            ? FishingMethodOption.option(named: methodText)
                            : nil,
                        text: methodText,
                        isPlaceholder: !viewModel.challengeSetupMethodReady
                    )
                }
                .buttonStyle(.plain)

                Button {
                    guard viewModel.allowsSwitchBait else { return }
                    viewModel.present(.switchLure)
                } label: {
                    liveMetaChip(
                        icon: .lure,
                        baitCategory: viewModel.challengeSetupBaitReady
                            ? viewModel.currentLure.category
                            : nil,
                        text: baitText,
                        isPlaceholder: !viewModel.challengeSetupBaitReady
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func liveMetaChip(
        icon: WorkbenchAssetIcon,
        method: FishingMethodOption? = nil,
        baitCategory: BaitCategory? = nil,
        text: String,
        isPlaceholder: Bool = false
    ) -> some View {
        HStack(spacing: 6) {
            if let method {
                FishingMethodIcon(method: method, size: 16)
            } else if let baitCategory {
                BaitCategoryIcon(category: baitCategory, size: 14, color: WorkbenchTheme.deepSea)
            } else {
                WorkbenchIcon(icon: icon, size: 12, color: WorkbenchTheme.deepSea)
            }
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(isPlaceholder ? WorkbenchTheme.secondary : WorkbenchTheme.ink)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(WorkbenchTheme.surface)
        .clipShape(Capsule())
    }

    private func timerHeroCard(paused: Bool) -> some View {
        let catchTotal = (viewModel.trip?.catches ?? []).reduce(0) { $0 + max(1, $1.quantity) }
        return ZStack {
            WorkbenchTheme.deepSea
            WaterTextureOverlay()
                .opacity(0.9)
            HeroTickMarks()
                .padding(.horizontal, 10)
                .padding(.bottom, 8)

            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    HStack(spacing: 8) {
                        Circle()
                            .fill(paused ? WorkbenchTheme.amber : WorkbenchTheme.mint)
                            .frame(width: 8, height: 8)
                        Text(paused ? "PAUSED" : "FISHING")
                            .font(.system(size: 12, weight: .bold))
                            .tracking(1.2)
                            .foregroundStyle(.white.opacity(0.92))
                    }
                    Spacer()
                    HStack(spacing: 4) {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 11))
                        Text("Private")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundStyle(.white.opacity(0.65))
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("ACTIVE TIME")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(1.4)
                        .foregroundStyle(.white.opacity(0.55))
                    ActiveTimeDisplay(seconds: viewModel.effectiveSeconds)
                    Text(paused ? "Break time is excluded." : viewModel.startedLabel)
                        .font(.system(size: 13))
                        .foregroundStyle(paused ? WorkbenchTheme.amber.opacity(0.95) : .white.opacity(0.6))
                }

                Rectangle()
                    .fill(.white.opacity(0.12))
                    .frame(height: 1)

                HStack {
                    Text("\(catchTotal) Catches")
                        .font(.system(size: 14, weight: .medium))
                    Spacer()
                    Text("\(viewModel.trip?.segments.count ?? 0) Bait Segments")
                        .font(.system(size: 14, weight: .medium))
                }
                .foregroundStyle(.white.opacity(0.85))
            }
            .padding(22)
        }
        .clipShape(RoundedRectangle(cornerRadius: WorkbenchTheme.heroCorner))
        .shadow(color: WorkbenchTheme.deepSea.opacity(0.18), radius: 18, y: 8)
    }

    private var fishTankCard: some View {
        let catches = (viewModel.trip?.catches ?? []).sorted { $0.caughtAt > $1.caughtAt }
        let totalQuantity = catches.reduce(0) { $0 + max(1, $1.quantity) }
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                WorkbenchIcon(icon: .fishTank, size: 15, color: WorkbenchTheme.deepSea)
                Text("FISH TANK")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(WorkbenchTheme.secondary)
                Spacer()
                Text("\(totalQuantity)")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(WorkbenchTheme.mint.opacity(0.28))
                    .clipShape(Capsule())
            }

            if catches.isEmpty {
                HStack(spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(WorkbenchTheme.pageBackground)
                            .frame(width: 48, height: 48)
                        WorkbenchIcon(icon: .fishTank, size: 22, color: WorkbenchTheme.secondary)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text("No fish yet")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.ink)
                        Text("Collected catches will appear here")
                            .font(.system(size: 12))
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }
                    Spacer(minLength: 0)
                }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(catches) { entry in
                            fishTankItem(entry)
                        }
                    }
                }
            }
        }
        .padding(14)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.03), radius: 8, y: 2)
    }

    private func fishTankItem(_ entry: CatchEntry) -> some View {
        let illustration = FishSpeciesCatalog.illustrationAssetName(for: entry)
        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                selectedCatchDetail = entry
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(WorkbenchTheme.pageBackground)
                        .frame(width: 88, height: 72)

                    Group {
                        if entry.hasRealPhoto {
                            CatchPhotoImage(
                                fileName: entry.photoFileName,
                                photoURL: entry.photoURL,
                                assetName: entry.photoAssetName,
                                contentMode: .fit
                            )
                            .padding(6)
                        } else {
                            SpeciesIllustrationView(assetName: illustration, size: 48)
                        }
                    }
                    .frame(width: 88, height: 72)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                Text(entry.isUnknownSpecies ? "Unknown" : entry.speciesName)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .lineLimit(1)
                    .frame(width: 88, alignment: .leading)

                HStack(spacing: 4) {
                    Text(fishTankTimeText(entry.caughtAt))
                    if entry.quantity > 1 {
                        Text("· ×\(entry.quantity)")
                    }
                }
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(WorkbenchTheme.secondary)
            }
            .padding(8)
            .padding(.top, 4)
            .background(WorkbenchTheme.pageBackground.opacity(0.65))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(alignment: .topTrailing) {
                SpeciesIllustrationView(assetName: illustration, size: 22)
                    .padding(3)
                    .background(
                        Circle()
                            .fill(WorkbenchTheme.surface.opacity(0.96))
                            .shadow(color: .black.opacity(0.08), radius: 2, y: 1)
                    )
                    .padding(4)
            }
        }
        .buttonStyle(.plain)
    }

    private func fishTankTimeText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }

    private var readyBaitValue: String {
        let name = baitDisplayName(viewModel.selectedLure)
        let note = viewModel.selectedBaitNote.trimmingCharacters(in: .whitespacesAndNewlines)
        if note.isEmpty { return name }
        return "\(name) · \(note)"
    }

    private func baitDisplayName(_ lure: LureRef) -> String {
        if lure.isUnrecorded { return "Not Recorded" }
        return lure.categoryTitle ?? lure.name
    }

    private func liveActionPad(paused: Bool) -> some View {
        VStack(spacing: 12) {
            if paused {
                livePrimaryButton(
                    title: "Resume Fishing",
                    systemImage: "play.fill",
                    fill: WorkbenchTheme.mint
                ) {
                    viewModel.resume()
                }

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 10),
                        GridItem(.flexible(), spacing: 10),
                        GridItem(.flexible(), spacing: 10)
                    ],
                    spacing: 10
                ) {
                    liveToolButton(
                        title: "Collect",
                        subtitle: "Locked",
                        icon: .fishingPole,
                        locked: true
                    ) {}
                    liveToolButton(
                        title: viewModel.allowsSwitchBait ? "Switch" : "Locked",
                        subtitle: "Bait",
                        icon: .lure,
                        baitCategory: viewModel.currentLure.category
                    ) {
                        viewModel.present(.switchLure)
                    }
                    liveToolButton(
                        title: viewModel.allowsSwitchMethod ? "Switch" : "Locked",
                        subtitle: "Method",
                        icon: .method,
                        method: FishingMethodOption.option(
                            named: viewModel.trip?.methodName ?? viewModel.methodName
                        )
                    ) {
                        viewModel.present(.switchMethod)
                    }
                }
            } else {
                livePrimaryButton(
                    title: "Collect Catch",
                    assetIcon: .fishingPole,
                    fill: WorkbenchTheme.mint
                ) {
                    viewModel.present(.logCatch)
                }

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 10),
                        GridItem(.flexible(), spacing: 10),
                        GridItem(.flexible(), spacing: 10)
                    ],
                    spacing: 10
                ) {
                    liveToolButton(
                        title: viewModel.allowsSwitchBait ? "Switch" : "Locked",
                        subtitle: "Bait",
                        icon: .lure,
                        baitCategory: viewModel.currentLure.category
                    ) {
                        viewModel.present(.switchLure)
                    }
                    liveToolButton(
                        title: viewModel.allowsSwitchMethod ? "Switch" : "Locked",
                        subtitle: "Method",
                        icon: .method,
                        method: FishingMethodOption.option(
                            named: viewModel.trip?.methodName ?? viewModel.methodName
                        )
                    ) {
                        viewModel.present(.switchMethod)
                    }
                    liveToolButton(
                        title: "Pause",
                        subtitle: "Break",
                        icon: .reviewPause,
                        emphasize: true
                    ) {
                        viewModel.pause()
                    }
                }
            }

        }
    }

    private var showsLiveExitFloatingBar: Bool {
        viewModel.allowsManualEndTrip || viewModel.allowsChallengeExitMatch
    }

    private var liveExitFloatingBottomPadding: CGFloat {
        if showsLiveExitFloatingBar {
            return viewModel.allowsChallengeExitMatch ? 120 : 84
        }
        return hidesBottomTabBar ? 20 : 28
    }

    private var liveExitFloatingBar: some View {
        Group {
            if viewModel.allowsManualEndTrip {
                Button {
                    withAnimation(.easeInOut(duration: 0.32)) {
                        viewModel.beginEnding()
                    }
                } label: {
                    Text("End Trip")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.plain)
                .background(WorkbenchTheme.amber.opacity(0.95))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            } else if viewModel.allowsChallengeExitMatch {
                VStack(spacing: 10) {
                    Text("Ends automatically when the challenge window closes · \(viewModel.challengeBannerCountdownText)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)

                    Button {
                        showExitMatchConfirm = true
                    } label: {
                        Text("Exit Match")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(WorkbenchTheme.amber.opacity(0.95))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .background(WorkbenchTheme.surface.opacity(0.96))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
        .shadow(color: .black.opacity(0.16), radius: 18, y: 8)
    }

    private func livePrimaryButton(
        title: String,
        systemImage: String? = nil,
        assetIcon: WorkbenchAssetIcon? = nil,
        fill: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let assetIcon {
                    WorkbenchIcon(icon: assetIcon, size: 20, color: WorkbenchTheme.ink)
                } else if let systemImage {
                    Image(systemName: systemImage)
                        .font(.system(size: 16, weight: .bold))
                }
                Text(title)
                    .font(.system(size: 17, weight: .semibold))
            }
            .foregroundStyle(WorkbenchTheme.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 17)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: fill.opacity(0.35), radius: 12, y: 5)
        }
        .buttonStyle(.plain)
    }

    private func liveToolButton(
        title: String,
        subtitle: String,
        icon: WorkbenchAssetIcon,
        method: FishingMethodOption? = nil,
        baitCategory: BaitCategory? = nil,
        emphasize: Bool = false,
        locked: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 10) {
                ZStack(alignment: .topTrailing) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(
                                locked
                                    ? WorkbenchTheme.pageBackground.opacity(0.7)
                                    : (emphasize ? WorkbenchTheme.amber.opacity(0.18) : WorkbenchTheme.pageBackground)
                            )
                            .frame(width: 44, height: 44)
                        if let method, !locked {
                            FishingMethodIcon(method: method, size: 28)
                        } else if let baitCategory, !locked {
                            BaitCategoryIcon(
                                category: baitCategory,
                                size: 20,
                                color: emphasize ? WorkbenchTheme.amber : WorkbenchTheme.deepSea
                            )
                        } else {
                            WorkbenchIcon(
                                icon: icon,
                                size: 20,
                                color: locked
                                    ? WorkbenchTheme.secondary
                                    : (emphasize ? WorkbenchTheme.amber : WorkbenchTheme.deepSea)
                            )
                        }
                    }

                    if locked {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(WorkbenchTheme.deepSea)
                            .padding(4)
                            .background(WorkbenchTheme.surface)
                            .overlay(Circle().stroke(WorkbenchTheme.hairline, lineWidth: 1))
                            .clipShape(Circle())
                            .offset(x: 4, y: -4)
                    }
                }

                VStack(spacing: 2) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(locked ? WorkbenchTheme.secondary : WorkbenchTheme.ink)
                    Text(subtitle)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .padding(.horizontal, 6)
            .background(locked ? WorkbenchTheme.surface.opacity(0.72) : WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(
                        locked
                            ? WorkbenchTheme.deepSea.opacity(0.28)
                            : (emphasize ? WorkbenchTheme.amber.opacity(0.35) : WorkbenchTheme.hairline),
                        lineWidth: locked ? 1.5 : 1
                    )
            )
            .shadow(color: .black.opacity(locked ? 0.02 : 0.025), radius: 6, y: 2)
            .opacity(locked ? 0.92 : 1)
        }
        .buttonStyle(.plain)
        .disabled(locked)
        .accessibilityLabel(locked ? "\(title) locked while paused" : "\(title) \(subtitle)")
    }

    private var timelineSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Trip Timeline")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                Spacer()
                Button("View All") {
                    viewModel.present(.fullTimeline)
                }
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.deepSea)
            }

            if viewModel.recentTimelineEvents.isEmpty {
                Text("Events will appear as you fish.")
                    .font(.system(size: 14))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .padding(.vertical, 8)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(viewModel.recentTimelineEvents) { event in
                        timelineRow(event)
                    }
                }
                .padding(14)
                .background(WorkbenchTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18))
            }
        }
    }

    private func timelineRow(_ event: TimelineEventItem) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Image(systemName: timelineIcon(event.kind))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.deepSea)
                    .frame(width: 24, height: 24)
                    .background(WorkbenchTheme.mint.opacity(0.2))
                    .clipShape(Circle())
                Rectangle()
                    .fill(WorkbenchTheme.hairline)
                    .frame(width: 1, height: 28)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(timeString(event.at))
                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                    .foregroundStyle(WorkbenchTheme.secondary)
                Text(event.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                Text(event.detail)
                    .font(.system(size: 13))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }
            Spacer()
        }
        .padding(.bottom, 6)
    }

    private func timelineIcon(_ kind: TimelineEventKind) -> String {
        switch kind {
        case .catchLogged: return "fish"
        case .lureSwitch: return "arrow.triangle.2.circlepath"
        case .methodSwitch: return "figure.fishing"
        case .pause: return "pause.fill"
        case .resume: return "play.fill"
        }
    }

    private func timeString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    // MARK: - Review

    private var reviewStickyHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("REVIEW")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(WorkbenchTheme.mint)

            HStack(alignment: .center, spacing: 8) {
                Button {
                    showKeepFishingConfirm = true
                } label: {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")

                Text("Review Trip")
                    .font(.system(size: 28, weight: .bold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)

                Spacer(minLength: 0)
            }

            if let trip = viewModel.trip {
                HStack(spacing: 8) {
                    reviewMetaPill(
                        icon: .reviewTimer,
                        text: tripTimeRangeText(start: trip.startedAt, end: trip.endedAt ?? Date())
                    )
                    reviewMetaPill(icon: .mapPin, text: viewModel.spotTitle)
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.pageBackground)
    }

    private var reviewScrollContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let preview = viewModel.reviewRecap {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                    spacing: 10
                ) {
                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            metricDetailKind = .catches
                        }
                    } label: {
                        reviewMetricTile(
                            icon: .reviewFish,
                            title: "Catches",
                            value: "\(preview.catchCount)"
                        )
                    }
                    .buttonStyle(.plain)

                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            metricDetailKind = .active
                        }
                    } label: {
                        reviewMetricTile(
                            icon: .reviewTimer,
                            title: "Active",
                            value: DurationText.format(preview.effectiveFishingSeconds)
                        )
                    }
                    .buttonStyle(.plain)

                    Button {
                        withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                            metricDetailKind = .paused
                        }
                    } label: {
                        reviewMetricTile(
                            icon: .reviewPause,
                            title: "Paused",
                            value: DurationText.format(max(0, preview.totalSpanSeconds - preview.effectiveFishingSeconds))
                        )
                    }
                    .buttonStyle(.plain)

                    reviewMetricTile(
                        icon: .reviewSpan,
                        title: "Total Span",
                        value: DurationText.format(preview.totalSpanSeconds)
                    )
                }

                if let trip = viewModel.trip {
                    ReviewBaitUsageCard(trip: trip) { lure in
                        baitDisplayName(lure)
                    }
                }
            }

            if let trip = viewModel.trip {
                WeatherConditionsSection(
                    weather: viewModel.weatherEditor,
                    tripID: trip.id,
                    tripEndedAt: trip.endedAt,
                    onChooseLocation: { viewModel.chooseWeatherLocation() },
                    onUseCurrentLocation: { viewModel.useCurrentLocationForWeather() }
                )
            }

            reviewNotesCard
        }
    }

    private var reviewBottomBar: some View {
        VStack(spacing: 4) {
            if let message = viewModel.errorMessage {
                Text(message)
                    .font(.system(size: 13))
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            HStack(spacing: 10) {
                Button {
                    showAbandonConfirm = true
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Color.red.opacity(0.9))
                        .frame(width: 48, height: 48)
                        .background(Color.red.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Discard Trip")

                Button {
                    withAnimation(.easeInOut(duration: 0.32)) {
                        viewModel.saveAndViewRecap()
                    }
                } label: {
                    Text("Save Trip")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .frame(maxWidth: .infinity)
                        .frame(height: 48)
                        .background(WorkbenchTheme.mint)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(
            WorkbenchTheme.pageBackground
                .shadow(color: .black.opacity(0.06), radius: 8, y: -2)
                .ignoresSafeArea(edges: .bottom)
        )
    }

    private func tripTimeRangeText(start: Date, end: Date) -> String {
        "\(timeString(start)) – \(timeString(end))"
    }

    private func reviewMetaPill(icon: WorkbenchAssetIcon, text: String) -> some View {
        HStack(spacing: 6) {
            WorkbenchIcon(icon: icon, size: 12, color: WorkbenchTheme.deepSea)
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(WorkbenchTheme.ink)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(WorkbenchTheme.surface)
        .clipShape(Capsule())
    }

    private func reviewMetricTile(icon: WorkbenchAssetIcon, title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(WorkbenchTheme.mint.opacity(0.2))
                    .frame(width: 36, height: 36)
                WorkbenchIcon(icon: icon, size: 18, color: WorkbenchTheme.deepSea)
            }
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(WorkbenchTheme.secondary)
            Text(value)
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .foregroundStyle(WorkbenchTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.03), radius: 8, y: 2)
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var reviewNotesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                WorkbenchIcon(icon: .weatherNotes, size: 16, color: WorkbenchTheme.deepSea)
                Text("Notes")
                    .font(.system(size: 16, weight: .semibold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
            }

            HStack(spacing: 10) {
                WorkbenchIcon(icon: .weatherTide, size: 16, color: WorkbenchTheme.deepSea)
                TextField("Tide", text: $viewModel.tideNote)
                    .textFieldStyle(.plain)
                    .focused($reviewNotesFocus, equals: .tide)
            }
            .padding(12)
            .background(WorkbenchTheme.pageBackground)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            TextField("Trip notes", text: $viewModel.notes, axis: .vertical)
                .lineLimit(3...5)
                .textFieldStyle(.plain)
                .focused($reviewNotesFocus, equals: .notes)
                .padding(12)
                .background(WorkbenchTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .padding(16)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .foregroundStyle(WorkbenchTheme.ink)
        .shadow(color: .black.opacity(0.03), radius: 8, y: 2)
        .id(reviewNotesCardID)
    }

    // MARK: - Completed

    private var completedContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Trip Saved")
                    .font(.system(size: 12, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(WorkbenchTheme.mint)
                Text(viewModel.completedTrip?.spot?.name ?? "Unspecified spot")
                    .font(.system(size: 28, weight: .bold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
                if let trip = viewModel.completedTrip {
                    Text(headerDate(for: trip.startedAt))
                        .font(.system(size: 14))
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
            }

            if let recap = viewModel.recap {
                HStack(spacing: 10) {
                    resultChip("Catches", "\(recap.catchCount)")
                    resultChip("Active Time", DurationText.format(recap.effectiveFishingSeconds))
                    resultChip("Catches / hr", String(format: "%.2f", recap.catchesPerHour))
                }

                if recap.catchCount == 0 {
                    Text("No catches today. Your fishing time still counts.")
                        .font(.system(size: 15))
                        .foregroundStyle(WorkbenchTheme.secondary)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(WorkbenchTheme.surface)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                if let trip = viewModel.completedTrip {
                    completedLureTimeline(trip)
                }

                if let snapshot = viewModel.completedWeatherSnapshot,
                   snapshot.confirmedData != .empty || snapshot.provider != .none {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Weather Conditions")
                                .font(.system(size: 16, weight: .semibold))
                            Spacer()
                            Text(snapshot.dataOriginLabel)
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(WorkbenchTheme.deepSea)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(WorkbenchTheme.mint.opacity(0.25))
                                .clipShape(Capsule())
                        }
                        if let condition = snapshot.confirmedData.condition {
                            Text(condition)
                                .font(.system(size: 14))
                                .foregroundStyle(WorkbenchTheme.ink)
                        }
                        Text("End-of-trip snapshot · saved values are not re-fetched.")
                            .font(.system(size: 12))
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(WorkbenchTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                }

                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Bait / Lure Effectiveness")
                            .font(.system(size: 16, weight: .semibold))
                        Spacer()
                        if recap.lureStats.count < 3 || recap.catchCount == 0 {
                            Text("Limited Data")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(WorkbenchTheme.amber)
                        }
                    }
                    ForEach(recap.lureStats) { stat in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(baitDisplayName(stat.lure))
                                    .font(.system(size: 14, weight: .semibold))
                                Spacer()
                                Text("\(stat.catchCount) · \(DurationText.format(stat.effectiveSeconds)) · \(DurationText.rate(stat.catchesPerHour))")
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(WorkbenchTheme.secondary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            GeometryReader { geo in
                                let maxSeconds = max(recap.lureStats.map(\.effectiveSeconds).max() ?? 1, 1)
                                let width = geo.size.width * CGFloat(stat.effectiveSeconds / maxSeconds)
                                ZStack(alignment: .leading) {
                                    Capsule().fill(WorkbenchTheme.hairline)
                                    Capsule()
                                        .fill(WorkbenchTheme.mint.opacity(stat.catchCount == 0 ? 0.35 : 0.9))
                                        .frame(width: max(width, 8))
                                }
                            }
                            .frame(height: 8)
                        }
                    }
                }
                .padding(16)
                .background(WorkbenchTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .foregroundStyle(WorkbenchTheme.ink)
            }

            Button {
                withAnimation(.easeInOut(duration: 0.32)) {
                    viewModel.finishCompleted()
                }
            } label: {
                Text("Done")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(WorkbenchTheme.mint)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }
        }
    }

    private func resultChip(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.secondary)
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(WorkbenchTheme.ink)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func headerDate(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        return formatter.string(from: date)
    }

    private func completedLureTimeline(_ trip: TripSession) -> some View {
        let end = trip.endedAt ?? trip.startedAt
        let span = max(end.timeIntervalSince(trip.startedAt), 1)

        return VStack(alignment: .leading, spacing: 10) {
            Text("Session Timeline")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.ink)

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(WorkbenchTheme.deepSea.opacity(0.12))
                        .frame(height: 10)

                    ForEach(Array(trip.segments.enumerated()), id: \.element.id) { index, segment in
                        let startX = CGFloat(segment.startedAt.timeIntervalSince(trip.startedAt) / span) * geo.size.width
                        let segEnd = segment.endedAt ?? end
                        let width = max(6, CGFloat(segEnd.timeIntervalSince(segment.startedAt) / span) * geo.size.width)
                        Capsule()
                            .fill(index % 2 == 0 ? WorkbenchTheme.mint.opacity(0.85) : WorkbenchTheme.deepSea.opacity(0.55))
                            .frame(width: width, height: 10)
                            .offset(x: startX)
                    }

                    ForEach(trip.pauses) { pause in
                        let startX = CGFloat(pause.startedAt.timeIntervalSince(trip.startedAt) / span) * geo.size.width
                        let pauseEnd = pause.endedAt ?? end
                        let width = max(4, CGFloat(pauseEnd.timeIntervalSince(pause.startedAt) / span) * geo.size.width)
                        Capsule()
                            .fill(WorkbenchTheme.amber.opacity(0.9))
                            .frame(width: width, height: 10)
                            .offset(x: startX)
                    }

                    ForEach(trip.catches) { entry in
                        let x = CGFloat(entry.caughtAt.timeIntervalSince(trip.startedAt) / span) * geo.size.width
                        Circle()
                            .fill(WorkbenchTheme.ink)
                            .frame(width: 8, height: 8)
                            .offset(x: min(max(x - 4, 0), geo.size.width - 8), y: 1)
                    }
                }
            }
            .frame(height: 14)

            HStack(spacing: 12) {
                legendDot(WorkbenchTheme.mint, "Bait")
                legendDot(WorkbenchTheme.amber, "Pause")
                legendDot(WorkbenchTheme.ink, "Catch")
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(WorkbenchTheme.secondary)
        }
        .padding(16)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private func legendDot(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(title)
        }
    }

    private func toastBanner(_ text: String) -> some View {
        HStack(spacing: 12) {
            Text(text)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.ink)
            if viewModel.toastAllowsUndo {
                Button("Undo") {
                    viewModel.undoLastCatch()
                }
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(WorkbenchTheme.deepSea)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(WorkbenchTheme.mint)
        .clipShape(Capsule())
        .shadow(color: .black.opacity(0.08), radius: 10, y: 4)
    }
}
