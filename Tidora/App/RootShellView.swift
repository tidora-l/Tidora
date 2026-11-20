import SwiftUI

struct RootShellView: View {
    @Bindable var composition: AppComposition
    @State private var selectedTab = 0

    var body: some View {
        Group {
            if composition.isAuthenticated {
                mainTabs
            } else if let authViewModel = composition.authViewModel {
                AuthView(viewModel: authViewModel)
            } else {
                ProgressView("Loading…")
            }
        }
        .animation(.easeInOut(duration: 0.25), value: composition.isAuthenticated)
        .onAppear {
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
