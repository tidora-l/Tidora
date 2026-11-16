import SwiftUI

struct InsightsWhatWorkedSection: View {
    @Binding var choiceKind: InsightsChoiceKind
    let stats: [InsightsChoiceStat]
    let maxRate: Double
    var onSelect: (InsightsChoiceStat) -> Void

    @State private var isExpanded = false

    private let collapsedLimit = 3

    private var visibleStats: [InsightsChoiceStat] {
        guard !isExpanded, stats.count > collapsedLimit else { return stats }
        return Array(stats.prefix(collapsedLimit))
    }

    private var hiddenCount: Int {
        max(0, stats.count - collapsedLimit)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("What worked for you")
                .font(.system(size: 20, weight: .bold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)

            Text("From your logged trips — rates use active time and sample size, not a single winner badge.")
                .font(.system(size: 13))
                .foregroundStyle(WorkbenchTheme.secondary)

            Picker("Choice", selection: $choiceKind) {
                ForEach(InsightsChoiceKind.allCases) { kind in
                    Text(kind.title).tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: choiceKind) { _, _ in
                isExpanded = false
            }

            if stats.isEmpty {
                Text("No \(choiceKind.title.lowercased()) logged in this range yet.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .padding(.vertical, 18)
                    .frame(maxWidth: .infinity)
            } else {
                VStack(spacing: 10) {
                    ForEach(visibleStats) { stat in
                        Button {
                            onSelect(stat)
                        } label: {
                            InsightsChoiceRow(stat: stat, maxRate: maxRate)
                        }
                        .buttonStyle(.plain)
                    }

                    if stats.count > collapsedLimit {
                        Button {
                            withAnimation(.easeInOut(duration: 0.22)) {
                                isExpanded.toggle()
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(isExpanded ? "Show less" : "Show \(hiddenCount) more")
                                    .font(.system(size: 14, weight: .semibold))
                                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundStyle(WorkbenchTheme.deepSea)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(18)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}

struct InsightsChoiceRow: View {
    let stat: InsightsChoiceStat
    let maxRate: Double

    private var fill: CGFloat {
        guard let rate = stat.catchRatePerHour, maxRate > 0 else { return 0 }
        return CGFloat(min(1, rate / maxRate))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(stat.title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .lineLimit(1)
                Spacer(minLength: 8)
                Text(InsightsFormatting.rate(stat.catchRatePerHour))
                    .font(.system(size: 16, weight: .bold, design: .rounded))
                    .foregroundStyle(WorkbenchTheme.deepSea)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(WorkbenchTheme.pageBackground)
                    Capsule()
                        .fill(WorkbenchTheme.mint.opacity(stat.isNotRecorded ? 0.35 : 0.9))
                        .frame(width: max(6, geo.size.width * fill))
                }
            }
            .frame(height: 8)

            Text(detailLine)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(WorkbenchTheme.secondary)
        }
        .padding(14)
        .background(WorkbenchTheme.pageBackground.opacity(0.65))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var detailLine: String {
        "\(InsightsFormatting.catchLabel(stat.catchQuantity)) · \(InsightsFormatting.activeHours(stat.effectiveFishingSeconds)) · \(InsightsFormatting.tripLabel(stat.tripCount))"
    }
}
