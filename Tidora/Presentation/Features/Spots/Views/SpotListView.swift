import SwiftUI

struct SpotListView: View {
    @Bindable var viewModel: SpotsViewModel
    var onOpenTrip: (TripSession) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)

            Group {
                if viewModel.completedTrips.isEmpty {
                    ScrollView {
                        ContentUnavailableView(
                            "No trip logs yet",
                            systemImage: "map",
                            description: Text("Finish a trip in Workbench and it will appear here and on the map.")
                        )
                        .padding(.top, 80)
                    }
                    .refreshable { await viewModel.refreshFromPull() }
                } else {
                    ScrollView {
                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(viewModel.completedTrips) { trip in
                                Button {
                                    onOpenTrip(trip)
                                } label: {
                                    SpotTripGridCard(trip: trip)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 24)
                    }
                    .refreshable { await viewModel.refreshFromPull() }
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
}

private struct SpotTripGridCard: View {
    let trip: TripSession

    private var recap: TripRecap {
        TripTimelineCalculator.makeRecap(trip: trip)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            thumbnail
                .frame(maxWidth: .infinity)
                .frame(height: 118)
                .clipped()

            VStack(alignment: .leading, spacing: 4) {
                Text(trip.spot?.name ?? "Unspecified spot")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .lineLimit(1)

                Text(dateLine(trip.startedAt))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .lineLimit(1)

                Text(statsLine)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(
                        trip.catches.isEmpty
                            ? WorkbenchTheme.secondary
                            : WorkbenchTheme.deepSea
                    )
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .shadow(color: .black.opacity(0.06), radius: 10, y: 3)
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    @ViewBuilder
    private var thumbnail: some View {
        GeometryReader { proxy in
            ZStack {
                LinearGradient(
                    colors: [
                        WorkbenchTheme.deepSea.opacity(0.08),
                        WorkbenchTheme.mint.opacity(0.18),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                if trip.catches.isEmpty {
                    VStack(spacing: 8) {
                        WorkbenchIcon(icon: .bucket, size: 40, color: WorkbenchTheme.deepSea.opacity(0.35))
                        Text("Skunked")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }
                } else if let firstCatch = trip.catches.sorted(by: { $0.caughtAt < $1.caughtAt }).first {
                    coverImage(for: firstCatch, size: proxy.size)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    @ViewBuilder
    private func coverImage(for entry: CatchEntry, size: CGSize) -> some View {
        if entry.hasRealPhoto {
            CatchPhotoImage(
                fileName: entry.photoFileName,
                photoURL: entry.photoURL,
                assetName: entry.photoAssetName,
                contentMode: .fill
            )
            .frame(width: size.width, height: size.height)
            .clipped()
        } else {
            SpeciesIllustrationView(
                assetName: FishSpeciesCatalog.illustrationAssetName(for: entry),
                size: min(size.width, size.height) * 0.72
            )
        }
    }

    private var statsLine: String {
        let active = DurationText.format(recap.effectiveFishingSeconds)
        if recap.catchCount == 0 {
            return "\(active) · Skunked"
        }
        let label = recap.catchCount == 1 ? "1 catch" : "\(recap.catchCount) catches"
        return "\(active) · \(label)"
    }

    private func dateLine(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d · h:mm a"
        return formatter.string(from: date)
    }
}
