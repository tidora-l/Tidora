import SwiftUI

struct SpotMapMarker: View {
    let isSelected: Bool
    let hasTrips: Bool
    let title: String?

    var body: some View {
        VStack(spacing: 4) {
            if isSelected, let title, !title.isEmpty {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(WorkbenchTheme.surface)
                    .clipShape(Capsule())
                    .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
            }

            ZStack {
                SpotPinShape()
                    .fill(isSelected ? WorkbenchTheme.mint : WorkbenchTheme.surface)
                    .frame(width: isSelected ? 36 : 30, height: isSelected ? 42 : 36)
                    .overlay {
                        SpotPinShape()
                            .stroke(
                                hasTrips ? WorkbenchTheme.deepSea : WorkbenchTheme.deepSea.opacity(0.35),
                                lineWidth: hasTrips ? 1.6 : 1.2
                            )
                    }
                    .shadow(color: .black.opacity(0.16), radius: isSelected ? 8 : 5, y: 3)

                Image("bait_lures")
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .frame(width: isSelected ? 16 : 14, height: isSelected ? 16 : 14)
                    .foregroundStyle(WorkbenchTheme.deepSea)
                    .offset(y: -2)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: isSelected)
    }
}

private struct SpotPinShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let circleDiameter = rect.width
        let circleRect = CGRect(x: 0, y: 0, width: circleDiameter, height: circleDiameter)
        path.addEllipse(in: circleRect)

        let tipY = rect.maxY
        let tipX = rect.midX
        path.move(to: CGPoint(x: tipX - circleDiameter * 0.22, y: circleDiameter * 0.78))
        path.addLine(to: CGPoint(x: tipX, y: tipY))
        path.addLine(to: CGPoint(x: tipX + circleDiameter * 0.22, y: circleDiameter * 0.78))
        path.closeSubpath()
        return path
    }
}
