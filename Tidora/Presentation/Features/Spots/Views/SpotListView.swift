import SwiftUI

struct SpotListView: View {
    @Bindable var viewModel: SpotsViewModel
    var onOpenTrip: (TripSession) -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)

            Group {
                if viewModel.completedTrips.isEmpty {
                    ContentUnavailableView(
                        "No trip logs yet",
                        systemImage: "map",
                        description: Text("Finish a trip in Workbench and it will appear here and on the map.")
                    )
                } else {
                    List {
                        ForEach(viewModel.completedTrips) { trip in
                            Button {
                                if trip.spot?.hasCoordinate == true {
                                    withAnimation(.easeInOut(duration: 0.32)) {
                                        viewModel.selectTrip(trip)
                                    }
                                } else {
                                    onOpenTrip(trip)
                                }
                            } label: {
                                tripRow(trip)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .background(WorkbenchTheme.pageBackground)
                }
            }
        }
        .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.32)) {
                    viewModel.showMap()
                }
            } label: {
                Image(systemName: "chevron.backward")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back to map")

            Text("Trip Logs")
                .font(.system(size: 28, weight: .bold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)

            Spacer(minLength: 0)
        }
    }

    private func tripRow(_ trip: TripSession) -> some View {
        let recap = TripTimelineCalculator.makeRecap(trip: trip)
        return HStack(spacing: 12) {
            SpotMapMarker(
                isSelected: false,
                hasTrips: true,
                title: nil
            )
            .scaleEffect(0.78)
            .frame(width: 36, height: 42)
            .opacity(trip.spot?.hasCoordinate == true ? 1 : 0.45)

            VStack(alignment: .leading, spacing: 3) {
                Text(trip.spot?.name ?? "Unspecified spot")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                Text(dateLine(trip.startedAt))
                    .font(.system(size: 13))
                    .foregroundStyle(WorkbenchTheme.secondary)
                Text("\(DurationText.format(recap.effectiveFishingSeconds)) active · \(recap.catchCount) catches")
                    .font(.system(size: 12))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }
            Spacer()
            WorkbenchIcon(icon: .chevron, size: 14, color: WorkbenchTheme.secondary)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private func dateLine(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d · h:mm a"
        return formatter.string(from: date)
    }
}
