import SwiftUI
import UIKit

/// Stacked catch photos — one tile per fish, peeking behind the front photo.
struct CatchPhotoStack: View {
    let catches: [CatchEntry]
    var size: CGFloat = 72
    var maxVisible: Int = 3
    @State private var photoPlayerSession: MediaPhotoPlayerSession?

    private var tiles: [CatchEntry] {
        catches
            .sorted { $0.caughtAt < $1.caughtAt }
            .flatMap { entry in
                Array(repeating: entry, count: max(1, entry.quantity))
            }
    }

    private var visibleCount: Int {
        min(tiles.count, maxVisible)
    }

    private var playerItems: [MediaPhotoItem] {
        MediaPhotoItem.from(catchEntries: catches.sorted { $0.caughtAt < $1.caughtAt })
    }

    var body: some View {
        let visible = Array(tiles.prefix(maxVisible))
        let depth = max(0, visibleCount - 1)
        let stackWidth = size + CGFloat(depth) * 5
        let stackHeight = size + CGFloat(depth) * 4

        Button {
            openPhotoPlayer()
        } label: {
            ZStack(alignment: .bottomLeading) {
                ForEach(Array(visible.enumerated()), id: \.offset) { index, entry in
                    let fromBack = visibleCount - 1 - index
                    photoCard(for: entry)
                        .frame(width: size, height: size)
                        .offset(
                            x: CGFloat(fromBack) * 5,
                            y: -CGFloat(fromBack) * 4
                        )
                        .rotationEffect(.degrees(Double(fromBack) * -4))
                        .zIndex(Double(index))
                }

                if tiles.count > maxVisible {
                    Text(tiles.count > 9 ? "9+" : "\(tiles.count)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(WorkbenchTheme.deepSea.opacity(0.92)))
                        .offset(x: size - 4, y: -CGFloat(depth) * 4 - 4)
                        .zIndex(20)
                }
            }
            .frame(width: stackWidth, height: stackHeight, alignment: .bottomLeading)
        }
        .buttonStyle(.plain)
        .disabled(playerItems.isEmpty)
        .accessibilityLabel(accessibilityLabel)
        .mediaPhotoPlayer(session: $photoPlayerSession)
    }

    private var accessibilityLabel: String {
        let count = tiles.count
        if count == 0 { return "No catches" }
        if playerItems.isEmpty {
            return count == 1 ? "1 catch" : "\(count) catches"
        }
        if count == 1 { return "1 catch photo, double tap to view" }
        return "\(count) catch photos, double tap to view"
    }

    private func openPhotoPlayer() {
        guard !playerItems.isEmpty else { return }
        withAnimation(.easeInOut(duration: 0.22)) {
            photoPlayerSession = MediaPhotoPlayerSession(
                items: playerItems,
                initialItemID: playerItems.first?.id
            )
        }
    }

    @ViewBuilder
    private func photoCard(for entry: CatchEntry) -> some View {
        ZStack {
            LinearGradient(
                colors: [
                    WorkbenchTheme.deepSea.opacity(0.08),
                    WorkbenchTheme.mint.opacity(0.18),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            if entry.hasRealPhoto {
                CatchPhotoImage(
                    fileName: entry.photoFileName,
                    photoURL: entry.photoURL,
                    assetName: entry.photoAssetName,
                    contentMode: .fill
                )
                .frame(width: size, height: size)
                .clipped()
            } else {
                SpeciesIllustrationView(
                    assetName: FishSpeciesCatalog.illustrationAssetName(for: entry),
                    size: size * 0.72
                )
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(WorkbenchTheme.surface, lineWidth: 2)
        )
        .shadow(color: .black.opacity(0.12), radius: 3, y: 1)
    }
}
