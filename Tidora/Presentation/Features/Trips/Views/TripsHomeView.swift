import SwiftUI

struct TripsHomeView: View {
    var viewModel: TripsHomeViewModel
    let makePastTripViewModel: () -> PastTripViewModel

    @State private var showPastTrip = false
    @State private var recapTrip: TripSession?

    var body: some View {
        NavigationStack {
            List {
                if let active = viewModel.activeTrip, active.isLive || active.needsCompletion {
                    Section("In Progress") {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(active.spot?.name ?? "Spot not set")
                                .font(.headline)
                            Text(active.status == .paused ? "Paused — continue in Fishing tab" : "Active — continue in Fishing tab")
                                .font(.subheadline)
                                .foregroundStyle(active.status == .paused ? .orange : .green)
                            Text("\(active.catches.count) catches · \(active.methodName)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section {
                    Button("Add Past Trip") { showPastTrip = true }
                }

                Section("History") {
                    if viewModel.completedTrips.isEmpty {
                        Text("No trips yet. Start from the Fishing tab or add a past trip.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(viewModel.completedTrips) { trip in
                            Button {
                                recapTrip = trip
                            } label: {
                                historyRow(trip)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Trips")
            .onAppear { viewModel.refresh() }
            .sheet(isPresented: $showPastTrip, onDismiss: viewModel.refresh) {
                PastTripView(viewModel: makePastTripViewModel()) {
                    showPastTrip = false
                    viewModel.refresh()
                }
            }
            .sheet(item: $recapTrip) { trip in
                TripRecapView(trip: trip)
            }
        }
    }

    private func historyRow(_ trip: TripSession) -> some View {
        let recap = TripTimelineCalculator.makeRecap(trip: trip)
        return HStack(spacing: 12) {
            PaperPlaceholderImage()
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 4) {
                Text(trip.spot?.name ?? "Unspecified spot")
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text("\(recap.catchCount) catches · \(DurationText.format(recap.effectiveFishingSeconds)) effective")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                if trip.hasUnknownLureTiming {
                    Text("Lure timing unknown")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
        }
        .padding(.vertical, 2)
    }
}
