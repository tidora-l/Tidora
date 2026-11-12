import SwiftUI

struct TripRecapView: View {
    let trip: TripSession
    var weatherSnapshot: WeatherSnapshotPayload?
    @Environment(\.dismiss) private var dismiss

    private var recap: TripRecap {
        TripTimelineCalculator.makeRecap(trip: trip)
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Overview") {
                    LabeledContent("Spot", value: trip.spot?.name ?? "Not set")
                    LabeledContent("Total span", value: DurationText.format(recap.totalSpanSeconds))
                    LabeledContent("Effective fishing", value: DurationText.format(recap.effectiveFishingSeconds))
                    LabeledContent("Catches", value: "\(recap.catchCount)")
                    LabeledContent("Catch rate", value: DurationText.rate(recap.catchesPerHour))
                }

                if let weatherSnapshot, weatherSnapshot.confirmedData != .empty || weatherSnapshot.fetchStatus != .skipped {
                    WeatherSnapshotRecapSection(snapshot: weatherSnapshot)
                }

                Section("Lure Effectiveness") {
                    if recap.lureStats.isEmpty {
                        Text("No lure segments")
                    } else {
                        ForEach(recap.lureStats) { stat in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(stat.lure.name).font(.headline)
                                Text("\(DurationText.format(stat.effectiveSeconds)) · \(stat.catchCount) catch(es) · \(DurationText.rate(stat.catchesPerHour))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("Timeline") {
                    ForEach(Array(recap.timelineNotes.enumerated()), id: \.offset) { _, note in
                        Text(note)
                    }
                    if trip.hasUnknownLureTiming {
                        Text("Some lure timing is unknown for this past trip.")
                            .foregroundStyle(.orange)
                    }
                }

                if trip.notes != nil || trip.tideNote != nil {
                    Section("Notes") {
                        if let tideNote = trip.tideNote { Text("Tide: \(tideNote)") }
                        if let notes = trip.notes { Text(notes) }
                    }
                }
            }
            .navigationTitle("Trip Recap")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
