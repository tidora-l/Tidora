import Charts
import SwiftUI

private enum UsageCategory: String, CaseIterable, Identifiable {
    case bait
    case method

    var id: String { rawValue }

    var title: String {
        switch self {
        case .bait: return "Bait"
        case .method: return "Method"
        }
    }
}

private enum UsageDisplayMode: String, CaseIterable, Identifiable {
    case pie
    case list

    var id: String { rawValue }
}

private struct UsageSlice: Identifiable, Equatable {
    let id: String
    let title: String
    let seconds: TimeInterval
    let catchCount: Int
    let color: Color
    let baitCategory: BaitCategory?
    let methodOption: FishingMethodOption?
    var percent: Double
}

private struct UsageSegmentRow: Identifiable, Equatable {
    let id: String
    let title: String
    let startedAt: Date
    let endedAt: Date
    let seconds: TimeInterval
    let catchCount: Int
    let color: Color
    let baitCategory: BaitCategory?
    let methodOption: FishingMethodOption?
}

struct ReviewBaitUsageCard: View {
    let trip: TripSession
    var baitTitle: (LureRef) -> String

    @State private var category: UsageCategory = .bait
    @State private var mode: UsageDisplayMode = .pie
    @Namespace private var categoryNamespace
    @Namespace private var modeNamespace

    private var referenceDate: Date {
        trip.endedAt ?? Date()
    }

    private var palette: [Color] {
        [
            WorkbenchTheme.mint,
            WorkbenchTheme.deepSea,
            WorkbenchTheme.amber,
            Color(red: 0.45, green: 0.62, blue: 0.78),
            Color(red: 0.72, green: 0.55, blue: 0.42),
            Color(red: 0.55, green: 0.72, blue: 0.58),
            Color(red: 0.70, green: 0.48, blue: 0.62),
            Color(red: 0.40, green: 0.55, blue: 0.50)
        ]
    }

    private var slices: [UsageSlice] {
        switch category {
        case .bait:
            return baitSlices
        case .method:
            return methodSlices
        }
    }

    private var segmentRows: [UsageSegmentRow] {
        switch category {
        case .bait:
            return baitRows
        case .method:
            return methodRows
        }
    }

    private var baitSlices: [UsageSlice] {
        var totals: [String: (lure: LureRef, seconds: TimeInterval, catches: Int)] = [:]
        for segment in trip.segments {
            let seconds = TripTimelineCalculator.segmentEffectiveSeconds(
                segment: segment,
                pauses: trip.pauses,
                referenceDate: referenceDate
            )
            let catches = TripTimelineCalculator.catchCount(for: segment.id, in: trip)
            var current = totals[segment.lure.id] ?? (segment.lure, 0, 0)
            current.seconds += seconds
            current.catches += catches
            totals[segment.lure.id] = current
        }

        let ordered = totals.values.sorted { $0.seconds > $1.seconds }
        let totalSeconds = ordered.reduce(0) { $0 + $1.seconds }
        return ordered.enumerated().map { index, item in
            UsageSlice(
                id: item.lure.id,
                title: baitTitle(item.lure),
                seconds: item.seconds,
                catchCount: item.catches,
                color: palette[index % palette.count],
                baitCategory: item.lure.category,
                methodOption: nil,
                percent: totalSeconds > 0 ? item.seconds / totalSeconds : 0
            )
        }
    }

    private var baitRows: [UsageSegmentRow] {
        let colorByID = Dictionary(uniqueKeysWithValues: baitSlices.map { ($0.id, $0.color) })
        return trip.segments.enumerated().map { index, segment in
            let end = segment.endedAt ?? referenceDate
            let seconds = TripTimelineCalculator.segmentEffectiveSeconds(
                segment: segment,
                pauses: trip.pauses,
                referenceDate: referenceDate
            )
            return UsageSegmentRow(
                id: segment.id,
                title: baitTitle(segment.lure),
                startedAt: segment.startedAt,
                endedAt: end,
                seconds: seconds,
                catchCount: TripTimelineCalculator.catchCount(for: segment.id, in: trip),
                color: colorByID[segment.lure.id] ?? palette[index % palette.count],
                baitCategory: segment.lure.category,
                methodOption: nil
            )
        }
        .sorted { $0.startedAt < $1.startedAt }
    }

    private var methodSlices: [UsageSlice] {
        var totals: [String: (name: String, seconds: TimeInterval, catches: Int)] = [:]
        for segment in trip.resolvedMethodSegments {
            let seconds = TripTimelineCalculator.methodSegmentEffectiveSeconds(
                segment: segment,
                pauses: trip.pauses,
                referenceDate: referenceDate
            )
            let catches = TripTimelineCalculator.catchCount(
                forMethodSegment: segment,
                in: trip,
                referenceDate: referenceDate
            )
            var current = totals[segment.methodName] ?? (segment.methodName, 0, 0)
            current.seconds += seconds
            current.catches += catches
            totals[segment.methodName] = current
        }

        let ordered = totals.values.sorted { $0.seconds > $1.seconds }
        let totalSeconds = ordered.reduce(0) { $0 + $1.seconds }
        return ordered.enumerated().map { index, item in
            UsageSlice(
                id: "method.\(item.name)",
                title: item.name,
                seconds: item.seconds,
                catchCount: item.catches,
                color: palette[index % palette.count],
                baitCategory: nil,
                methodOption: FishingMethodOption.option(named: item.name),
                percent: totalSeconds > 0 ? item.seconds / totalSeconds : 0
            )
        }
    }

    private var methodRows: [UsageSegmentRow] {
        let colorByName = Dictionary(uniqueKeysWithValues: methodSlices.map { ($0.title, $0.color) })
        return trip.resolvedMethodSegments.enumerated().map { index, segment in
            let end = segment.endedAt ?? referenceDate
            let seconds = TripTimelineCalculator.methodSegmentEffectiveSeconds(
                segment: segment,
                pauses: trip.pauses,
                referenceDate: referenceDate
            )
            return UsageSegmentRow(
                id: segment.id,
                title: segment.methodName,
                startedAt: segment.startedAt,
                endedAt: end,
                seconds: seconds,
                catchCount: TripTimelineCalculator.catchCount(
                    forMethodSegment: segment,
                    in: trip,
                    referenceDate: referenceDate
                ),
                color: colorByName[segment.methodName] ?? palette[index % palette.count],
                baitCategory: nil,
                methodOption: FishingMethodOption.option(named: segment.methodName)
            )
        }
        .sorted { $0.startedAt < $1.startedAt }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            modeToggle

            if slices.isEmpty || (category == .bait && trip.segments.isEmpty) || (category == .method && trip.resolvedMethodSegments.isEmpty) {
                Text(category == .bait ? "No bait segments yet." : "No fishing method recorded.")
                    .font(.system(size: 14))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            } else {
                ZStack {
                    if mode == .pie {
                        pieContent
                            .transition(.asymmetric(
                                insertion: .opacity.combined(with: .scale(scale: 0.98)),
                                removal: .opacity
                            ))
                    } else {
                        listContent
                            .transition(.asymmetric(
                                insertion: .opacity.combined(with: .move(edge: .trailing)),
                                removal: .opacity
                            ))
                    }
                }
                .animation(.easeInOut(duration: 0.28), value: mode)
                .animation(.easeInOut(duration: 0.28), value: category)
            }
        }
        .padding(16)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.03), radius: 8, y: 2)
    }

    private var header: some View {
        HStack(spacing: 8) {
            WorkbenchIcon(
                icon: category == .bait ? .lure : .method,
                size: 16,
                color: WorkbenchTheme.deepSea
            )
            Text(category == .bait ? "Bait Usage" : "Method Usage")
                .font(.system(size: 16, weight: .semibold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)
                .animation(.easeInOut(duration: 0.2), value: category)
            Spacer(minLength: 8)
            categoryToggle
        }
    }

    private var categoryToggle: some View {
        HStack(spacing: 2) {
            categoryButton(.bait)
            categoryButton(.method)
        }
        .padding(3)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(Capsule())
        .fixedSize(horizontal: true, vertical: true)
    }

    private func categoryButton(_ value: UsageCategory) -> some View {
        let selected = category == value
        return Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                category = value
            }
        } label: {
            Text(value.title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(selected ? WorkbenchTheme.ink : WorkbenchTheme.secondary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background {
                    if selected {
                        Capsule()
                            .fill(WorkbenchTheme.mint.opacity(0.35))
                            .matchedGeometryEffect(id: "usageCategoryPill", in: categoryNamespace)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }

    private var modeToggle: some View {
        HStack(spacing: 2) {
            modeButton(mode: .pie, icon: .reviewPie, label: "Chart")
            modeButton(mode: .list, icon: .reviewList, label: "List")
        }
        .padding(3)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(Capsule())
        .fixedSize(horizontal: true, vertical: true)
    }

    private func modeButton(mode: UsageDisplayMode, icon: WorkbenchAssetIcon, label: String) -> some View {
        let selected = self.mode == mode
        return Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.86)) {
                self.mode = mode
            }
        } label: {
            HStack(spacing: 5) {
                WorkbenchIcon(
                    icon: icon,
                    size: 13,
                    color: selected ? WorkbenchTheme.ink : WorkbenchTheme.secondary
                )
                Text(label)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(selected ? WorkbenchTheme.ink : WorkbenchTheme.secondary)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .background {
                if selected {
                    Capsule()
                        .fill(WorkbenchTheme.mint.opacity(0.35))
                        .matchedGeometryEffect(id: "usageModePill", in: modeNamespace)
                }
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var pieContent: some View {
        VStack(alignment: .leading, spacing: 16) {
            ZStack {
                Chart(slices) { slice in
                    SectorMark(
                        angle: .value("Time", max(slice.seconds, 0.001)),
                        innerRadius: .ratio(0.58),
                        angularInset: 1.5
                    )
                    .cornerRadius(4)
                    .foregroundStyle(slice.color)
                }
                .frame(height: 210)
                .chartLegend(.hidden)

                VStack(spacing: 2) {
                    Text("Active")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.secondary)
                    Text(DurationText.format(slices.reduce(0) { $0 + $1.seconds }))
                        .font(.system(size: 18, weight: .semibold, design: .rounded))
                        .foregroundStyle(WorkbenchTheme.ink)
                }
            }

            VStack(spacing: 8) {
                ForEach(slices) { slice in
                    HStack(spacing: 10) {
                        Circle()
                            .fill(slice.color)
                            .frame(width: 10, height: 10)

                        leadingIcon(baitCategory: slice.baitCategory, method: slice.methodOption)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(slice.title)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(WorkbenchTheme.ink)
                                .lineLimit(1)
                            Text("\(Int((slice.percent * 100).rounded()))% · \(DurationText.format(slice.seconds))")
                                .font(.system(size: 11))
                                .foregroundStyle(WorkbenchTheme.secondary)
                        }

                        Spacer()

                        Text("\(slice.catchCount)")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(WorkbenchTheme.ink)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(WorkbenchTheme.pageBackground)
                            .clipShape(Capsule())
                    }
                }
            }
        }
    }

    private var listContent: some View {
        VStack(spacing: 10) {
            ForEach(segmentRows) { row in
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(row.color.opacity(0.2))
                            .frame(width: 36, height: 36)
                        if let category = row.baitCategory {
                            BaitCategoryIcon(category: category, size: 16)
                        } else if let method = row.methodOption {
                            FishingMethodIcon(method: method, size: 22)
                        } else {
                            WorkbenchIcon(icon: .method, size: 16, color: WorkbenchTheme.deepSea)
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(row.title)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.ink)

                        HStack(spacing: 6) {
                            WorkbenchIcon(icon: .reviewTimer, size: 12, color: WorkbenchTheme.secondary)
                            Text(timeRangeText(from: row.startedAt, to: row.endedAt))
                                .font(.system(size: 12, weight: .medium, design: .rounded))
                                .foregroundStyle(WorkbenchTheme.secondary)
                        }

                        Text("\(DurationText.format(row.seconds)) active · \(row.catchCount) catches")
                            .font(.system(size: 12))
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }

                    Spacer(minLength: 0)
                }
                .padding(12)
                .background(WorkbenchTheme.pageBackground)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
        }
    }

    private func leadingIcon(baitCategory: BaitCategory?, method: FishingMethodOption?) -> some View {
        ZStack {
            Circle()
                .fill(WorkbenchTheme.pageBackground)
                .frame(width: 28, height: 28)
            if let baitCategory {
                BaitCategoryIcon(category: baitCategory, size: 14)
            } else if let method {
                FishingMethodIcon(method: method, size: 18)
            } else {
                WorkbenchIcon(icon: .method, size: 14, color: WorkbenchTheme.deepSea)
            }
        }
    }

    private func timeRangeText(from start: Date, to end: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return "\(formatter.string(from: start)) – \(formatter.string(from: end))"
    }
}
