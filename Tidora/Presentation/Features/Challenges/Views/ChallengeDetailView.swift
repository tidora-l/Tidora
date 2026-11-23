import Combine
import SwiftUI
import UIKit

struct ChallengeDetailView: View {
    @Bindable var viewModel: ChallengesViewModel
    let challengeID: String
    /// When true, this screen is the Challenges tab root during an active matchup (no back to create/join).
    var locksToMatchup: Bool = false
    var onOpenRecords: (() -> Void)? = nil
    @State private var tick = Date()
    @State private var heroAppeared = false
    @State private var pulse = false
    @State private var confirmCancel = false
    @State private var confirmLeave = false
    @State private var exitBusyKind: MatchupExitBusyKind?
    @State private var safetyTarget: ChallengeParticipant?
    @State private var catchesSheetTarget: ChallengeParticipant?
    @State private var catchesSheetAccent: Color = Color(red: 0.18, green: 0.42, blue: 0.92)
    @State private var catchesSheetItems: [ChallengeCatchItem] = []
    @State private var catchesSheetLoading = false
    @State private var showApplicationsPopup = false
    @State private var didRequestEmptyMatchupRefresh = false
    @State private var didAutoEnterLiveFishing = false

    private var challenge: FishingChallenge? {
        viewModel.challenges.first { $0.id == challengeID }
            ?? viewModel.myChallenges.first { $0.id == challengeID }
            ?? viewModel.challengeFromCache(id: challengeID)
    }

    var body: some View {
        Group {
            if let challenge {
                content(challenge)
            } else {
                ContentUnavailableView("Challenge unavailable", systemImage: "flag.slash")
            }
        }
        .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
        .tidoraSubpage(
            locksToMatchup ? "Challenge" : "Challenge Log",
            eyebrow: "MATCHUP",
            showsBack: !locksToMatchup
        ) {
            if locksToMatchup, let onOpenRecords {
                Button {
                    onOpenRecords()
                } label: {
                    Image(systemName: "list.bullet.rectangle")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                        .frame(width: 40, height: 40)
                        .background(WorkbenchTheme.surface)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(WorkbenchTheme.hairline, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Challenge Records")
            }
        }
        .task {
            viewModel.refreshLocalAvatar()
            // Always refresh this challenge so participant avatar URLs stay current
            // (including early-exit / awaiting-opponent log details).
            _ = await viewModel.fetchChallengeSnapshot(id: challengeID)
            await viewModel.refresh(showBusy: false, force: true)
        }
        .onAppear {
            withAnimation(.spring(response: 0.72, dampingFraction: 0.78)) {
                heroAppeared = true
            }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                pulse = true
            }
            autoEnterLiveFishingIfNeeded(at: Date())
        }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { date in
            tick = date
            refreshEmptyMatchupIfNeeded(at: date)
            autoEnterLiveFishingIfNeeded(at: date)
        }
        .alert("Cancel challenge?", isPresented: $confirmCancel) {
            Button("Keep challenge", role: .cancel) {}
            Button("Cancel challenge", role: .destructive) {
                Task { await runMatchupExit(.cancelling) }
            }
        } message: {
            Text("This ends the matchup for everyone. You can create a new challenge afterward.")
        }
        .alert("Leave challenge?", isPresented: $confirmLeave) {
            Button("Stay", role: .cancel) {}
            Button("Leave", role: .destructive) {
                Task { await runMatchupExit(.leaving) }
            }
        } message: {
            Text("You will leave this matchup. You can only leave before you start fishing.")
        }
        .overlay {
            if let exitBusyKind {
                matchupExitLoadingOverlay(exitBusyKind)
            }
        }
        .allowsHitTesting(exitBusyKind == nil)
        // Transparent cover so the panel sits above the tab bar and reaches the screen edge.
        .fullScreenCover(item: $safetyTarget) { target in
            let kickAllowed = challenge.map { canKick(target, in: $0) } ?? false
            ChallengeSafetySheet(
                displayName: target.displayName,
                canKick: kickAllowed,
                canRemoveOnBlock: kickAllowed,
                isBusy: viewModel.isBusy,
                onConfirm: { action in
                    let userID = target.id
                    withoutPresentationAnimation { safetyTarget = nil }
                    Task {
                        switch action {
                        case .kick:
                            await viewModel.kickParticipant(
                                challengeID: challengeID,
                                userID: userID
                            )
                        case .block:
                            _ = await viewModel.blockUserInMatchup(
                                userID: userID,
                                challengeID: challengeID,
                                removeFromMatchup: kickAllowed
                            )
                        case .report:
                            await viewModel.reportUser(
                                userID: userID,
                                reason: "Other",
                                alsoBlock: false
                            )
                        }
                    }
                },
                onClose: {
                    withoutPresentationAnimation { safetyTarget = nil }
                }
            )
            .presentationBackground(.clear)
        }
        .overlay {
            if let target = catchesSheetTarget {
                ChallengeCatchesSheet(
                    displayName: target.displayName.isEmpty ? "Angler" : target.displayName,
                    accent: catchesSheetAccent,
                    catches: catchesSheetItems,
                    isLoading: catchesSheetLoading,
                    onClose: {
                        catchesSheetTarget = nil
                        catchesSheetItems = []
                        catchesSheetLoading = false
                    }
                )
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                .zIndex(21)
            }
        }
        .overlay {
            if showApplicationsPopup, let challenge {
                ChallengeApplicationsPopup(
                    challenge: challenge,
                    isBusy: viewModel.isBusy,
                    currentUserID: viewModel.currentUserID,
                    currentUserAvatar: viewModel.localAvatarImage,
                    onAccept: { applicationID in
                        Task {
                            await viewModel.acceptApplication(
                                challengeID: challenge.id,
                                applicationID: applicationID
                            )
                            showApplicationsPopup = false
                        }
                    },
                    onDecline: { applicationID in
                        Task {
                            await viewModel.declineApplication(
                                challengeID: challenge.id,
                                applicationID: applicationID
                            )
                        }
                    },
                    onClose: { showApplicationsPopup = false }
                )
                .transition(.opacity.combined(with: .scale(scale: 0.96)))
                .zIndex(22)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: catchesSheetTarget?.id)
        .animation(.easeInOut(duration: 0.2), value: showApplicationsPopup)
        .alert(
            "Report received",
            isPresented: Binding(
                get: { viewModel.reportAcceptedMessage != nil },
                set: { if !$0 { viewModel.reportAcceptedMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) { viewModel.reportAcceptedMessage = nil }
        } message: {
            Text(viewModel.reportAcceptedMessage ?? "")
        }
    }

    private func refreshEmptyMatchupIfNeeded(at date: Date) {
        guard let challenge,
              !challenge.isCancelled,
              challenge.result == nil,
              !challenge.isFull,
              date >= challenge.startsAt,
              !didRequestEmptyMatchupRefresh else { return }
        didRequestEmptyMatchupRefresh = true
        Task {
            await viewModel.refresh(showBusy: false, force: true)
        }
    }

    /// When the prep countdown hits zero, jump straight into match fishing (+ Set your trip).
    private func autoEnterLiveFishingIfNeeded(at date: Date) {
        guard !didAutoEnterLiveFishing else { return }
        guard let challenge else { return }
        guard challenge.participant(userID: viewModel.currentUserID) != nil else { return }
        guard challenge.isFull else { return }
        guard challenge.lifecycleStatus(at: date) == .live else { return }
        didAutoEnterLiveFishing = true
        viewModel.goToWorkbench(challengeID: challenge.id)
    }

    private func canKick(_ target: ChallengeParticipant, in challenge: FishingChallenge) -> Bool {
        guard challenge.hostUserID == viewModel.currentUserID else { return false }
        guard target.id != viewModel.currentUserID else { return false }
        guard target.role != .host else { return false }
        let status = challenge.lifecycleStatus(at: tick)
        switch status {
        case .recruiting, .upcoming:
            return true
        default:
            return false
        }
    }

    private func canManageOpponent(in challenge: FishingChallenge) -> Bool {
        guard challenge.challenger != nil else { return false }
        let status = challenge.lifecycleStatus(at: tick)
        switch status {
        case .recruiting, .upcoming, .live, .awaitingResults, .completed:
            return true
        case .cancelled:
            return false
        }
    }

    private func content(_ challenge: FishingChallenge) -> some View {
        let status = challenge.lifecycleStatus(at: tick)
        let me = challenge.participant(userID: viewModel.currentUserID)

        return ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                hero(challenge, status: status)

                if status == .completed, let result = challenge.result {
                    resultsCard(challenge, result: result)
                } else if challenge.isAwaitingOpponentSettlement(for: viewModel.currentUserID, at: tick) {
                    awaitingSettlementCard(challenge)
                }

                rulesCard(challenge)

                actionsStack(challenge, status: status, me: me)

                bottomNotes(challenge, status: status, me: me)
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func hero(_ challenge: FishingChallenge, status: ChallengeLifecycleStatus) -> some View {
        let host = challenge.host
        let challenger = challenge.challenger
        let showOpponent = challenger != nil

        return VStack(spacing: 22) {
            HStack {
                Text(status.title.uppercased())
                    .font(.system(size: 11, weight: .bold))
                    .tracking(1.0)
                    .foregroundStyle(WorkbenchTheme.mint)
                Spacer()
                if challenge.joinMode == .inviteOnly {
                    Button {
                        UIPasteboard.general.string = challenge.inviteCode
                        viewModel.toastMessage = "Invite code copied"
                    } label: {
                        HStack(spacing: 6) {
                            Text(challenge.inviteCode)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundStyle(.white.opacity(0.92))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.white.opacity(0.12))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }

            Text(challenge.name)
                .font(.system(size: 26, weight: .bold, design: .serif))
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .fixedSize(horizontal: false, vertical: true)

            countdownBlock(challenge, status: status)

            matchupArena(
                challenge: challenge,
                host: host,
                challenger: challenger,
                showOpponent: showOpponent,
                waitingForOpponent: !showOpponent && status != .completed && status != .cancelled
            )
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [
                    WorkbenchTheme.deepSea,
                    Color(red: 0.07, green: 0.2, blue: 0.26),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .scaleEffect(heroAppeared ? 1 : 0.94)
        .opacity(heroAppeared ? 1 : 0)
    }

    private func countdownBlock(
        _ challenge: FishingChallenge,
        status: ChallengeLifecycleStatus
    ) -> some View {
        VStack(spacing: 8) {
            Text(heroCountdownLabel(status))
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(.white.opacity(0.55))

            Text(heroCountdownValue(challenge, status: status))
                .font(.system(size: 36, weight: .bold, design: .monospaced))
                .foregroundStyle(WorkbenchTheme.mint)
                .minimumScaleFactor(0.65)
                .lineLimit(1)
                .padding(.horizontal, 18)
                .padding(.vertical, 12)
                .background(
                    Capsule()
                        .fill(.white.opacity(0.08))
                        .overlay(
                            Capsule()
                                .stroke(WorkbenchTheme.mint.opacity(pulse ? 0.55 : 0.22), lineWidth: 1.5)
                        )
                )
                .shadow(color: WorkbenchTheme.mint.opacity(pulse ? 0.28 : 0.08), radius: pulse ? 16 : 6)

            Text(challenge.winRule.title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.72))
        }
        .offset(y: heroAppeared ? 0 : 12)
    }

    private func matchupArena(
        challenge: FishingChallenge,
        host: ChallengeParticipant?,
        challenger: ChallengeParticipant?,
        showOpponent: Bool,
        waitingForOpponent: Bool
    ) -> some View {
        // Always show 1v1 slots: self on the left, opponent or open seat on the right.
        let leftParticipant: ChallengeParticipant? = {
            if host?.id == viewModel.currentUserID { return host }
            if challenger?.id == viewModel.currentUserID { return challenger }
            return host
        }()
        let rightParticipant: ChallengeParticipant? = {
            guard showOpponent else { return nil }
            if leftParticipant?.id == host?.id { return challenger }
            return host
        }()
        let leftRole = leftParticipant?.role == .challenger ? "Challenger" : "Host"
        let rightRole = rightParticipant?.role == .host ? "Host" : "Challenger"
        let manageEnabled = canManageOpponent(in: challenge)

        return VStack(spacing: 14) {
            HStack(spacing: 0) {
                avatarColumn(
                    participant: leftParticipant,
                    isCurrentUser: leftParticipant?.id == viewModel.currentUserID,
                    role: leftRole,
                    side: .leading,
                    allowsActions: false
                )
                .frame(maxWidth: .infinity)

                vsBadge

                Group {
                    if let rightParticipant {
                        avatarColumn(
                            participant: rightParticipant,
                            isCurrentUser: rightParticipant.id == viewModel.currentUserID,
                            role: rightRole,
                            side: .trailing,
                            allowsActions: manageEnabled && rightParticipant.id != viewModel.currentUserID
                        )
                    } else {
                        openSeatColumn(challenge)
                    }
                }
                .frame(maxWidth: .infinity)
                .animation(.spring(response: 0.55, dampingFraction: 0.78), value: showOpponent)
            }

            if waitingForOpponent {
                let pendingCount = pendingApplicationCount(in: challenge)
                let isHost = challenge.hostUserID == viewModel.currentUserID
                Text(
                    isHost && pendingCount > 0
                        ? "Tap open slot to review \(pendingCount) join request\(pendingCount == 1 ? "" : "s")"
                        : "Waiting for an opponent to join"
                )
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.62))
                    .opacity(pulse ? 1 : 0.55)
            } else if manageEnabled {
                Text("Tap opponent avatar for kick, block, or report")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
        .padding(.top, 4)
    }

    private func pendingApplicationCount(in challenge: FishingChallenge) -> Int {
        challenge.applications.filter { $0.status == .pending }.count
    }

    private func canReviewApplications(in challenge: FishingChallenge) -> Bool {
        challenge.hostUserID == viewModel.currentUserID
            && challenge.challenger == nil
            && [ChallengeLifecycleStatus.recruiting, .upcoming].contains(
                challenge.lifecycleStatus(at: tick)
            )
    }

    private var vsBadge: some View {
        Image("vs-vs")
            .resizable()
            .scaledToFit()
            .frame(width: 72, height: 72)
            .scaleEffect(pulse ? 1.08 : 0.94)
            .shadow(color: WorkbenchTheme.mint.opacity(pulse ? 0.35 : 0.1), radius: pulse ? 14 : 5)
            .accessibilityLabel("Versus")
    }

    private enum AvatarSide {
        case leading
        case trailing
    }

    private func openSeatColumn(_ challenge: FishingChallenge) -> some View {
        let pendingCount = pendingApplicationCount(in: challenge)
        let canReview = canReviewApplications(in: challenge)

        return VStack(spacing: 10) {
            ZStack(alignment: .topTrailing) {
                ZStack {
                    Circle()
                        .stroke(
                            WorkbenchTheme.mint.opacity(pulse ? 0.55 : 0.28),
                            style: StrokeStyle(lineWidth: 2, dash: [5, 4])
                        )
                        .frame(width: 86, height: 86)
                        .scaleEffect(pulse ? 1.04 : 1.0)

                    Circle()
                        .fill(.white.opacity(0.08))
                        .frame(width: 74, height: 74)
                        .overlay(
                            Circle().stroke(.white.opacity(0.18), lineWidth: 1.5)
                        )

                    Image(systemName: "plus")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundStyle(WorkbenchTheme.mint.opacity(pulse ? 1 : 0.7))
                }

                if canReview, pendingCount > 0 {
                    Text(pendingCount > 99 ? "99+" : "\(pendingCount)")
                        .font(.system(size: pendingCount > 9 ? 10 : 11, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, pendingCount > 9 ? 6 : 0)
                        .frame(minWidth: 20, minHeight: 20)
                        .background(Capsule().fill(Color(red: 0.92, green: 0.22, blue: 0.24)))
                        .overlay(
                            Capsule()
                                .stroke(Color.white.opacity(0.92), lineWidth: 1.5)
                        )
                        .shadow(color: .black.opacity(0.22), radius: 3, y: 1)
                        .offset(x: 2, y: -2)
                        .accessibilityLabel("\(pendingCount) join requests")
                }
            }
            .contentShape(Circle())
            .onTapGesture {
                guard canReview, pendingCount > 0 else { return }
                showApplicationsPopup = true
            }

            Text("Open slot")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white.opacity(0.78))
                .lineLimit(1)

            Text("OPPONENT")
                .font(.system(size: 10, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(.white.opacity(0.5))
        }
        .opacity(heroAppeared ? 1 : 0)
        .offset(x: heroAppeared ? 0 : 18)
    }

    private func avatarColumn(
        participant: ChallengeParticipant?,
        isCurrentUser: Bool,
        role: String,
        side: AvatarSide,
        allowsActions: Bool
    ) -> some View {
        let name = participant?.displayName ?? role
        let presentation = viewModel.avatarPresentation(for: participant)
        let avatar = ChallengeUserAvatar(
            name: name,
            localImage: presentation.localImage,
            remoteURL: presentation.remoteURL,
            size: 74,
            fontSize: 22
        )
        .shadow(color: .black.opacity(0.25), radius: 10, y: 6)

        return VStack(spacing: 10) {
            ZStack {
                Circle()
                    .stroke(WorkbenchTheme.mint.opacity(allowsActions ? 0.55 : 0.35), lineWidth: 2)
                    .frame(width: 86, height: 86)
                    .scaleEffect(pulse && isCurrentUser ? 1.06 : 1.0)

                if allowsActions, let participant {
                    Button {
                        withoutPresentationAnimation { safetyTarget = participant }
                    } label: {
                        avatar
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Opponent actions")
                } else {
                    avatar
                        .accessibilityLabel(name)
                }
            }

            Text(name)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            Text(role.uppercased())
                .font(.system(size: 10, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(.white.opacity(0.5))
        }
        .opacity(heroAppeared ? 1 : 0)
        .offset(x: heroAppeared ? 0 : (side == .leading ? -18 : 18))
    }

    private func heroCountdownLabel(_ status: ChallengeLifecycleStatus) -> String {
        switch status {
        case .live: return "ENDS IN"
        case .upcoming: return "STARTS IN"
        case .awaitingResults: return "SUBMIT BY"
        case .completed: return "FINISHED"
        case .recruiting: return "STARTS IN"
        case .cancelled: return "CANCELLED"
        }
    }

    private func heroCountdownValue(
        _ challenge: FishingChallenge,
        status: ChallengeLifecycleStatus
    ) -> String {
        switch status {
        case .live:
            return viewModel.countdownText(until: challenge.endsAt, now: tick)
        case .upcoming, .recruiting:
            return viewModel.countdownText(until: challenge.startsAt, now: tick)
        case .awaitingResults:
            return ChallengeFormatting.localDateTime(challenge.submitDeadline)
        case .completed:
            return ChallengeFormatting.localDateTime(challenge.endsAt)
        case .cancelled:
            return "—"
        }
    }

    private func rulesCard(_ challenge: FishingChallenge) -> some View {
        let items = ruleChipItems(for: challenge)
        return VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Rules")

            ChallengeRulesChipGrid(items: items)

            Text("Pauses don’t extend the deadline. Only catches logged in this window count.")
                .font(.system(size: 12))
                .foregroundStyle(WorkbenchTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .challengePanel()
    }

    private func ruleChipItems(for challenge: FishingChallenge) -> [ChallengeRuleChipItem] {
        let speciesValue: String = {
            if challenge.speciesScope == .anySpecies { return "Any species" }
            let names = challenge.speciesNames.joined(separator: ", ")
            return names.isEmpty ? "Specified" : names
        }()
        let baitValue: String = {
            if let id = challenge.requiredBaitCategoryID,
               let category = BaitCategory(rawValue: id) {
                return category.title
            }
            return challenge.locksBait ? "Locked" : "Angler choice"
        }()
        return [
            .init(title: "Win by", value: challenge.winRule.title),
            .init(title: "Join", value: challenge.joinMode.title),
            .init(title: "Species", value: speciesValue),
            .init(
                title: "Method",
                value: challenge.locksMethod
                    ? (challenge.requiredMethodName ?? "Locked")
                    : "Angler choice"
            ),
            .init(title: "Bait", value: baitValue),
            .init(title: "Photos", value: photoRequirementText(challenge))
        ]
    }

    @ViewBuilder
    private func actionsStack(
        _ challenge: FishingChallenge,
        status: ChallengeLifecycleStatus,
        me: ChallengeParticipant?
    ) -> some View {
        VStack(spacing: 10) {
            // Live matchups auto-enter Workbench fishing when the start countdown ends.
            // No manual "Start Fishing" step on the prep screen.

            if challenge.isFull,
               status == .awaitingResults
                || (tick > challenge.endsAt && status != .completed && status != .cancelled) {
                submitCard(challenge, me: me)
            }

            // Manual cancel remains available before start; after start with no opponent,
            // the server cancels the empty matchup automatically.
            if challenge.canHostCancel(userID: viewModel.currentUserID),
               challenge.isFull || tick < challenge.startsAt {
                destructiveButton(
                    title: "Cancel challenge",
                    loadingTitle: "Cancelling…",
                    isLoading: exitBusyKind == .cancelling
                ) {
                    confirmCancel = true
                }
            } else if challenge.canChallengerLeave(userID: viewModel.currentUserID) {
                destructiveButton(
                    title: "Leave challenge",
                    loadingTitle: "Leaving…",
                    isLoading: exitBusyKind == .leaving
                ) {
                    confirmLeave = true
                }
            }
        }
    }

    private enum MatchupExitBusyKind {
        case cancelling
        case leaving

        var overlayTitle: String {
            switch self {
            case .cancelling: return "Cancelling matchup…"
            case .leaving: return "Leaving matchup…"
            }
        }
    }

    private func runMatchupExit(_ kind: MatchupExitBusyKind) async {
        guard exitBusyKind == nil else { return }
        exitBusyKind = kind
        defer { exitBusyKind = nil }
        switch kind {
        case .cancelling:
            await viewModel.cancelChallenge(challengeID: challengeID)
        case .leaving:
            await viewModel.leaveChallenge(challengeID: challengeID)
        }
    }

    private func matchupExitLoadingOverlay(_ kind: MatchupExitBusyKind) -> some View {
        PageLoadingOverlay(message: kind.overlayTitle, size: 112)
            .transition(.opacity)
            .animation(.easeInOut(duration: 0.18), value: exitBusyKind != nil)
    }

    private func submitCard(_ challenge: FishingChallenge, me: ChallengeParticipant?) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Submit recorded catches")
            Text("Publish a score snapshot for this challenge. Later edits to your personal log will not change a published result.")
                .font(.system(size: 13))
                .foregroundStyle(WorkbenchTheme.secondary)

            if let me, me.isSubmitted {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(ChallengeFormatting.catchLabel(me.recordedCatchCount))
                            .font(.system(size: 16, weight: .bold, design: .rounded))
                            .foregroundStyle(WorkbenchTheme.deepSea)
                        if challenge.result == nil {
                            Text("Waiting for opponent")
                                .font(.system(size: 13))
                                .foregroundStyle(WorkbenchTheme.secondary)
                        }
                    }
                    Spacer()
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(WorkbenchTheme.mint)
                        .font(.system(size: 22))
                }
                .padding(14)
                .background(WorkbenchTheme.pageBackground.opacity(0.75))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            } else {
                primaryButton("Submit linked trip") {
                    Task {
                        await viewModel.submitResults(challengeID: challenge.id, confirmEmpty: false)
                    }
                }
                secondaryButton("Confirm no catch (score 0)") {
                    Task {
                        await viewModel.submitResults(challengeID: challenge.id, confirmEmpty: true)
                    }
                }
            }

            if let message = viewModel.errorMessage {
                Text(message)
                    .font(.system(size: 12))
                    .foregroundStyle(.red)
            }
        }
        .padding(18)
        .challengePanel()
    }

    private var hostBlue: Color { Color(red: 0.18, green: 0.42, blue: 0.92) }
    private var challengerRed: Color { Color(red: 0.90, green: 0.28, blue: 0.30) }

    private func awaitingSettlementCard(_ challenge: FishingChallenge) -> some View {
        let me = challenge.participant(userID: viewModel.currentUserID)
        return VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Awaiting settlement")
            Text("You left early. Your score is locked while your opponent keeps fishing. Final PK result appears when the shared window ends or they also exit.")
                .font(.system(size: 13))
                .foregroundStyle(WorkbenchTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("YOUR SCORE")
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.5)
                        .foregroundStyle(WorkbenchTheme.secondary)
                    Text(ChallengeFormatting.catchLabel(me?.recordedCatchCount))
                        .font(.system(size: 18, weight: .bold, design: .rounded))
                        .foregroundStyle(WorkbenchTheme.ink)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WorkbenchTheme.pageBackground.opacity(0.75))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 4) {
                    Text("WINDOW ENDS")
                        .font(.system(size: 10, weight: .semibold))
                        .tracking(0.5)
                        .foregroundStyle(WorkbenchTheme.secondary)
                    Text(viewModel.countdownText(until: challenge.endsAt, now: tick))
                        .font(.system(size: 18, weight: .bold, design: .monospaced))
                        .foregroundStyle(WorkbenchTheme.amber)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(WorkbenchTheme.pageBackground.opacity(0.75))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(18)
        .challengePanel()
    }

    private func resultsCard(_ challenge: FishingChallenge, result: ChallengeResultSnapshot) -> some View {
        let host = challenge.host
        let challenger = challenge.challenger
        let uid = viewModel.currentUserID
        let didWin = !result.isDraw && result.winnerParticipantID == uid
        let badgeName = result.isDraw || didWin ? "challenge_success" : "challenge_fail"
        let headline: String = {
            if result.isDraw { return "Draw" }
            return didWin ? "Challenge success" : "Challenge failure"
        }()
        let localTrip = viewModel.linkedTrip(for: challenge.id)
        let localContext = localTrip.map { ChallengeScoring.tripContext(trip: $0) }
        let hostMethod = displaySummary(
            stored: host?.methodSummary,
            fallback: host?.id == uid ? localContext?.methodSummary : nil
        )
        let challengerMethod = displaySummary(
            stored: challenger?.methodSummary,
            fallback: challenger?.id == uid ? localContext?.methodSummary : nil
        )
        let hostBait = displaySummary(
            stored: host?.baitSummary,
            fallback: host?.id == uid ? localContext?.baitSummary : nil
        )
        let challengerBait = displaySummary(
            stored: challenger?.baitSummary,
            fallback: challenger?.id == uid ? localContext?.baitSummary : nil
        )
        let hostWeather = displaySummary(
            stored: host?.weatherSummary,
            fallback: host?.id == uid ? localContext?.weatherSummary : nil
        )
        let challengerWeather = displaySummary(
            stored: challenger?.weatherSummary,
            fallback: challenger?.id == uid ? localContext?.weatherSummary : nil
        )

        return VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .center, spacing: 14) {
                Image(badgeName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 76, height: 76)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 6) {
                    Text(headline)
                        .font(.system(size: 22, weight: .bold, design: .serif))
                    if !result.isDraw, let winnerID = result.winnerParticipantID {
                        let winnerName = challenge.participants.first(where: { $0.id == winnerID })?.displayName ?? "Winner"
                        Text("\(winnerName) wins")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.deepSea)
                    }
                    if result.endedEarly {
                        Text("Settled early")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: 10) {
                Button {
                    openCatchesSheet(participant: host, accent: hostBlue)
                } label: {
                    teamScorePill(
                        name: host?.displayName ?? "Host",
                        value: "\(result.hostRecordedCatches)",
                        color: hostBlue,
                        emphasized: result.winnerParticipantID == host?.id
                    )
                }
                .buttonStyle(.plain)
                .disabled(host == nil)
                .accessibilityHint("View recorded catches")

                Text("VS")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(WorkbenchTheme.secondary)

                Button {
                    openCatchesSheet(participant: challenger, accent: challengerRed)
                } label: {
                    teamScorePill(
                        name: challenger?.displayName ?? "Challenger",
                        value: "\(result.challengerRecordedCatches)",
                        color: challengerRed,
                        emphasized: result.winnerParticipantID == challenger?.id
                    )
                }
                .buttonStyle(.plain)
                .disabled(challenger == nil)
                .accessibilityHint("View recorded catches")
            }

            VStack(alignment: .leading, spacing: 14) {
                Text("STAT COMPARISON")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(WorkbenchTheme.secondary)

                dualBarMetric(
                    title: "Recorded catches",
                    leftValue: Double(result.hostRecordedCatches),
                    rightValue: Double(result.challengerRecordedCatches),
                    leftLabel: "\(result.hostRecordedCatches)",
                    rightLabel: "\(result.challengerRecordedCatches)"
                )
                dualBarMetric(
                    title: "Longest catch",
                    leftValue: host?.longestCatchCm ?? 0,
                    rightValue: challenger?.longestCatchCm ?? 0,
                    leftLabel: ChallengeFormatting.length(host?.longestCatchCm),
                    rightLabel: ChallengeFormatting.length(challenger?.longestCatchCm)
                )
                dualBarMetric(
                    title: "Effective time",
                    leftValue: host?.effectiveFishingSeconds ?? 0,
                    rightValue: challenger?.effectiveFishingSeconds ?? 0,
                    leftLabel: ChallengeFormatting.hours(host?.effectiveFishingSeconds),
                    rightLabel: ChallengeFormatting.hours(challenger?.effectiveFishingSeconds)
                )
                dualBarMetric(
                    title: "Catch / hour",
                    leftValue: host?.catchesPerHour ?? 0,
                    rightValue: challenger?.catchesPerHour ?? 0,
                    leftLabel: ChallengeFormatting.rate(host?.catchesPerHour),
                    rightLabel: ChallengeFormatting.rate(challenger?.catchesPerHour)
                )
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("SESSION DETAILS")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(WorkbenchTheme.secondary)

                detailCompareRow(
                    title: "Method",
                    left: hostMethod,
                    right: challengerMethod,
                    headerIcon: .method
                )
                detailCompareRow(
                    title: "Bait",
                    left: hostBait,
                    right: challengerBait,
                    headerIcon: .lure
                )
                detailCompareRow(
                    title: "Weather",
                    left: hostWeather,
                    right: challengerWeather,
                    headerIcon: .weatherCloud
                )
            }
        }
        .padding(18)
        .challengePanel()
    }

    private func displaySummary(stored: String?, fallback: String?) -> String {
        let primary = stored?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !primary.isEmpty { return primary }
        let secondary = fallback?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return secondary.isEmpty ? "—" : secondary
    }

    private func openCatchesSheet(participant: ChallengeParticipant?, accent: Color) {
        guard let participant else { return }
        catchesSheetAccent = accent
        catchesSheetTarget = participant
        catchesSheetItems = []
        catchesSheetLoading = true
        Task {
            let payload = await viewModel.fetchCatches(
                challengeID: challengeID,
                participantUserID: participant.id
            )
            guard catchesSheetTarget?.id == participant.id else { return }
            catchesSheetItems = payload?.catches ?? []
            catchesSheetLoading = false
        }
    }

    private func teamScorePill(name: String, value: String, color: Color, emphasized: Bool) -> some View {
        VStack(spacing: 8) {
            Text(value)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .foregroundStyle(emphasized ? color : WorkbenchTheme.ink)
            Text(name)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Capsule()
                .fill(color)
                .frame(width: 28, height: 4)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(color.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func dualBarMetric(
        title: String,
        leftValue: Double,
        rightValue: Double,
        leftLabel: String,
        rightLabel: String
    ) -> some View {
        let maxValue = max(leftValue, rightValue, 0.0001)
        let leftRatio = max(0, min(1, leftValue / maxValue))
        let rightRatio = max(0, min(1, rightValue / maxValue))

        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(leftLabel)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(hostBlue)
                Spacer()
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.secondary)
                Spacer()
                Text(rightLabel)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .foregroundStyle(challengerRed)
            }

            GeometryReader { geo in
                let width = geo.size.width
                let gap: CGFloat = 8
                let half = (width - gap) / 2
                HStack(spacing: gap) {
                    ZStack(alignment: .trailing) {
                        Capsule().fill(hostBlue.opacity(0.12))
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [hostBlue.opacity(0.75), hostBlue],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(8, half * leftRatio))
                    }
                    .frame(width: half, height: 10)

                    ZStack(alignment: .leading) {
                        Capsule().fill(challengerRed.opacity(0.12))
                        Capsule()
                            .fill(
                                LinearGradient(
                                    colors: [challengerRed, challengerRed.opacity(0.75)],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: max(8, half * rightRatio))
                    }
                    .frame(width: half, height: 10)
                }
            }
            .frame(height: 10)
        }
    }

    private func detailCompareRow(
        title: String,
        left: String,
        right: String,
        headerIcon: WorkbenchAssetIcon
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                WorkbenchIcon(icon: headerIcon, size: 13, color: WorkbenchTheme.secondary)
                Text(title.uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(WorkbenchTheme.secondary)
            }

            // Grid keeps both side cells the same height when copy wraps unevenly.
            Grid(horizontalSpacing: 10, verticalSpacing: 0) {
                GridRow(alignment: .top) {
                    detailCompareCell(kind: title, text: left, tint: hostBlue)
                    detailCompareCell(kind: title, text: right, tint: challengerRed)
                }
            }
        }
    }

    private func detailCompareCell(kind: String, text: String, tint: Color) -> some View {
        Group {
            if kind == "Weather" {
                Text(text)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                HStack(spacing: 12) {
                    sessionDetailIcons(kind: kind, text: text, tint: tint)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 12)
        .frame(minHeight: 54)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        .background(tint.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind): \(text)")
    }

    @ViewBuilder
    private func sessionDetailIcons(kind: String, text: String, tint: Color) -> some View {
        switch kind {
        case "Method":
            let methods = methodOptions(for: text)
            if methods.isEmpty {
                WorkbenchIcon(icon: .method, size: 26, color: tint)
            } else {
                ForEach(methods) { method in
                    Image(method.assetName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 28, height: 28)
                }
            }
        case "Bait":
            let baits = baitCategories(for: text)
            if baits.isEmpty {
                WorkbenchIcon(icon: .lure, size: 25, color: tint)
            } else {
                ForEach(baits) { bait in
                    BaitCategoryIcon(category: bait, size: 25, color: tint)
                }
            }
        default:
            EmptyView()
        }
    }

    private func methodOptions(for text: String) -> [FishingMethodOption] {
        text.split(separator: ",")
            .compactMap { FishingMethodOption.option(named: String($0)) }
    }

    private func baitCategories(for text: String) -> [BaitCategory] {
        var values: [BaitCategory] = []
        for token in text.split(separator: ",") {
            let lowered = token.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let category = BaitCategory.allCases.first {
                lowered.contains($0.title.lowercased())
                    || lowered.contains($0.rawValue.replacingOccurrences(of: "_", with: " "))
            } ?? {
                if lowered.contains("soft plastic") { return BaitCategory.artificialLures }
                if lowered.contains("lure") { return BaitCategory.artificialLures }
                return nil
            }()
            if let category, !values.contains(category) {
                values.append(category)
            }
        }
        return values
    }

    private func bottomNotes(
        _ challenge: FishingChallenge,
        status: ChallengeLifecycleStatus,
        me: ChallengeParticipant?
    ) -> some View {
        let showEmptySeatNote = !challenge.isFull
            && me != nil
            && [ChallengeLifecycleStatus.live, .upcoming, .recruiting].contains(status)

        return VStack(alignment: .leading, spacing: 6) {
            if showEmptySeatNote {
                Text(
                    tick >= challenge.startsAt
                        ? "No opponent joined — this matchup cancels automatically."
                        : "No opponent by start time — this matchup cancels automatically."
                )
                .font(.system(size: 12))
                .foregroundStyle(WorkbenchTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
            }

            Text("Scores and catch photos are shared with your opponent. Your personal log stays private.")
                .font(.system(size: 12))
                .foregroundStyle(WorkbenchTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 4)
        .padding(.top, 4)
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 17, weight: .semibold, design: .serif))
            .foregroundStyle(WorkbenchTheme.ink)
    }

    private func primaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(WorkbenchTheme.deepSea)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func secondaryButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.deepSea)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(WorkbenchTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func destructiveButton(
        title: String,
        loadingTitle: String,
        isLoading: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                        .controlSize(.small)
                        .tint(Color(red: 0.72, green: 0.22, blue: 0.2))
                }
                Text(isLoading ? loadingTitle : title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Color(red: 0.72, green: 0.22, blue: 0.2))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Color(red: 0.72, green: 0.22, blue: 0.2).opacity(isLoading ? 0.16 : 0.1))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isBusy || exitBusyKind != nil)
    }

    private func photoRequirementText(_ challenge: FishingChallenge) -> String {
        challenge.requiresCatchPhoto ? "Catch photo required" : "Optional"
    }
}

private extension View {
    func challengePanel() -> some View {
        self
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(WorkbenchTheme.hairline, lineWidth: 1)
            )
    }
}
