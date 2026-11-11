import SwiftUI

struct WorkbenchView: View {
    @Bindable var viewModel: WorkbenchViewModel
    let makePastTripViewModel: () -> PastTripViewModel

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                WorkbenchTheme.pageBackground.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        header

                        switch viewModel.phase {
                        case .ready:
                            readyContent
                        case .fishing, .paused:
                            liveContent
                        case .review:
                            reviewContent
                        case .completed:
                            completedContent
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 120)
                }
                .scrollDismissesKeyboard(.interactively)

                if let toast = viewModel.toastMessage {
                    toastBanner(toast)
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .animation(.spring(response: 0.35, dampingFraction: 0.86), value: viewModel.toastMessage)
                }
            }
            .navigationBarHidden(true)
            .dismissKeyboardOnOutsideTap()
            .onAppear { viewModel.onAppear() }
            .onDisappear { viewModel.onDisappear() }
            .sheet(item: $viewModel.activeSheet) { sheet in
                switch sheet {
                case .spotPicker:
                    SpotPickerSheet(viewModel: viewModel)
                case .switchLure:
                    SwitchLureSheet(viewModel: viewModel)
                case .logCatch:
                    LogCatchSheet(viewModel: viewModel)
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
                }
            }
        }
        .tint(WorkbenchTheme.mint)
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(viewModel.headerDateText)
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(1.1)
                    .foregroundStyle(WorkbenchTheme.secondary)
                Text("Workbench")
                    .font(.system(size: 32, weight: .bold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
            }
            Spacer()
            Button {
                viewModel.present(.tripSettings)
            } label: {
                WorkbenchIcon(icon: .settings, size: 18, color: WorkbenchTheme.ink)
                    .frame(width: 40, height: 40)
                    .background(WorkbenchTheme.surface)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.04), radius: 8, y: 2)
            }
        }
    }

    // MARK: - Ready

    private var readyContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                ShorelineHeroArt()
                    .clipShape(RoundedRectangle(cornerRadius: 20))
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
                    title: "Method",
                    value: viewModel.methodName
                ) {
                    viewModel.present(.tripSettings)
                }
                Divider().overlay(WorkbenchTheme.hairline)
                settingRow(
                    icon: .lure,
                    title: "Bait & Lures",
                    value: readyBaitValue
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
                    Text("Weather · Tide · Notes")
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
                viewModel.startFishing()
            } label: {
                Text("Start Fishing")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(WorkbenchTheme.mint)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }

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
        title: String,
        value: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                WorkbenchIcon(icon: icon, size: 20, color: WorkbenchTheme.deepSea)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.secondary)
                    Text(value)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.ink)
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
        return VStack(alignment: .leading, spacing: 18) {
            spotMeta

            timerHeroCard(paused: paused)

            currentLureModule

            actionArea(paused: paused)

            timelineSection

            if let error = viewModel.errorMessage {
                Text(error).font(.footnote).foregroundStyle(.red)
            }
        }
    }

    private var spotMeta: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(viewModel.spotTitle)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.ink)
            Text(viewModel.methodSubtitle)
                .font(.system(size: 14))
                .foregroundStyle(WorkbenchTheme.secondary)
        }
    }

    private func timerHeroCard(paused: Bool) -> some View {
        ZStack {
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
                    Text("\(viewModel.trip?.catches.count ?? 0) Catches")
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

    private var currentLureModule: some View {
        HStack(spacing: 14) {
            LureSilhouetteView(lure: viewModel.currentLure)
                .padding(10)
                .background(WorkbenchTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 4) {
                Text("CURRENT BAIT / LURE")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.1)
                    .foregroundStyle(WorkbenchTheme.secondary)
                Text(baitDisplayName(viewModel.currentLure))
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                if let note = viewModel.currentBaitNote {
                    Text(note)
                        .font(.system(size: 13))
                        .foregroundStyle(WorkbenchTheme.secondary)
                        .lineLimit(2)
                }
                Text(lureDetailText)
                    .font(.system(size: 13))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }
            Spacer(minLength: 8)
            Button("Change") {
                viewModel.present(.switchLure)
            }
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(WorkbenchTheme.deepSea)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(WorkbenchTheme.deepSea.opacity(0.08))
            .clipShape(Capsule())
        }
        .padding(14)
        .background(WorkbenchTheme.surface.opacity(0.7))
        .clipShape(RoundedRectangle(cornerRadius: 18))
    }

    private var lureDetailText: String {
        let minutes = Int((viewModel.currentLureSeconds / 60).rounded())
        return "\(minutes)m active · \(viewModel.currentLureCatchCount) catches"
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

    private func actionArea(paused: Bool) -> some View {
        VStack(spacing: 12) {
            if paused {
                Button {
                    viewModel.resume()
                } label: {
                    Label("Resume Fishing", systemImage: "play.fill")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(WorkbenchTheme.mint)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
            } else {
                Button {
                    viewModel.present(.logCatch)
                } label: {
                    Label("Log Catch", systemImage: "plus")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(WorkbenchTheme.mint)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                }
            }

            if paused {
                HStack(spacing: 12) {
                    Button {
                        viewModel.present(.logCatch)
                    } label: {
                        Text("Log Catch")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(WorkbenchTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }

                    Button {
                        viewModel.present(.switchLure)
                    } label: {
                        Text("Change Bait / Lure")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(WorkbenchTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                }

                Button {
                    viewModel.beginEnding()
                } label: {
                    Text("End Trip")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .overlay(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(WorkbenchTheme.hairline, lineWidth: 1)
                        )
                }
            } else {
                HStack(spacing: 12) {
                    Button {
                        viewModel.pause()
                    } label: {
                        Text("Pause")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(WorkbenchTheme.surface)
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                    }

                    Button {
                        viewModel.beginEnding()
                    } label: {
                        Text("End Trip")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(WorkbenchTheme.secondary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .overlay(
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(WorkbenchTheme.hairline, lineWidth: 1)
                            )
                    }
                }
            }
        }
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

    private var reviewContent: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Review Trip")
                .font(.system(size: 24, weight: .bold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)

            if let trip = viewModel.trip, let endedAt = trip.endedAt {
                Text("Ended \(timeString(endedAt)) · \(viewModel.spotTitle)")
                    .font(.system(size: 14))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }

            if let preview = viewModel.reviewRecap {
                VStack(spacing: 12) {
                    reviewStat("Catches", "\(preview.catchCount)")
                    reviewStat("Active Time", DurationText.format(preview.effectiveFishingSeconds))
                    reviewStat("Paused", DurationText.format(max(0, preview.totalSpanSeconds - preview.effectiveFishingSeconds)))
                    reviewStat("Total Span", DurationText.format(preview.totalSpanSeconds))
                }
                .padding(16)
                .background(WorkbenchTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18))

                if let trip = viewModel.trip {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Bait / Lure Segments")
                            .font(.system(size: 16, weight: .semibold))
                        ForEach(trip.segments) { segment in
                            let seconds = TripTimelineCalculator.segmentEffectiveSeconds(
                                segment: segment,
                                pauses: trip.pauses
                            )
                            let catches = TripTimelineCalculator.catchCount(for: segment.id, in: trip)
                            HStack {
                                Text(baitDisplayName(segment.lure))
                                Spacer()
                                Text("\(DurationText.format(seconds)) · \(catches)")
                                    .foregroundStyle(WorkbenchTheme.secondary)
                            }
                            .font(.system(size: 14))
                        }
                    }
                    .padding(16)
                    .background(WorkbenchTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text("More Details")
                    .font(.system(size: 16, weight: .semibold))
                TextField("Weather", text: $viewModel.weatherNote)
                    .textFieldStyle(.plain)
                    .padding(12)
                    .background(WorkbenchTheme.pageBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                TextField("Tide", text: $viewModel.tideNote)
                    .textFieldStyle(.plain)
                    .padding(12)
                    .background(WorkbenchTheme.pageBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                TextField("Notes", text: $viewModel.notes, axis: .vertical)
                    .lineLimit(3...5)
                    .textFieldStyle(.plain)
                    .padding(12)
                    .background(WorkbenchTheme.pageBackground)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding(16)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .foregroundStyle(WorkbenchTheme.ink)

            Button {
                viewModel.saveAndViewRecap()
            } label: {
                Text("Save & View Recap")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(WorkbenchTheme.mint)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
            }

            Button("Keep Fishing") {
                viewModel.keepFishing()
            }
            .font(.system(size: 15, weight: .medium))
            .foregroundStyle(WorkbenchTheme.secondary)
            .frame(maxWidth: .infinity)
        }
    }

    private func reviewStat(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).foregroundStyle(WorkbenchTheme.secondary)
            Spacer()
            Text(value).fontWeight(.semibold).foregroundStyle(WorkbenchTheme.ink)
        }
        .font(.system(size: 15))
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
                viewModel.finishCompleted()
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
