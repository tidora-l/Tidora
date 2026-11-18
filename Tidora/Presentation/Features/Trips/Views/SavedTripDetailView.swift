import SwiftUI

struct SavedTripDetailView: View {
    let trip: TripSession
    var weatherSnapshot: WeatherSnapshotPayload?
    var onDelete: (() -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var metricDetailKind: ReviewMetricDetailKind?
    @State private var showMoreWeatherDetails = false
    @State private var showDeleteConfirm = false

    private var recap: TripRecap {
        TripTimelineCalculator.makeRecap(trip: trip)
    }

    private var measurementSystem: MeasurementSystemPreference {
        MeasurementSystemPreference.resolved(from: UserDefaultsPreferencesStore())
    }

    private var timelineEvents: [TimelineEventItem] {
        WorkbenchViewModel.buildTimeline(from: trip)
    }

    var body: some View {
        NavigationStack {
            ZStack {
                WorkbenchTheme.pageBackground.ignoresSafeArea()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 18) {
                        header
                        metricsGrid
                        ReviewBaitUsageCard(trip: trip) { lure in
                            baitDisplayName(lure)
                        }
                        weatherBoard
                        notesCard
                        timelineCard
                        if onDelete != nil {
                            deleteRecordSection
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    .padding(.bottom, 28)
                }

                if let kind = metricDetailKind {
                    ReviewMetricDetailOverlay(
                        kind: kind,
                        trip: trip,
                        onClose: {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                                metricDetailKind = nil
                            }
                        }
                    )
                    .zIndex(40)
                    .transition(.opacity)
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .confirmationDialog(
                "Delete this trip record?",
                isPresented: $showDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button("Delete Record", role: .destructive) {
                    onDelete?()
                    dismiss()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This removes the trip from this iPhone and from your Tidora cloud account if signed in. This cannot be undone.")
            }
        }
    }

    private var deleteRecordSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                showDeleteConfirm = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "trash.fill")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Delete Record")
                        .font(.system(size: 16, weight: .semibold))
                    Spacer(minLength: 0)
                }
                .foregroundStyle(Color.red.opacity(0.92))
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.red.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            .buttonStyle(.plain)

            Text("Permanently remove this trip and its catch photos from your journal.")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(WorkbenchTheme.secondary)
                .padding(.horizontal, 4)
        }
        .padding(.top, 8)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("TRIP")
                .font(.system(size: 11, weight: .bold))
                .tracking(1.2)
                .foregroundStyle(WorkbenchTheme.mint)

            Text(trip.spot?.name ?? "Unspecified spot")
                .font(.system(size: 28, weight: .bold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)

            HStack(spacing: 8) {
                metaPill(
                    icon: .reviewTimer,
                    text: tripTimeRangeText(start: trip.startedAt, end: trip.endedAt ?? trip.startedAt)
                )
                metaPill(icon: .method, text: trip.methodName)
            }
        }
    }

    private var metricsGrid: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
            spacing: 10
        ) {
            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    metricDetailKind = .catches
                }
            } label: {
                metricTile(icon: .reviewFish, title: "Catches", value: "\(recap.catchCount)")
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    metricDetailKind = .active
                }
            } label: {
                metricTile(
                    icon: .reviewTimer,
                    title: "Active",
                    value: DurationText.format(recap.effectiveFishingSeconds)
                )
            }
            .buttonStyle(.plain)

            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    metricDetailKind = .paused
                }
            } label: {
                metricTile(
                    icon: .reviewPause,
                    title: "Paused",
                    value: DurationText.format(max(0, recap.totalSpanSeconds - recap.effectiveFishingSeconds))
                )
            }
            .buttonStyle(.plain)

            metricTile(
                icon: .reviewSpan,
                title: "Total Span",
                value: DurationText.format(recap.totalSpanSeconds)
            )
        }
    }

    @ViewBuilder
    private var weatherBoard: some View {
        if let snapshot = weatherSnapshot,
           snapshot.confirmedData != .empty || snapshot.provider != .none {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Weather Conditions")
                            .font(.system(size: 17, weight: .semibold, design: .serif))
                            .foregroundStyle(WorkbenchTheme.ink)
                        Text("End-of-trip snapshot")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }
                    Spacer()
                    Text(snapshot.dataOriginLabel)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(WorkbenchTheme.mint.opacity(0.25))
                        .clipShape(Capsule())
                }

                weatherHero(snapshot)

                HStack(spacing: 8) {
                    metaPill(
                        icon: .mapPin,
                        text: snapshot.locationName ?? trip.spot?.name ?? "Unspecified",
                        onSurface: true
                    )
                    if let weatherDate = snapshot.weatherDate {
                        metaPill(
                            icon: .reviewTimer,
                            text: formatWeatherDate(weatherDate),
                            onSurface: true
                        )
                    }
                }

                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                    spacing: 10
                ) {
                    weatherMetric(
                        icon: .weatherHumidity,
                        title: "Humidity",
                        value: humidityText(snapshot.confirmedData.humidity)
                    )
                    weatherMetric(
                        icon: .weatherWind,
                        title: "Wind",
                        value: WeatherUnitConverter.windDisplay(
                            mps: snapshot.confirmedData.windSpeedMps,
                            system: measurementSystem
                        ) ?? "—"
                    )
                    weatherMetric(
                        icon: .weatherCompass,
                        title: "Wind Dir.",
                        value: WeatherUnitConverter.windDirectionLabel(
                            degrees: snapshot.confirmedData.windDirectionDegrees
                        ) ?? "—"
                    )
                    weatherMetric(
                        icon: .weatherGauge,
                        title: "Pressure",
                        value: WeatherUnitConverter.pressureDisplay(
                            hPa: snapshot.confirmedData.airPressureHPa
                        ) ?? "—"
                    )
                }

                if hasMoreWeatherDetails(snapshot) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            showMoreWeatherDetails.toggle()
                        }
                    } label: {
                        HStack(spacing: 8) {
                            Text(showMoreWeatherDetails ? "Hide More Details" : "More Details")
                                .font(.system(size: 13, weight: .semibold))
                            Spacer()
                            Image(systemName: showMoreWeatherDetails ? "chevron.up" : "chevron.down")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundStyle(WorkbenchTheme.deepSea)
                    }
                    .buttonStyle(.plain)

                    if showMoreWeatherDetails {
                        LazyVGrid(
                            columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)],
                            spacing: 10
                        ) {
                            weatherMetric(
                                icon: .weatherWind,
                                title: "Gust",
                                value: WeatherUnitConverter.windDisplay(
                                    mps: snapshot.confirmedData.windGustMps,
                                    system: measurementSystem
                                ) ?? "—"
                            )
                            weatherMetric(
                                icon: .weatherCloud,
                                title: "Cloud",
                                value: humidityText(snapshot.confirmedData.cloudCover)
                            )
                            weatherMetric(
                                icon: .weatherGauge,
                                title: "Trend",
                                value: snapshot.confirmedData.pressureTrend ?? "—"
                            )
                            weatherMetric(
                                icon: .weatherThermometer,
                                title: "Feels Like",
                                value: WeatherUnitConverter.temperatureDisplay(
                                    celsius: snapshot.confirmedData.apparentTemperatureC,
                                    system: measurementSystem
                                ) ?? "—"
                            )
                            weatherMetric(
                                icon: .weatherRain,
                                title: "Precip",
                                value: WeatherUnitConverter.precipitationDisplay(
                                    mmh: snapshot.confirmedData.precipitationIntensityMmh,
                                    system: measurementSystem
                                ) ?? "—"
                            )
                            .gridCellColumns(2)
                        }
                    }
                }
            }
            .padding(16)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: .black.opacity(0.04), radius: 12, y: 4)
        }
    }

    private var notesCard: some View {
        let weatherNote = trip.weatherNote?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let tide = trip.tideNote?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let notes = trip.notes?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                WorkbenchIcon(icon: .weatherNotes, size: 16, color: WorkbenchTheme.deepSea)
                Text("Notes")
                    .font(.system(size: 16, weight: .semibold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
            }

            if !weatherNote.isEmpty {
                labeledNote(title: "Weather note", body: weatherNote)
            }

            HStack(alignment: .top, spacing: 10) {
                WorkbenchIcon(icon: .weatherTide, size: 16, color: WorkbenchTheme.deepSea)
                    .padding(.top, 2)
                Text(tide.isEmpty ? "No tide note" : tide)
                    .font(.system(size: 15))
                    .foregroundStyle(tide.isEmpty ? WorkbenchTheme.secondary : WorkbenchTheme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(12)
            .background(WorkbenchTheme.pageBackground)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            Text(notes.isEmpty ? "No trip notes" : notes)
                .font(.system(size: 15))
                .foregroundStyle(notes.isEmpty ? WorkbenchTheme.secondary : WorkbenchTheme.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(WorkbenchTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            let baitNotes = trip.segments.compactMap { segment -> (String, String)? in
                let note = segment.note?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                guard !note.isEmpty else { return nil }
                return (baitDisplayName(segment.lure), note)
            }
            if !baitNotes.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Bait notes")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(WorkbenchTheme.secondary)
                    ForEach(Array(baitNotes.enumerated()), id: \.offset) { _, item in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.0)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(WorkbenchTheme.ink)
                            Text(item.1)
                                .font(.system(size: 14))
                                .foregroundStyle(WorkbenchTheme.secondary)
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(WorkbenchTheme.pageBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.03), radius: 8, y: 2)
    }

    private var timelineCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Trip Timeline")
                .font(.system(size: 17, weight: .semibold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)

            if timelineEvents.isEmpty {
                Text("No timeline events for this trip.")
                    .font(.system(size: 14))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .padding(.vertical, 4)
            } else {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(timelineEvents.enumerated()), id: \.element.id) { index, event in
                        timelineRow(event, isLast: index == timelineEvents.count - 1)
                    }
                }
                .padding(14)
                .background(WorkbenchTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func timelineRow(_ event: TimelineEventItem, isLast: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Image(systemName: timelineIcon(event.kind))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.deepSea)
                    .frame(width: 24, height: 24)
                    .background(WorkbenchTheme.mint.opacity(0.2))
                    .clipShape(Circle())
                if !isLast {
                    Rectangle()
                        .fill(WorkbenchTheme.hairline)
                        .frame(width: 1, height: 28)
                }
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
            Spacer(minLength: 0)
        }
        .padding(.bottom, isLast ? 0 : 6)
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

    private func weatherHero(_ snapshot: WeatherSnapshotPayload) -> some View {
        let condition = snapshot.confirmedData.condition?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let temperature = WeatherUnitConverter.temperatureDisplay(
            celsius: snapshot.confirmedData.airTemperatureC,
            system: measurementSystem
        ) ?? "—"

        return HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [WorkbenchTheme.mint.opacity(0.35), WorkbenchTheme.pageBackground],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 72, height: 72)
                WorkbenchIcon(
                    icon: WeatherConditionVisual.icon(for: condition),
                    size: 34,
                    color: WorkbenchTheme.deepSea
                )
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(condition.isEmpty ? "No condition" : condition)
                    .font(.system(size: 20, weight: .bold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .lineLimit(1)

                Text(temperature)
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                    .foregroundStyle(WorkbenchTheme.ink)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func weatherMetric(icon: WorkbenchAssetIcon, title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                WorkbenchIcon(icon: icon, size: 13, color: WorkbenchTheme.deepSea)
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }
            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(WorkbenchTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func metricTile(icon: WorkbenchAssetIcon, title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(WorkbenchTheme.mint.opacity(0.22))
                    .frame(width: 36, height: 36)
                WorkbenchIcon(icon: icon, size: 18, color: WorkbenchTheme.deepSea)
            }
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.secondary)
            Text(value)
                .font(.system(size: 20, weight: .bold, design: .rounded))
                .foregroundStyle(WorkbenchTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func metaPill(
        icon: WorkbenchAssetIcon,
        text: String,
        onSurface: Bool = false
    ) -> some View {
        HStack(spacing: 6) {
            WorkbenchIcon(icon: icon, size: 12, color: WorkbenchTheme.deepSea)
            Text(text)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(WorkbenchTheme.ink)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(onSurface ? WorkbenchTheme.pageBackground : WorkbenchTheme.surface)
        .clipShape(Capsule())
    }

    private func labeledNote(title: String, body: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(WorkbenchTheme.secondary)
            Text(body)
                .font(.system(size: 15))
                .foregroundStyle(WorkbenchTheme.ink)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func baitDisplayName(_ lure: LureRef) -> String {
        if let category = lure.category {
            return category.title
        }
        return lure.name
    }

    private func hasMoreWeatherDetails(_ snapshot: WeatherSnapshotPayload) -> Bool {
        snapshot.confirmedData.windGustMps != nil
            || snapshot.confirmedData.cloudCover != nil
            || snapshot.confirmedData.pressureTrend != nil
            || snapshot.confirmedData.apparentTemperatureC != nil
            || snapshot.confirmedData.precipitationIntensityMmh != nil
    }

    private func humidityText(_ value: Double?) -> String {
        guard let value else { return "—" }
        return "\(Int((value * 100).rounded()))%"
    }

    private func tripTimeRangeText(start: Date, end: Date) -> String {
        "\(timeString(start)) – \(timeString(end))"
    }

    private func timeString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    private func formatWeatherDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d · h:mm a"
        return formatter.string(from: date)
    }
}
