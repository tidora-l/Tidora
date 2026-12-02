import Combine
import SwiftUI

struct RootShellView: View {
    @Bindable var composition: AppComposition
    @State private var selectedTab = 0
    @State private var showMapSwiftUIPrewarm = false

    var body: some View {
        Group {
            // After a package switch, keep Auth / tabs off-screen so relaunch never flashes host UI.
            if AppletPluginService.shared.shouldHoldHostUIForSwitchedApplet {
                PageLoadingView(
                    style: .fullscreen,
                    message: "Opening…"
                )
            } else if composition.isAuthenticated {
                ZStack {
                    mainTabs
                        .opacity(composition.isResolvingLaunchDestination ? 0 : 1)
                        .allowsHitTesting(!composition.isResolvingLaunchDestination)

                    if composition.isResolvingLaunchDestination {
                        PageLoadingView(
                            style: .fullscreen,
                            message: "Importing session data…"
                        )
                            .transition(.opacity)
                            .zIndex(100)
                    }
                }
            } else if let authViewModel = composition.authViewModel {
                AuthView(viewModel: authViewModel)
            } else {
                PageLoadingView(
                    style: .fullscreen,
                    message: "Importing session data…"
                )
            }
        }
        .animation(.easeInOut(duration: 0.25), value: composition.isAuthenticated)
        .animation(.easeInOut(duration: 0.22), value: composition.isResolvingLaunchDestination)
        .background {
            if showMapSwiftUIPrewarm {
                MapKitSwiftUIPrewarmView()
                    .opacity(0.01)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .onAppear {
            // First visible frame — safest moment for the ATT dialog on a fresh install.
            LaunchPermissionSequencer.shared.startOnAppBecameActive()
            AppletPluginService.shared.restoreSwitchedAppletOnLaunch()
            composition.anglerViewModel.onOpenWorkbench = {
                selectedTab = 0
            }
            composition.challengesViewModel.onOpenWorkbench = { challengeID in
                composition.openChallengeInWorkbench(challengeID: challengeID)
                selectedTab = 0
            }
            composition.challengesViewModel.onPresentChallengeOutcome = { _ in
                selectedTab = 1
            }
            composition.workbenchViewModel.onPollLiveChallenge = { challengeID in
                await composition.challengesViewModel.fetchChallengeSnapshot(id: challengeID)
            }
            composition.workbenchViewModel.onChallengeTripSettled = { challengeID, trip, mode in
                // Sync pin release before async settle — otherwise the 2s timer restarts fishing.
                composition.challengesViewModel.releaseWorkbenchAfterTripSaved(
                    challengeID: challengeID,
                    trip: trip,
                    earlyExit: mode == .earlySettle
                )
                composition.workbenchViewModel.clearChallengeBanner()
                composition.workbenchViewModel.dismissChallengeTripSetupPrompt()
                Task { @MainActor in
                    do {
                        try await composition.cloudSync.syncNow()
                    } catch {
                        // Settle still runs with client-side score payload if upload lags.
                    }
                    switch mode {
                    case .earlySettle:
                        _ = await composition.challengesViewModel.earlySettleFromTrip(
                            challengeID: challengeID,
                            trip: trip
                        )
                    case .normalSubmit:
                        await composition.challengesViewModel.settleAfterTripCompleted(
                            challengeID: challengeID,
                            trip: trip
                        )
                    }
                    selectedTab = 1
                }
            }
            if composition.isAuthenticated {
                applyWorkbenchPinIfNeeded()
                if !composition.isResolvingLaunchDestination {
                    warmMapAfterLogin()
                }
            }
        }
        .onChange(of: composition.isAuthenticated) { _, isAuthenticated in
            if isAuthenticated {
                applyWorkbenchPinIfNeeded()
                if !composition.isResolvingLaunchDestination {
                    warmMapAfterLogin()
                }
            } else {
                showMapSwiftUIPrewarm = false
                selectedTab = 0
            }
        }
        .onChange(of: composition.isResolvingLaunchDestination) { _, resolving in
            if resolving {
                return
            }
            applyWorkbenchPinIfNeeded()
            if composition.isAuthenticated {
                warmMapAfterLogin()
            }
        }
        .onChange(of: composition.isPinnedToChallengeWorkbench) { _, pinned in
            if pinned {
                selectedTab = 0
            }
        }
        .onChange(of: composition.challengesViewModel.liveFishableChallenge?.id) { _, liveID in
            guard liveID != nil else { return }
            applyWorkbenchPinIfNeeded()
        }
        .onChange(of: selectedTab) { _, newTab in
            if composition.isPinnedToChallengeWorkbench, newTab != 0 {
                selectedTab = 0
                return
            }
            composition.revalidateOnTabEntry()
        }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { _ in
            guard composition.isAuthenticated else { return }
            guard !composition.isResolvingLaunchDestination else { return }
            applyWorkbenchPinIfNeeded()
        }
    }

    private func applyWorkbenchPinIfNeeded() {
        if shouldSelectWorkbenchOnLaunch {
            selectedTab = 0
        }
        if composition.enforceLiveChallengeWorkbenchRouting() {
            selectedTab = 0
        }
    }

    /// Normal live trip or PK pin — keep Workbench selected once routing finishes.
    private var shouldSelectWorkbenchOnLaunch: Bool {
        if composition.isPinnedToChallengeWorkbench {
            return true
        }
        switch composition.workbenchViewModel.phase {
        case .fishing, .paused, .review:
            return true
        case .ready, .completed:
            return false
        }
    }

    private func warmMapAfterLogin() {
        // Defer past first-frame Workbench paint so login → home stays smooth.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            MapKitPrewarmer.warmIfNeeded(region: composition.spotsViewModel.prewarmRegion)
            composition.spotsViewModel.prewarmDataIfNeeded()
            showMapSwiftUIPrewarm = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                showMapSwiftUIPrewarm = false
            }
        }
    }

    private var mainTabs: some View {
        TabView(selection: $selectedTab) {
            WorkbenchView(
                viewModel: composition.workbenchViewModel,
                makePastTripViewModel: composition.makePastTripViewModel
            )
            .tabItem {
                Label("Workbench", systemImage: "water.waves")
            }
            .tag(0)

            ChallengesView(viewModel: composition.challengesViewModel)
                .tabItem {
                    Label("Challenges", systemImage: "flag.checkered")
                }
                .tag(1)

            SpotsView(viewModel: composition.spotsViewModel)
                .tabItem {
                    Label("Spots", systemImage: "mappin.and.ellipse")
                }
                .tag(2)

            DebriefView(viewModel: composition.debriefViewModel)
                .tabItem {
                    Label("Insights", systemImage: "chart.line.uptrend.xyaxis")
                }
                .tag(3)

            AnglerView(viewModel: composition.anglerViewModel)
                .tabItem {
                    Label("Angler", systemImage: "person.crop.circle")
                }
                .tag(4)
        }
        .tint(WorkbenchTheme.mint)
        .dismissKeyboardOnOutsideTap()
    }
}
