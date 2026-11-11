import SwiftUI

struct DebriefView: View {
    var viewModel: DebriefViewModel

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Insights")
                .onAppear { viewModel.onAppear() }
                .refreshable { viewModel.refresh() }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .idle, .loading:
            ProgressView("Loading insights...")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .empty:
            PhasePlaceholderView(
                title: "No insights yet",
                message: "Complete a trip to build catch rate and lure stats.",
                onRetry: viewModel.refresh
            )
        case .failed(let message):
            PhasePlaceholderView(
                title: "Unable to load insights",
                message: message,
                onRetry: viewModel.refresh
            )
        case .ready(let summary), .refreshing(let summary):
            List {
                Section("Overview") {
                    LabeledContent("Trips", value: "\(summary.tripCount)")
                    LabeledContent("Blank trips", value: "\(summary.blankTripCount)")
                    LabeledContent("Blank rate", value: String(format: "%.0f%%", summary.blankRate * 100))
                    LabeledContent("Total catches", value: "\(summary.totalCatches)")
                }

                Section("Lure Stats") {
                    if summary.topLures.isEmpty {
                        Text("No recorded lure data yet.")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(summary.topLures) { lure in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(lure.lure.name).font(.headline)
                                Text("\(DurationText.format(lure.effectiveSeconds)) · \(lure.catchCount) catch(es) · \(DurationText.rate(lure.catchesPerHour))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
    }
}
