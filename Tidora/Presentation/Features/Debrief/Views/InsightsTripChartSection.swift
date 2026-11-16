import Charts
import SwiftUI

struct InsightsTripChartSection: View {
    let bars: [InsightsTripBar]
    @Binding var chartWindow: InsightsChartWindow
    let selectedID: String?
    var onSelect: (InsightsTripBar) -> Void
    var onOpenTrip: () -> Void

    private var averageRate: Double? {
        let rates = bars.compactMap(\.catchRatePerHour)
        guard !rates.isEmpty else { return nil }
        return rates.reduce(0, +) / Double(rates.count)
    }

    private var bestRate: Double? {
        bars.compactMap(\.catchRatePerHour).max()
    }

    private var plotPoints: [TripPlotPoint] {
        bars.enumerated().map { index, bar in
            TripPlotPoint(
                id: bar.id,
                label: uniqueLabel(for: bar, index: index),
                shortLabel: InsightsFormatting.tripDate(bar.startedAt),
                value: plotValue(for: bar),
                bar: bar
            )
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            header

            if bars.isEmpty {
                Text("No completed trips to chart yet.")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .frame(maxWidth: .infinity, minHeight: 140, alignment: .center)
            } else {
                summaryStrip

                chartBody

                legendRow

                if let selected = bars.first(where: { $0.id == selectedID }) {
                    selectedCaption(selected)
                } else {
                    Text("Tap a bar to inspect that trip.")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
            }

            HStack {
                Spacer(minLength: 0)
                windowPicker
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Trip by trip")
                    .font(.system(size: 20, weight: .bold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
                Text("Catch rate for your most recent trips. Short windows show whatever you have logged.")
                    .font(.system(size: 13))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }
            Spacer(minLength: 8)
            Text("catch /h")
                .font(.system(size: 11, weight: .semibold))
                .tracking(0.4)
                .foregroundStyle(WorkbenchTheme.deepSea)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(WorkbenchTheme.pageBackground)
                .clipShape(Capsule())
        }
    }

    private var windowPicker: some View {
        Picker("Chart window", selection: $chartWindow) {
            ForEach(InsightsChartWindow.allCases) { window in
                Text(window.title).tag(window)
            }
        }
        .pickerStyle(.segmented)
        .frame(width: 148)
    }

    private var summaryStrip: some View {
        HStack(spacing: 0) {
            summaryCell(title: "Trips", value: "\(bars.count)")
            Divider().frame(height: 28)
            summaryCell(title: "Average", value: InsightsFormatting.rate(averageRate))
            Divider().frame(height: 28)
            summaryCell(title: "Best", value: InsightsFormatting.rate(bestRate))
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 4)
        .background(WorkbenchTheme.pageBackground.opacity(0.7))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func summaryCell(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.6)
                .foregroundStyle(WorkbenchTheme.secondary)
            Text(value)
                .font(.system(size: 15, weight: .bold, design: .rounded))
                .foregroundStyle(WorkbenchTheme.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
    }

    private var chartBody: some View {
        Chart {
            ForEach(plotPoints) { point in
                let isSelected = point.id == selectedID
                let isSkunked = point.bar.catchQuantity == 0

                BarMark(
                    x: .value("Trip", point.label),
                    y: .value("CPH", point.value)
                )
                .foregroundStyle(barColor(isSelected: isSelected, isSkunked: isSkunked))
                .cornerRadius(5)
                .opacity(selectedID == nil || isSelected ? 1 : 0.45)
            }

            if let averageRate, averageRate > 0 {
                RuleMark(y: .value("Average", averageRate))
                    .lineStyle(StrokeStyle(lineWidth: 1.2, dash: [5, 4]))
                    .foregroundStyle(WorkbenchTheme.mint.opacity(0.95))
                    .annotation(position: .top, alignment: .trailing, spacing: 2) {
                        Text("Avg \(String(format: "%.2f", averageRate))")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.deepSea)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(WorkbenchTheme.surface.opacity(0.92))
                            .clipShape(Capsule())
                    }
            }
        }
        .chartYScale(domain: 0...(maxY * 1.18))
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                AxisGridLine(stroke: StrokeStyle(lineWidth: 0.6))
                    .foregroundStyle(WorkbenchTheme.ink.opacity(0.08))
                AxisTick(stroke: StrokeStyle(lineWidth: 0.6))
                    .foregroundStyle(WorkbenchTheme.ink.opacity(0.12))
                AxisValueLabel {
                    if let number = value.as(Double.self) {
                        Text(yAxisLabel(number))
                            .font(.system(size: 10, weight: .medium, design: .rounded))
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }
                }
            }
        }
        .chartXAxis {
            AxisMarks(values: .automatic) { value in
                AxisTick(length: 3, stroke: StrokeStyle(lineWidth: 0.8))
                    .foregroundStyle(WorkbenchTheme.ink.opacity(0.14))
                AxisValueLabel {
                    if let label = value.as(String.self),
                       let point = plotPoints.first(where: { $0.label == label }) {
                        Text(point.shortLabel)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(
                                point.id == selectedID
                                    ? WorkbenchTheme.deepSea
                                    : WorkbenchTheme.secondary
                            )
                    }
                }
            }
        }
        .chartPlotStyle { plot in
            plot.background(WorkbenchTheme.pageBackground.opacity(0.35))
        }
        .frame(maxWidth: .infinity)
        .frame(height: 210)
        .clipped()
        .padding(.top, 4)
        .chartOverlay { proxy in
            GeometryReader { geo in
                let plotFrame = proxy.plotFrame.map { geo[$0] } ?? .zero
                Rectangle()
                    .fill(Color.clear)
                    .contentShape(Rectangle())
                    .onTapGesture { location in
                        let x = location.x - plotFrame.origin.x
                        guard let label: String = proxy.value(atX: x),
                              let point = plotPoints.first(where: { $0.label == label })
                        else { return }
                        onSelect(point.bar)
                    }
            }
        }
    }

    private var legendRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                legendItems
                Spacer(minLength: 0)
                averageLegend
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 12) { legendItems }
                averageLegend
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var legendItems: some View {
        HStack(spacing: 12) {
            legendSwatch(color: WorkbenchTheme.deepSea.opacity(0.85), title: "Trip rate")
            legendSwatch(color: WorkbenchTheme.mint, title: "Selected")
            legendSwatch(color: WorkbenchTheme.secondary.opacity(0.45), title: "No catch")
        }
    }

    @ViewBuilder
    private var averageLegend: some View {
        if averageRate != nil {
            HStack(spacing: 6) {
                Capsule()
                    .fill(WorkbenchTheme.mint)
                    .frame(width: 14, height: 2)
                Text("Average")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }
        }
    }

    private func legendSwatch(color: Color, title: String) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(color)
                .frame(width: 10, height: 10)
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(WorkbenchTheme.secondary)
        }
    }

    private var maxY: Double {
        let values = plotPoints.map(\.value)
        let peak = max(values.max() ?? 0, averageRate ?? 0)
        return max(peak, 0.5)
    }

    /// Keep a thin visible stub for zero-rate trips so they remain selectable.
    private func plotValue(for bar: InsightsTripBar) -> Double {
        let rate = bar.catchRatePerHour ?? 0
        if rate > 0 { return rate }
        return maxYStub
    }

    private var maxYStub: Double {
        let positive = bars.compactMap(\.catchRatePerHour).filter { $0 > 0 }
        let reference = max(positive.max() ?? 1, averageRate ?? 1, 1)
        return max(0.04, reference * 0.04)
    }

    private func uniqueLabel(for bar: InsightsTripBar, index: Int) -> String {
        "\(index)|\(InsightsFormatting.tripDate(bar.startedAt))"
    }

    private func barColor(isSelected: Bool, isSkunked: Bool) -> Color {
        if isSelected { return WorkbenchTheme.mint }
        if isSkunked { return WorkbenchTheme.secondary.opacity(0.35) }
        return WorkbenchTheme.deepSea.opacity(0.86)
    }

    private func yAxisLabel(_ number: Double) -> String {
        if number >= 10 {
            return String(format: "%.0f", number)
        }
        if abs(number - number.rounded()) < 0.05 {
            return String(format: "%.0f", number)
        }
        return String(format: "%.1f", number)
    }

    private func selectedCaption(_ bar: InsightsTripBar) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(InsightsFormatting.tripDate(bar.startedAt))
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.secondary)
                    Text(bar.spotName)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(InsightsFormatting.rate(bar.catchRatePerHour))
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(WorkbenchTheme.deepSea)
            }

            HStack(spacing: 16) {
                labeledMetric("Catch", InsightsFormatting.catchLabel(bar.catchQuantity))
                labeledMetric("Active", InsightsFormatting.activeHours(bar.effectiveFishingSeconds))
            }

            Button(action: onOpenTrip) {
                HStack(spacing: 6) {
                    Text("View trip timeline")
                        .font(.system(size: 14, weight: .semibold))
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundStyle(WorkbenchTheme.deepSea)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.pageBackground.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func labeledMetric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(WorkbenchTheme.secondary)
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.ink)
        }
    }
}

private struct TripPlotPoint: Identifiable {
    let id: String
    let label: String
    let shortLabel: String
    let value: Double
    let bar: InsightsTripBar
}
