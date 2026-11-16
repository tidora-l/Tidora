import SwiftUI

struct InsightsSecondaryEntries: View {
    let report: InsightsReport

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Explore further")
                .font(.system(size: 20, weight: .bold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)

            NavigationLink {
                InsightsSpotsListView(stats: report.spotStats)
            } label: {
                entryCard(
                    title: "Spots",
                    subtitle: "\(report.spotStats.count) places · trip counts, no-catch rate, CPH",
                    icon: .spot
                )
            }
            .buttonStyle(.plain)

            NavigationLink {
                InsightsSpeciesGridView(stats: report.speciesStats)
            } label: {
                entryCard(
                    title: "Atlas",
                    subtitle: speciesAtlasSubtitle(report.speciesStats),
                    icon: .tropicalFish
                )
            }
            .buttonStyle(.plain)

            NavigationLink {
                InsightsConditionsView(
                    buckets: report.conditionBuckets,
                    coveredTrips: report.weatherCoverageTripCount,
                    totalTrips: report.filteredTripCount
                )
            } label: {
                entryCard(
                    title: "Conditions",
                    subtitle: weatherCoverageLine,
                    icon: .weatherCloud
                )
            }
            .buttonStyle(.plain)
        }
    }

    private var weatherCoverageLine: String {
        guard report.filteredTripCount > 0 else {
            return "Weather snapshots linked to trips"
        }
        return "\(report.weatherCoverageTripCount)/\(report.filteredTripCount) trips have weather · descriptive only"
    }

    private func speciesAtlasSubtitle(_ stats: [InsightsSpeciesStat]) -> String {
        let unlocked = stats.filter(\.isUnlocked).count
        return "\(unlocked)/\(stats.count) unlocked · lit when logged in range"
    }

    private func entryCard(title: String, subtitle: String, icon: WorkbenchAssetIcon) -> some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(WorkbenchTheme.pageBackground)
                    .frame(width: 48, height: 48)
                WorkbenchIcon(icon: icon, size: 22, color: WorkbenchTheme.deepSea)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                Text(subtitle)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .lineLimit(2)
            }

            Spacer(minLength: 0)
            WorkbenchIcon(icon: .chevron, size: 14, color: WorkbenchTheme.secondary)
        }
        .padding(14)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
