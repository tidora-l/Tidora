import SwiftUI

struct InsightsSpotsListView: View {
    let stats: [InsightsSpotStat]

    var body: some View {
        Group {
            if stats.isEmpty {
                ContentUnavailableView(
                    "No spots yet",
                    systemImage: "mappin.and.ellipse",
                    description: Text("Complete trips with a location to build spot stats.")
                )
            } else {
                List(stats) { spot in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(spot.name)
                            .font(.system(size: 16, weight: .semibold))
                        Text(
                            "\(InsightsFormatting.tripLabel(spot.tripCount)) · no-catch \(InsightsFormatting.percent(spot.noCatchRate)) · \(InsightsFormatting.rate(spot.catchRatePerHour))"
                        )
                        .font(.system(size: 13))
                        .foregroundStyle(WorkbenchTheme.secondary)
                        Text(
                            "\(InsightsFormatting.catchLabel(spot.catchQuantity)) · \(InsightsFormatting.activeHours(spot.effectiveFishingSeconds))"
                        )
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                    }
                    .padding(.vertical, 4)
                }
                .scrollContentBackground(.hidden)
            }
        }
        .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
        .navigationTitle("Spots")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(WorkbenchTheme.pageBackground, for: .navigationBar)
    }
}

struct InsightsSpeciesGridView: View {
    let stats: [InsightsSpeciesStat]

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
    ]

    private var unlockedCount: Int {
        stats.filter(\.isUnlocked).count
    }

    private var grouped: [(group: FishHabitatGroup, items: [InsightsSpeciesStat])] {
        FishHabitatGroup.allCases.compactMap { group in
            let items = stats.filter { $0.group == group }
            guard !items.isEmpty else { return nil }
            return (group, items)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("\(unlockedCount)/\(stats.count) unlocked in this range")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .padding(.horizontal, 16)

                ForEach(grouped, id: \.group.id) { section in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(section.group.title)
                            .font(.system(size: 16, weight: .bold, design: .serif))
                            .foregroundStyle(WorkbenchTheme.ink)
                            .padding(.horizontal, 16)

                        LazyVGrid(columns: columns, spacing: 12) {
                            ForEach(section.items) { species in
                                if species.isUnlocked {
                                    NavigationLink {
                                        InsightsSpeciesDetailView(stat: species)
                                    } label: {
                                        speciesCard(species)
                                    }
                                    .buttonStyle(.plain)
                                } else {
                                    speciesCard(species)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }
            .padding(.top, 12)
            .padding(.bottom, 28)
        }
        .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
        .navigationTitle("Atlas")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(WorkbenchTheme.pageBackground, for: .navigationBar)
    }

    private func speciesCard(_ species: InsightsSpeciesStat) -> some View {
        let lit = species.isUnlocked
        return VStack(spacing: 8) {
            ZStack {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(
                        lit
                            ? LinearGradient(
                                colors: [
                                    WorkbenchTheme.deepSea.opacity(0.06),
                                    WorkbenchTheme.mint.opacity(0.18),
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                            : LinearGradient(
                                colors: [
                                    WorkbenchTheme.pageBackground,
                                    WorkbenchTheme.pageBackground,
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                    )
                    .frame(height: 88)
                    .overlay {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(
                                lit ? WorkbenchTheme.mint.opacity(0.45) : WorkbenchTheme.hairline,
                                lineWidth: lit ? 1.4 : 1
                            )
                    }

                SpeciesIllustrationView(assetName: species.assetName, size: 64)
                    .saturation(lit ? 1 : 0)
                    .opacity(lit ? 1 : 0.28)
                    .brightness(lit ? 0 : -0.05)
            }

            VStack(spacing: 2) {
                Text(species.name)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(lit ? WorkbenchTheme.ink : WorkbenchTheme.secondary.opacity(0.7))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity, minHeight: 28, alignment: .top)

                Text(lit ? InsightsFormatting.catchLabel(species.catchQuantity) : "Locked")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(lit ? WorkbenchTheme.deepSea : WorkbenchTheme.secondary.opacity(0.55))
            }
            .padding(.horizontal, 4)
            .padding(.bottom, 8)
        }
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: lit ? WorkbenchTheme.mint.opacity(0.12) : .clear, radius: 8, y: 2)
    }
}

struct InsightsSpeciesDetailView: View {
    let stat: InsightsSpeciesStat

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 16) {
                    SpeciesIllustrationView(assetName: stat.assetName, size: 96)
                    VStack(alignment: .leading, spacing: 6) {
                        Text(stat.name)
                            .font(.system(size: 24, weight: .bold, design: .serif))
                        Text("\(InsightsFormatting.catchLabel(stat.catchQuantity)) · \(InsightsFormatting.tripLabel(stat.tripCount))")
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }
                }

                metricBlock("Logged events", "\(stat.eventCount)")
                metricBlock(
                    "Length",
                    measureLine(values: stat.lengthsCm, unit: "cm")
                )
                metricBlock(
                    "Weight",
                    measureLine(values: stat.weightsKg, unit: "kg")
                )
            }
            .padding(16)
        }
        .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
        .navigationTitle("Atlas")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(WorkbenchTheme.pageBackground, for: .navigationBar)
    }

    private func metricBlock(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(WorkbenchTheme.secondary)
            Text(value)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.ink)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func measureLine(values: [Double], unit: String) -> String {
        guard !values.isEmpty else { return "—" }
        let minV = values.min() ?? 0
        let maxV = values.max() ?? 0
        if abs(minV - maxV) < 0.01 {
            return String(format: "%.1f %@", minV, unit)
        }
        return String(format: "%.1f–%.1f %@", minV, maxV, unit)
    }
}

struct InsightsConditionsView: View {
    let buckets: [InsightsConditionBucket]
    let coveredTrips: Int
    let totalTrips: Int

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Descriptive only — each weather snapshot is a point-in-time sample, usually near trip end, not an average across the session.")
                    .font(.system(size: 13))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .padding(14)
                    .background(WorkbenchTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                Text("Coverage \(coveredTrips)/\(totalTrips) trips")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.deepSea)

                ForEach(buckets) { bucket in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(bucket.title)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.ink)
                        Text(bucket.subtitle)
                            .font(.system(size: 12))
                            .foregroundStyle(WorkbenchTheme.secondary)
                        Text(
                            "\(InsightsFormatting.tripLabel(bucket.tripCount)) · \(InsightsFormatting.catchLabel(bucket.catchQuantity)) · \(InsightsFormatting.rate(bucket.catchRatePerHour))"
                        )
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                        Text(InsightsFormatting.activeHours(bucket.effectiveFishingSeconds))
                            .font(.system(size: 12))
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(WorkbenchTheme.surface)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
            }
            .padding(16)
        }
        .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
        .navigationTitle("Conditions")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.visible, for: .navigationBar)
        .toolbarBackground(WorkbenchTheme.pageBackground, for: .navigationBar)
    }
}
