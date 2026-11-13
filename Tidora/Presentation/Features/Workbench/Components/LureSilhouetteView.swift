import SwiftUI

struct LureSilhouetteView: View {
    let lure: LureRef
    var tint: Color = WorkbenchTheme.ink

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(WorkbenchTheme.pageBackground)
            if lure.isUnrecorded {
                Image(systemName: "minus.circle")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(tint.opacity(0.45))
            } else {
                BaitCategoryIcon(category: lure.category, size: 28, color: tint)
            }
        }
        .frame(width: 72, height: 44)
    }
}
