import SwiftUI
import UIKit

struct AnglerBestCatchPopup: View {
    let best: AnglerPersonalBest
    let system: MeasurementSystemPreference
    var onClose: () -> Void
    var onOpenTripLog: () -> Void

    private var entry: CatchEntry { best.catchEntry }
    private var speciesTitle: String {
        entry.isUnknownSpecies ? "Unknown Species" : entry.speciesName
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 10) {
                    Text("Personal best")
                        .font(.system(size: 16, weight: .bold, design: .serif))
                        .foregroundStyle(WorkbenchTheme.ink)
                    Spacer(minLength: 8)
                    Button("Close", action: onClose)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 12)

                Divider().overlay(WorkbenchTheme.hairline)

                VStack(alignment: .leading, spacing: 14) {
                    photoBlock
                        .frame(height: 200)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    HStack(alignment: .center, spacing: 12) {
                        SpeciesIllustrationView(
                            assetName: FishSpeciesCatalog.illustrationAssetName(for: entry),
                            size: 36
                        )
                        .padding(6)
                        .background(WorkbenchTheme.pageBackground)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))

                        VStack(alignment: .leading, spacing: 4) {
                            Text(speciesTitle)
                                .font(.system(size: 18, weight: .bold, design: .serif))
                                .foregroundStyle(WorkbenchTheme.ink)
                                .lineLimit(2)
                            Text(dateLine(entry.caughtAt))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(WorkbenchTheme.secondary)
                        }
                        Spacer(minLength: 0)
                    }

                    FlowPills {
                        if let length = CatchMeasurementConverter.lengthDisplay(
                            cm: entry.lengthCm,
                            system: system
                        ) {
                            metaPill(length)
                        }
                        if let weight = CatchMeasurementConverter.weightDisplay(
                            kg: entry.weightKg,
                            system: system
                        ) {
                            metaPill(weight)
                        }
                        if entry.quantity > 1 {
                            metaPill("×\(entry.quantity)")
                        }
                    }

                    Button(action: onOpenTripLog) {
                        Text("View fishing log")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(WorkbenchTheme.mint)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
            }
            .frame(maxWidth: 340)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: .black.opacity(0.18), radius: 24, y: 10)
            .padding(.horizontal, 28)
            .transition(.scale(scale: 0.92).combined(with: .opacity))
        }
    }

    @ViewBuilder
    private var photoBlock: some View {
        ZStack {
            WorkbenchTheme.pageBackground
            if entry.photoFileName?.isEmpty == false || entry.photoAssetName != nil {
                CatchPhotoImage(
                    fileName: entry.photoFileName,
                    photoURL: entry.photoURL,
                    assetName: entry.photoAssetName,
                    contentMode: .fill
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            } else {
                VStack(spacing: 8) {
                    PaperPlaceholderImage()
                        .frame(width: 72, height: 72)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    Text("No catch photo")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
            }
        }
    }

    private func metaPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(WorkbenchTheme.deepSea)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(WorkbenchTheme.mint.opacity(0.22))
            .clipShape(Capsule())
    }

    private func dateLine(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, yyyy · h:mm a"
        return formatter.string(from: date)
    }
}

private struct FlowPills<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 8) {
            content
            Spacer(minLength: 0)
        }
    }
}
