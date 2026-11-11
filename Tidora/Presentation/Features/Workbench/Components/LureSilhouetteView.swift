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

struct ShorelineHeroArt: View {
    var body: some View {
        Canvas { context, size in
            var shore = Path()
            shore.move(to: .zero)
            shore.addLine(to: CGPoint(x: size.width, y: 0))
            shore.addLine(to: CGPoint(x: size.width, y: size.height * 0.42))
            shore.addCurve(
                to: CGPoint(x: 0, y: size.height * 0.55),
                control1: CGPoint(x: size.width * 0.7, y: size.height * 0.58),
                control2: CGPoint(x: size.width * 0.3, y: size.height * 0.35)
            )
            shore.closeSubpath()
            context.fill(shore, with: .color(WorkbenchTheme.deepSea.opacity(0.06)))

            var water = Path()
            water.move(to: CGPoint(x: 0, y: size.height * 0.55))
            water.addCurve(
                to: CGPoint(x: size.width, y: size.height * 0.48),
                control1: CGPoint(x: size.width * 0.35, y: size.height * 0.68),
                control2: CGPoint(x: size.width * 0.7, y: size.height * 0.4)
            )
            water.addLine(to: CGPoint(x: size.width, y: size.height))
            water.addLine(to: CGPoint(x: 0, y: size.height))
            water.closeSubpath()
            context.fill(water, with: .color(WorkbenchTheme.mint.opacity(0.12)))

            for index in 0..<3 {
                var ripple = Path()
                let y = size.height * 0.68 + CGFloat(index) * 8
                ripple.move(to: CGPoint(x: size.width * 0.12, y: y))
                ripple.addCurve(
                    to: CGPoint(x: size.width * 0.88, y: y - 2),
                    control1: CGPoint(x: size.width * 0.35, y: y + 6),
                    control2: CGPoint(x: size.width * 0.65, y: y - 8)
                )
                context.stroke(ripple, with: .color(WorkbenchTheme.deepSea.opacity(0.18)), lineWidth: 1)
            }

            var rod = Path()
            rod.move(to: CGPoint(x: size.width * 0.22, y: size.height * 0.78))
            rod.addLine(to: CGPoint(x: size.width * 0.58, y: size.height * 0.28))
            context.stroke(rod, with: .color(WorkbenchTheme.ink.opacity(0.45)), lineWidth: 1.5)
        }
        .frame(height: 168)
        .frame(maxWidth: .infinity)
        .background(WorkbenchTheme.surface.opacity(0.55))
    }
}
