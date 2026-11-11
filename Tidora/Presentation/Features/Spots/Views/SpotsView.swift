import SwiftUI

struct SpotsView: View {
    var viewModel: SpotsViewModel

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Spots")
                .onAppear { viewModel.onAppear() }
                .refreshable { viewModel.refresh() }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .idle, .loading:
            ProgressView("Loading spots...")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .empty:
            PhasePlaceholderView(
                title: "No spots saved",
                message: "Spots you use in trips will appear here.",
                onRetry: viewModel.refresh
            )
        case .failed(let message):
            PhasePlaceholderView(
                title: "Unable to load spots",
                message: message,
                onRetry: viewModel.refresh
            )
        case .ready(let spots), .refreshing(let spots):
            List(spots) { spot in
                VStack(alignment: .leading, spacing: 4) {
                    Text(spot.name)
                        .font(.headline)
                    Text("\(spot.waterType) · \(spot.region)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("\(viewModel.tripCounts[spot.id, default: 0]) trip(s)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    if let note = spot.note {
                        Text(note)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }
            .listStyle(.plain)
        }
    }
}
