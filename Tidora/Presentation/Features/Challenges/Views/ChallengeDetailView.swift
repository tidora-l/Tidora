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
    @State private var participantSheetTarget: ChallengeParticipant?
    @State private var confirmKick = false
    @State private var confirmBlock = false
    @State private var confirmReport = false

    private var challenge: FishingChallenge? {
        viewModel.challenges.first { $0.id == challengeID }
            ?? viewModel.myChallenges.first { $0.id == challengeID }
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
        .tidoraSubpage("Challenge", eyebrow: "MATCHUP", showsBack: !locksToMatchup) {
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
            await viewModel.refresh()
        }
        .onAppear {
            withAnimation(.spring(response: 0.72, dampingFraction: 0.78)) {
                heroAppeared = true
            }
            withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) {
                pulse = true
            }
        }
        .onReceive(Timer.publish(every: 1, on: .main, in: .common).autoconnect()) { date in
            tick = date
        }
        .alert("Cancel challenge?", isPresented: $confirmCancel) {
            Button("Keep challenge", role: .cancel) {}
            Button("Cancel challenge", role: .destructive) {
                Task { await viewModel.cancelChallenge(challengeID: challengeID) }
            }
        } message: {
            Text("This ends the matchup for everyone. You can create a new challenge afterward.")
        }
        .alert("Leave challenge?", isPresented: $confirmLeave) {
            Button("Stay", role: .cancel) {}
            Button("Leave", role: .destructive) {
                Task { await viewModel.leaveChallenge(challengeID: challengeID) }
            }
        } message: {
            Text("You will leave this matchup. You can only leave before you start fishing.")
        }
        .confirmationDialog(
            participantSheetTitle,
            isPresented: Binding(
                get: { participantSheetTarget != nil },
                set: { if !$0 { participantSheetTarget = nil } }
            ),
            titleVisibility: .visible
        ) {
            if let target = participantSheetTarget,
               let challenge,
               canKick(target, in: challenge) {
                Button("Kick from challenge", role: .destructive) {
                    confirmKick = true
                }
            }
            if participantSheetTarget != nil {
                Button("Block", role: .destructive) {
                    confirmBlock = true
                }
                Button("Report…", role: .destructive) {
                    confirmReport = true
                }
            }
            Button("Cancel", role: .cancel) {
                participantSheetTarget = nil
            }
        } message: {
            Text("Manage this angler for the current matchup.")
        }
        .alert("Remove participant?", isPresented: $confirmKick) {
            Button("Keep", role: .cancel) {}
            Button("Kick", role: .destructive) {
                guard let target = participantSheetTarget else { return }
                Task {
                    await viewModel.kickParticipant(challengeID: challengeID, userID: target.id)
                    participantSheetTarget = nil
                }
            }
        } message: {
            Text("They will leave this matchup. You can invite someone else afterward.")
        }
        .alert("Block this angler?", isPresented: $confirmBlock) {
            Button("Cancel", role: .cancel) {}
            Button("Block", role: .destructive) {
                guard let target = participantSheetTarget else { return }
                Task {
                    await viewModel.blockUser(userID: target.id)
                    if let challenge, canKick(target, in: challenge) {
                        await viewModel.kickParticipant(challengeID: challengeID, userID: target.id)
                    }
                    participantSheetTarget = nil
                }
            }
        } message: {
            Text("Blocked anglers are hidden from social features. If you are the host, they are also removed from this matchup.")
        }
        .confirmationDialog("Report reason", isPresented: $confirmReport, titleVisibility: .visible) {
            ForEach(["Harassment", "Cheating", "Spam", "Other"], id: \.self) { reason in
                Button(reason, role: .destructive) {
                    guard let target = participantSheetTarget else { return }
                    Task {
                        await viewModel.reportUser(userID: target.id, reason: reason)
                        participantSheetTarget = nil
                    }
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Reports are reviewed by Tidora. False reports may affect your account.")
        }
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

    private var participantSheetTitle: String {
        if let name = participantSheetTarget?.displayName, !name.isEmpty {
            return name
        }
        return "Opponent"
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
                }

                rulesCard(challenge)

                if challenge.hostUserID == viewModel.currentUserID,
                   !challenge.applications.filter({ $0.status == .pending }).isEmpty {
                    applicationsCard(challenge)
                }

                actionsStack(challenge, status: status, me: me)

                privacyNote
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
                        openSeatColumn
                    }
                }
                .frame(maxWidth: .infinity)
                .animation(.spring(response: 0.55, dampingFraction: 0.78), value: showOpponent)
            }

            if waitingForOpponent {
                Text("Waiting for an opponent to join")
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

    private var openSeatColumn: some View {
        VStack(spacing: 10) {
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
        return VStack(spacing: 10) {
            Button {
                guard allowsActions, let participant else { return }
                participantSheetTarget = participant
            } label: {
                ZStack {
                    Circle()
                        .stroke(WorkbenchTheme.mint.opacity(allowsActions ? 0.55 : 0.35), lineWidth: 2)
                        .frame(width: 86, height: 86)
                        .scaleEffect(pulse && isCurrentUser ? 1.06 : 1.0)

                    avatarView(
                        name: name,
                        image: isCurrentUser ? viewModel.localAvatarImage : nil
                    )
                }
            }
            .buttonStyle(.plain)
            .disabled(!allowsActions)
            .accessibilityLabel(allowsActions ? "Opponent actions" : name)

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

    private func avatarView(name: String, image: UIImage?) -> some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(red: 0.18, green: 0.42, blue: 0.48),
                            WorkbenchTheme.deepSea,
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    Text(initials(name))
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                }
            }
        }
        .frame(width: 74, height: 74)
        .clipShape(Circle())
        .overlay(Circle().stroke(.white.opacity(0.22), lineWidth: 1.5))
        .shadow(color: .black.opacity(0.25), radius: 10, y: 6)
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
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Rules")

            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                spacing: 10
            ) {
                ruleChip(title: "Win by", value: challenge.winRule.title)
                ruleChip(title: "Join", value: challenge.joinMode.title)
                ruleChip(
                    title: "Species",
                    value: challenge.speciesScope == .anySpecies
                        ? "Any species"
                        : (challenge.speciesNames.joined(separator: ", ").isEmpty
                            ? "Specified"
                            : challenge.speciesNames.joined(separator: ", "))
                )
            }

            ruleChip(title: "Photos", value: photoRequirementText(challenge), fullWidth: true)

            Text("Pause time does not extend the shared deadline. Only catches inside the window and linked to this challenge count as recorded catches.")
                .font(.system(size: 12))
                .foregroundStyle(WorkbenchTheme.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .challengePanel()
    }

    private func ruleChip(title: String, value: String, fullWidth: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(WorkbenchTheme.secondary)
            Text(value)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.pageBackground.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .gridCellColumns(fullWidth ? 2 : 1)
    }

    private func applicationsCard(_ challenge: FishingChallenge) -> some View {
        let pending = challenge.applications.filter { $0.status == .pending }
        return VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Applications")
            ForEach(pending) { application in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(application.displayName)
                            .font(.system(size: 15, weight: .semibold))
                        Spacer()
                        Text("Pending")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.amber)
                    }
                    if let message = application.message, !message.isEmpty {
                        Text(message)
                            .font(.system(size: 13))
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }
                    HStack(spacing: 10) {
                        Button {
                            Task {
                                await viewModel.acceptApplication(
                                    challengeID: challenge.id,
                                    applicationID: application.id
                                )
                            }
                        } label: {
                            Text("Accept")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(WorkbenchTheme.deepSea)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)

                        Button {
                            Task {
                                await viewModel.declineApplication(
                                    challengeID: challenge.id,
                                    applicationID: application.id
                                )
                            }
                        } label: {
                            Text("Decline")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(WorkbenchTheme.deepSea)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 11)
                                .background(WorkbenchTheme.pageBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(14)
                .background(WorkbenchTheme.pageBackground.opacity(0.7))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
        .padding(18)
        .challengePanel()
    }

    @ViewBuilder
    private func actionsStack(
        _ challenge: FishingChallenge,
        status: ChallengeLifecycleStatus,
        me: ChallengeParticipant?
    ) -> some View {
        VStack(spacing: 10) {
            if let me,
               me.rulesConfirmedAt == nil,
               [ChallengeLifecycleStatus.upcoming, .recruiting, .live].contains(status) {
                primaryButton("Confirm rules") {
                    Task { await viewModel.confirmRules(challengeID: challenge.id) }
                }
            }

            if status == .live, me != nil, challenge.isFull {
                Button {
                    viewModel.goToWorkbench(challengeID: challenge.id)
                } label: {
                    VStack(spacing: 4) {
                        Text("Start fishing")
                            .font(.system(size: 16, weight: .semibold))
                        Text("Open Workbench and begin your challenge trip.")
                            .font(.system(size: 12, weight: .medium))
                            .opacity(0.8)
                    }
                    .foregroundStyle(WorkbenchTheme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(WorkbenchTheme.mint)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            } else if status == .live, me != nil, !challenge.isFull {
                Text("Waiting for your opponent to join before fishing starts.")
                    .font(.system(size: 13))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(WorkbenchTheme.pageBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            if status == .awaitingResults
                || (tick > challenge.endsAt && status != .completed && status != .cancelled) {
                submitCard(challenge, me: me)
            }

            if challenge.canHostCancel(userID: viewModel.currentUserID) {
                destructiveButton("Cancel challenge") {
                    confirmCancel = true
                }
            } else if challenge.canChallengerLeave(userID: viewModel.currentUserID) {
                destructiveButton("Leave challenge") {
                    confirmLeave = true
                }
            }
        }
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

    private func resultsCard(_ challenge: FishingChallenge, result: ChallengeResultSnapshot) -> some View {
        let host = challenge.host
        let challenger = challenge.challenger

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                Text(result.isDraw ? "Draw" : "Result")
                    .font(.system(size: 22, weight: .bold, design: .serif))
                Spacer()
                if !result.isDraw, let winnerID = result.winnerParticipantID {
                    let winnerName = challenge.participants.first(where: { $0.id == winnerID })?.displayName ?? "Winner"
                    Text("\(winnerName) wins")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                }
            }

            HStack(alignment: .bottom, spacing: 12) {
                scoreColumn(
                    name: host?.displayName ?? "Host",
                    value: "\(result.hostRecordedCatches)",
                    emphasized: result.winnerParticipantID == host?.id
                )
                Text("—")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .padding(.bottom, 18)
                scoreColumn(
                    name: challenger?.displayName ?? "Challenger",
                    value: "\(result.challengerRecordedCatches)",
                    emphasized: result.winnerParticipantID == challenger?.id
                )
            }

            Text("RECORDED CATCHES")
                .font(.system(size: 10, weight: .bold))
                .tracking(0.7)
                .foregroundStyle(WorkbenchTheme.secondary)
                .frame(maxWidth: .infinity)

            Divider().overlay(WorkbenchTheme.hairline)

            comparisonRow("Longest catch", ChallengeFormatting.length(host?.longestCatchCm), ChallengeFormatting.length(challenger?.longestCatchCm))
            comparisonRow("Effective time", ChallengeFormatting.hours(host?.effectiveFishingSeconds), ChallengeFormatting.hours(challenger?.effectiveFishingSeconds))
            comparisonRow("Catch / hour", ChallengeFormatting.rate(host?.catchesPerHour), ChallengeFormatting.rate(challenger?.catchesPerHour))
        }
        .padding(18)
        .challengePanel()
    }

    private func scoreColumn(name: String, value: String, emphasized: Bool) -> some View {
        VStack(spacing: 6) {
            Text(value)
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(emphasized ? WorkbenchTheme.deepSea : WorkbenchTheme.ink)
            Text(name)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
    }

    private func comparisonRow(_ title: String, _ left: String, _ right: String) -> some View {
        HStack {
            Text(left)
                .font(.system(size: 14, weight: .semibold))
                .frame(maxWidth: .infinity)
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(WorkbenchTheme.secondary)
            Text(right)
                .font(.system(size: 14, weight: .semibold))
                .frame(maxWidth: .infinity)
        }
        .foregroundStyle(WorkbenchTheme.ink)
    }

    private var privacyNote: some View {
        Text("Participating shares this challenge’s recorded-catch score, and any verification photos you attach, with your opponent. Your broader personal log stays private.")
            .font(.system(size: 12))
            .foregroundStyle(WorkbenchTheme.secondary)
            .padding(.horizontal, 4)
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

    private func destructiveButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Color(red: 0.72, green: 0.22, blue: 0.2))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(Color(red: 0.72, green: 0.22, blue: 0.2).opacity(0.1))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isBusy)
    }

    private func initials(_ name: String) -> String {
        let parts = name.split(separator: " ").prefix(2).compactMap { $0.first.map(String.init) }
        return parts.isEmpty ? "?" : parts.joined().uppercased()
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
