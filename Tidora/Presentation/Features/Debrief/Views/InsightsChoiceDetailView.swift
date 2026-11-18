import SwiftUI

struct InsightsChoiceDetailView: View {
    let choice: InsightsChoiceStat
    let trips: [TripSession]
    var weatherSnapshot: (String) -> WeatherSnapshotPayload?
    var onDeleteTrip: ((String) -> Void)? = nil
    @State private var openedTrip: TripSession?
    @State private var visibleTrips: [TripSession]

    init(
        choice: InsightsChoiceStat,
        trips: [TripSession],
        weatherSnapshot: @escaping (String) -> WeatherSnapshotPayload?,
        onDeleteTrip: ((String) -> Void)? = nil
    ) {
        self.choice = choice
        self.trips = trips
        self.weatherSnapshot = weatherSnapshot
        self.onDeleteTrip = onDeleteTrip
        _visibleTrips = State(initialValue: trips)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    contributingTrips
                }
                .padding(16)
            }
            .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
            .navigationTitle(choice.kind == .baits ? "Bait detail" : "Method detail")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $openedTrip) { trip in
                SavedTripDetailView(
                    trip: trip,
                    weatherSnapshot: weatherSnapshot(trip.id),
                    onDelete: {
                        onDeleteTrip?(trip.id)
                        visibleTrips.removeAll { $0.id == trip.id }
                        openedTrip = nil
                    }
                )
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(choice.title)
                .font(.system(size: 28, weight: .bold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)

            Text("In your records")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.mint)

            Text(InsightsFormatting.rate(choice.catchRatePerHour))
                .font(.system(size: 34, weight: .bold, design: .rounded))
                .foregroundStyle(WorkbenchTheme.deepSea)

            Text(
                "\(InsightsFormatting.catchLabel(choice.catchQuantity)) · \(InsightsFormatting.activeHours(choice.effectiveFishingSeconds)) · \(InsightsFormatting.tripLabel(choice.tripCount))"
            )
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(WorkbenchTheme.secondary)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var contributingTrips: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Contributing trips")
                .font(.system(size: 18, weight: .bold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)

            if visibleTrips.isEmpty {
                Text("No linked trips.")
                    .foregroundStyle(WorkbenchTheme.secondary)
            } else {
                ForEach(visibleTrips) { trip in
                    Button {
                        openedTrip = trip
                    } label: {
                        tripRow(trip)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func tripRow(_ trip: TripSession) -> some View {
        let quantity: Int = {
            switch choice.kind {
            case .baits:
                return trip.segments
                    .filter { segmentMatches($0) }
                    .reduce(0) { $0 + TripTimelineCalculator.catchCount(for: $1.id, in: trip) }
            case .methods:
                return trip.resolvedMethodSegments
                    .filter { methodMatches($0) }
                    .reduce(0) {
                        $0 + TripTimelineCalculator.catchCount(forMethodSegment: $1, in: trip)
                    }
            }
        }()

        let seconds: TimeInterval = {
            switch choice.kind {
            case .baits:
                return trip.segments
                    .filter { segmentMatches($0) }
                    .reduce(0) {
                        $0 + TripTimelineCalculator.segmentEffectiveSeconds(segment: $1, pauses: trip.pauses)
                    }
            case .methods:
                return trip.resolvedMethodSegments
                    .filter { methodMatches($0) }
                    .reduce(0) {
                        $0 + TripTimelineCalculator.methodSegmentEffectiveSeconds(segment: $1, pauses: trip.pauses)
                    }
            }
        }()

        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(trip.spot?.name ?? "Unspecified spot")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                Text(InsightsFormatting.tripDateTime(trip.startedAt))
                    .font(.system(size: 12))
                    .foregroundStyle(WorkbenchTheme.secondary)
                Text("\(InsightsFormatting.catchLabel(quantity)) · \(InsightsFormatting.activeHours(seconds))")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.deepSea)
            }
            Spacer()
            WorkbenchIcon(icon: .chevron, size: 14, color: WorkbenchTheme.secondary)
        }
        .padding(14)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func segmentMatches(_ segment: LureSegment) -> Bool {
        if choice.isNotRecorded {
            return segment.lure.isUnrecorded || choice.id.hasSuffix(LureRef.notRecorded.id)
        }
        return choice.id == "bait.\(segment.lure.id)"
    }

    private func methodMatches(_ segment: MethodSegment) -> Bool {
        let trimmed = segment.methodName.trimmingCharacters(in: .whitespacesAndNewlines)
        if choice.isNotRecorded {
            return trimmed.isEmpty
        }
        return choice.id == "method.\(trimmed.lowercased())"
    }
}
