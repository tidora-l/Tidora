import SwiftUI
import UIKit

struct ChallengeRuleChipItem: Identifiable, Hashable {
    var id: String { title }
    let title: String
    let value: String
}

struct ChallengeRulesChipGrid: View {
    let items: [ChallengeRuleChipItem]

    var body: some View {
        ChallengeRulesChipLayout(spacing: 10) {
            ForEach(items) { item in
                chip(item)
                    .layoutValue(key: ChallengeRuleChipIdealWidthKey.self, value: Self.idealChipWidth(for: item))
            }
        }
    }

    private func chip(_ item: ChallengeRuleChipItem) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(item.title.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(WorkbenchTheme.secondary)
                .lineLimit(1)

            Text(item.value)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.ink)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .padding(12)
        .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
        .background(WorkbenchTheme.pageBackground.opacity(0.75))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private static func idealChipWidth(for item: ChallengeRuleChipItem) -> CGFloat {
        let valueFont = UIFont.systemFont(ofSize: 14, weight: .semibold)
        let titleFont = UIFont.systemFont(ofSize: 10, weight: .semibold)
        let valueWidth = (item.value as NSString)
            .size(withAttributes: [.font: valueFont]).width
        let titleWidth = (item.title.uppercased() as NSString)
            .size(withAttributes: [.font: titleFont]).width
        // Horizontal padding 12 + 12.
        return max(valueWidth, titleWidth) + 24
    }
}

private struct ChallengeRuleChipIdealWidthKey: LayoutValueKey {
    static let defaultValue: CGFloat = 0
}

/// Packs chips two-up when one-line content fits half width; otherwise that chip
/// moves to its own full-width row.
private struct ChallengeRulesChipLayout: Layout {
    var spacing: CGFloat

    func sizeThatFits(
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) -> CGSize {
        let width = proposal.width ?? 0
        guard width > 0, !subviews.isEmpty else {
            return CGSize(width: width, height: 0)
        }
        let plan = planRows(width: width, subviews: subviews)
        return CGSize(width: width, height: plan.totalHeight)
    }

    func placeSubviews(
        in bounds: CGRect,
        proposal: ProposedViewSize,
        subviews: Subviews,
        cache: inout ()
    ) {
        let width = bounds.width
        guard width > 0, !subviews.isEmpty else { return }
        let plan = planRows(width: width, subviews: subviews)
        var y = bounds.minY

        for row in plan.rows {
            let rowHeight = row.indices.map { plan.heights[$0] }.max() ?? 0
            if row.isFullWidth, let index = row.indices.first {
                subviews[index].place(
                    at: CGPoint(x: bounds.minX, y: y),
                    proposal: ProposedViewSize(width: width, height: plan.heights[index])
                )
            } else {
                let cellWidth = (width - spacing) / 2
                for (offset, index) in row.indices.enumerated() {
                    let x = bounds.minX + CGFloat(offset) * (cellWidth + spacing)
                    subviews[index].place(
                        at: CGPoint(x: x, y: y),
                        proposal: ProposedViewSize(width: cellWidth, height: plan.heights[index])
                    )
                }
            }
            y += rowHeight + spacing
        }
    }

    private struct RowPlan {
        var indices: [Int]
        var isFullWidth: Bool
    }

    private struct LayoutPlan {
        var rows: [RowPlan]
        var heights: [CGFloat]
        var totalHeight: CGFloat
    }

    private func planRows(width: CGFloat, subviews: Subviews) -> LayoutPlan {
        let halfWidth = max(0, (width - spacing) / 2)
        var rows: [RowPlan] = []
        var pending: [Int] = []
        var heights = Array(repeating: CGFloat(0), count: subviews.count)

        func flushPending() {
            guard !pending.isEmpty else { return }
            for index in pending {
                heights[index] = subviews[index]
                    .sizeThatFits(ProposedViewSize(width: halfWidth, height: nil))
                    .height
            }
            rows.append(RowPlan(indices: pending, isFullWidth: false))
            pending = []
        }

        for index in subviews.indices {
            let ideal = subviews[index][ChallengeRuleChipIdealWidthKey.self]
            if ideal > halfWidth {
                flushPending()
                heights[index] = subviews[index]
                    .sizeThatFits(ProposedViewSize(width: width, height: nil))
                    .height
                rows.append(RowPlan(indices: [index], isFullWidth: true))
            } else if pending.count == 1 {
                pending.append(index)
                flushPending()
            } else {
                pending = [index]
            }
        }
        flushPending()

        let totalHeight: CGFloat = {
            guard !rows.isEmpty else { return 0 }
            var height: CGFloat = 0
            for (offset, row) in rows.enumerated() {
                height += row.indices.map { heights[$0] }.max() ?? 0
                if offset < rows.count - 1 {
                    height += spacing
                }
            }
            return height
        }()

        return LayoutPlan(rows: rows, heights: heights, totalHeight: totalHeight)
    }
}
