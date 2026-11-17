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
        .tidoraSubpage("Spots", eyebrow: "INSIGHTS")
    }
}

enum AtlasSpeciesDetailStyle {
    /// Insights explore: unlocked species open the stats detail page.
    case insightsStats
    /// Personal atlas: push the field-guide card page (no modal popup).
    case fieldGuideCard
}

struct InsightsSpeciesGridView: View {
    let stats: [InsightsSpeciesStat]
    var atlasDetailStyle: AtlasSpeciesDetailStyle = .insightsStats
    var showsNavigationChrome: Bool = true
    var onAtlasCardTap: ((InsightsSpeciesStat) -> Void)? = nil

    private let columns = [
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
        GridItem(.flexible(), spacing: 10),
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
            VStack(alignment: .leading, spacing: 20) {
                atlasProgressHeader

                ForEach(grouped, id: \.group.id) { section in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(section.group.title.uppercased())
                                .font(.system(size: 11, weight: .bold))
                                .tracking(1.1)
                                .foregroundStyle(WorkbenchTheme.secondary)
                            Rectangle()
                                .fill(WorkbenchTheme.hairline)
                                .frame(height: 1)
                            Text("\(section.items.filter(\.isUnlocked).count)/\(section.items.count)")
                                .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                .foregroundStyle(WorkbenchTheme.deepSea)
                        }
                        .padding(.horizontal, 16)

                        LazyVGrid(columns: columns, spacing: 10) {
                            ForEach(section.items) { species in
                                speciesDestination(species)
                            }
                        }
                        .padding(.horizontal, 14)
                    }
                }
            }
            .padding(.top, 10)
            .padding(.bottom, 28)
        }
        .background(WorkbenchTheme.pageBackground.ignoresSafeArea())
        .modifier(AtlasNavigationChromeModifier(enabled: showsNavigationChrome))
    }

    private var atlasProgressHeader: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text("COLLECTION")
                    .font(.system(size: 10, weight: .bold))
                    .tracking(1.2)
                    .foregroundStyle(WorkbenchTheme.secondary)
                Text("\(unlockedCount) of \(stats.count) unlocked")
                    .font(.system(size: 15, weight: .semibold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
            }
            Spacer(minLength: 0)
            Text(String(format: "%02d%%", progressPercent))
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(WorkbenchTheme.deepSea)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(WorkbenchTheme.mint.opacity(0.22))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 14)
    }

    private var progressPercent: Int {
        guard stats.count > 0 else { return 0 }
        return Int((Double(unlockedCount) / Double(stats.count) * 100).rounded())
    }

    @ViewBuilder
    private func speciesDestination(_ species: InsightsSpeciesStat) -> some View {
        if let onAtlasCardTap {
            Button {
                onAtlasCardTap(species)
            } label: {
                AtlasSpeciesGridCard(stat: species)
            }
            .buttonStyle(.plain)
        } else {
            switch atlasDetailStyle {
            case .fieldGuideCard:
                NavigationLink {
                    FishAtlasSpeciesDetailPage(stat: species)
                } label: {
                    AtlasSpeciesGridCard(stat: species)
                }
                .buttonStyle(.plain)
            case .insightsStats:
                if species.isUnlocked {
                    NavigationLink {
                        InsightsSpeciesDetailView(stat: species)
                    } label: {
                        AtlasSpeciesGridCard(stat: species)
                    }
                    .buttonStyle(.plain)
                } else {
                    AtlasSpeciesGridCard(stat: species)
                }
            }
        }
    }
}

/// Three-column field-guide tile for atlas lists.
private struct AtlasSpeciesGridCard: View {
    let stat: InsightsSpeciesStat

    private enum Palette {
        static let plate = Color(red: 252 / 255, green: 251 / 255, blue: 245 / 255)
        static let well = Color(red: 244 / 255, green: 246 / 255, blue: 241 / 255)
        static let border = Color(red: 214 / 255, green: 218 / 255, blue: 208 / 255)
        static let ink = Color(red: 37 / 255, green: 70 / 255, blue: 62 / 255)
        static let muted = Color(red: 112 / 255, green: 126 / 255, blue: 119 / 255)
        static let accent = Color(red: 157 / 255, green: 92 / 255, blue: 70 / 255)
        static let corner = Color(red: 48 / 255, green: 74 / 255, blue: 66 / 255)
    }

    private var lit: Bool { stat.isUnlocked }

    var body: some View {
        VStack(spacing: 0) {
            specimenWell
            footer
        }
        .background(Palette.plate)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(
                    lit ? Palette.border : Palette.border.opacity(0.7),
                    lineWidth: 1
                )
        }
        .shadow(
            color: lit ? Palette.corner.opacity(0.08) : .clear,
            radius: 8,
            y: 3
        )
        .opacity(lit ? 1 : 0.92)
    }

    private var specimenWell: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Palette.well)

            SpeciesIllustrationView(assetName: stat.assetName, size: 58)
                .saturation(lit ? 1 : 0)
                .opacity(lit ? 1 : 0.32)
                .brightness(lit ? 0 : -0.04)
                .padding(8)

            specimenCorners
                .padding(6)

            VStack {
                HStack {
                    catalogBadge
                    Spacer(minLength: 0)
                }
                Spacer(minLength: 0)
            }
            .padding(7)
        }
        .aspectRatio(1.02, contentMode: .fit)
        .padding(.horizontal, 7)
        .padding(.top, 7)
    }

    private var footer: some View {
        HStack(alignment: .bottom, spacing: 6) {
            VStack(spacing: 2) {
                Text(stat.name)
                    .font(.system(size: 11, weight: .semibold, design: .serif))
                    .foregroundStyle(lit ? Palette.ink : Palette.muted.opacity(0.8))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 28, alignment: .topLeading)

                Text(subtitleText)
                    .font(.system(size: 9, weight: .medium, design: .monospaced))
                    .foregroundStyle(lit ? Palette.accent : Palette.muted.opacity(0.65))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            statusBadge
                .padding(.bottom, 1)
        }
        .padding(.horizontal, 8)
        .padding(.top, 8)
        .padding(.bottom, 9)
    }

    private var subtitleText: String {
        if lit {
            return InsightsFormatting.catchLabel(stat.catchQuantity)
        }
        return "LOCKED"
    }

    private var catalogBadge: some View {
        Text(catalogNumberText)
            .font(.system(size: 8, weight: .semibold, design: .monospaced))
            .tracking(0.3)
            .foregroundStyle(lit ? Palette.accent : Palette.muted.opacity(0.7))
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(
                (lit ? Palette.accent : Palette.muted).opacity(0.1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
    }

    @ViewBuilder
    private var statusBadge: some View {
        if lit {
            Image(systemName: "checkmark")
                .font(.system(size: 8, weight: .bold))
                .foregroundStyle(WorkbenchTheme.deepSea)
                .frame(width: 16, height: 16)
                .background(WorkbenchTheme.mint.opacity(0.35))
                .clipShape(Circle())
        } else {
            Image(systemName: "lock.fill")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(Palette.muted.opacity(0.75))
                .frame(width: 16, height: 16)
                .background(Palette.border.opacity(0.45))
                .clipShape(Circle())
        }
    }

    private var catalogNumberText: String {
        if let number = stat.catalogNumber {
            return String(format: "%02d", number)
        }
        return "—"
    }

    private var specimenCorners: some View {
        GeometryReader { proxy in
            let length: CGFloat = 8
            let color = (lit ? Palette.corner : Palette.muted).opacity(lit ? 0.55 : 0.28)
            ZStack {
                cornerMark(length: length, color: color)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                cornerMark(length: length, color: color)
                    .rotationEffect(.degrees(90))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                cornerMark(length: length, color: color)
                    .rotationEffect(.degrees(270))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                cornerMark(length: length, color: color)
                    .rotationEffect(.degrees(180))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .allowsHitTesting(false)
    }

    private func cornerMark(length: CGFloat, color: Color) -> some View {
        Path { path in
            path.move(to: CGPoint(x: 0, y: length))
            path.addLine(to: .zero)
            path.addLine(to: CGPoint(x: length, y: 0))
        }
        .stroke(color, style: StrokeStyle(lineWidth: 1.2, lineCap: .square, lineJoin: .miter))
        .frame(width: length, height: length)
    }
}

private struct AtlasNavigationChromeModifier: ViewModifier {
    let enabled: Bool

    func body(content: Content) -> some View {
        Group {
            if enabled {
                content
                    .tidoraSubpage("Atlas", eyebrow: "INSIGHTS")
            } else {
                content
            }
        }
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
        .tidoraSubpage(stat.name, eyebrow: "ATLAS")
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
        .tidoraSubpage("Conditions", eyebrow: "INSIGHTS")
    }
}
