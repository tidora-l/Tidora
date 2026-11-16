import SwiftUI

struct SpotMapMarker: View {
    let isSelected: Bool
    let title: String?
    /// Catalog illustration for the first catch; `nil` means empty-handed.
    var catchAssetName: String? = nil
    var catchCount: Int = 0

    private var pinSize: CGFloat { isSelected ? 52 : 42 }
    private var hasCatch: Bool { catchAssetName != nil }

    var body: some View {
        VStack(spacing: 6) {
            if isSelected, let title, !title.isEmpty {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(WorkbenchTheme.surface)
                    .clipShape(Capsule())
                    .shadow(color: .black.opacity(0.1), radius: 8, y: 2)
            }

            VStack(spacing: 0) {
                ZStack {
                    Circle()
                        .fill(WorkbenchTheme.surface)
                        .frame(width: pinSize, height: pinSize)
                        .overlay {
                            Circle()
                                .strokeBorder(
                                    hasCatch ? WorkbenchTheme.mint : WorkbenchTheme.deepSea.opacity(0.22),
                                    lineWidth: isSelected ? 3 : 2
                                )
                        }
                        .shadow(
                            color: (hasCatch ? WorkbenchTheme.mint : WorkbenchTheme.deepSea)
                                .opacity(isSelected ? 0.28 : 0.14),
                            radius: isSelected ? 10 : 6,
                            y: 3
                        )

                    if let catchAssetName {
                        SpeciesIllustrationView(assetName: catchAssetName, size: pinSize * 0.62)
                    } else {
                        emptyHandedGlyph
                    }

                    if catchCount > 1 {
                        Text(catchCount > 9 ? "9+" : "\(catchCount)")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(WorkbenchTheme.ink)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(WorkbenchTheme.mint)
                            .clipShape(Capsule())
                            .offset(x: pinSize * 0.34, y: -pinSize * 0.34)
                    }
                }

                SpotPinTip()
                    .fill(hasCatch ? WorkbenchTheme.mint : WorkbenchTheme.deepSea.opacity(0.55))
                    .frame(width: 12, height: 8)
                    .offset(y: -1)
            }
        }
        .animation(.easeInOut(duration: 0.18), value: isSelected)
    }

    private var emptyHandedGlyph: some View {
        ZStack {
            Circle()
                .fill(WorkbenchTheme.pageBackground)
                .frame(width: pinSize * 0.72, height: pinSize * 0.72)
            WorkbenchIcon(
                icon: .bucket,
                size: pinSize * 0.48,
                color: WorkbenchTheme.deepSea.opacity(0.45)
            )
        }
    }
}

private struct SpotPinTip: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.closeSubpath()
        return path
    }
}
