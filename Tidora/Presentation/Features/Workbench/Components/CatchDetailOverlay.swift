import SwiftUI
import UIKit

struct CatchDetailOverlay: View {
    let entry: CatchEntry
    var onClose: () -> Void
    @State private var photoPlayerSession: MediaPhotoPlayerSession?

    private var measurementSystem: MeasurementSystemPreference {
        MeasurementSystemPreference.resolved(from: UserDefaultsPreferencesStore())
    }

    private var title: String {
        entry.isUnknownSpecies ? "Unknown Species" : entry.speciesName
    }

    private var illustrationAsset: String {
        FishSpeciesCatalog.illustrationAssetName(for: entry)
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    SpeciesIllustrationView(assetName: illustrationAsset, size: 36)
                    Text(title)
                        .font(.system(size: 18, weight: .bold, design: .serif))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .lineLimit(2)
                    Spacer(minLength: 8)
                    Button("Close", action: onClose)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                }
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .padding(.bottom, 12)

                Divider().overlay(WorkbenchTheme.hairline)

                VStack(alignment: .leading, spacing: 14) {
                    photoBlock
                        .frame(height: 180)
                        .frame(maxWidth: .infinity)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    FlowMetaRow {
                        metaPill(timeText(entry.caughtAt))
                        if entry.quantity > 1 {
                            metaPill("×\(entry.quantity)")
                        }
                        if let length = CatchMeasurementConverter.lengthDisplay(
                            cm: entry.lengthCm,
                            system: measurementSystem
                        ) {
                            metaPill(length)
                        }
                        if let weight = CatchMeasurementConverter.weightDisplay(
                            kg: entry.weightKg,
                            system: measurementSystem
                        ) {
                            metaPill(weight)
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        detailRow(label: "Bait", value: entry.baitName)
                        detailRow(label: "Method", value: entry.methodName)
                        if let species = FishSpeciesCatalog.species(id: entry.speciesID) {
                            detailRow(label: "Group", value: species.group.title)
                        } else if entry.isUnknownSpecies {
                            detailRow(label: "Group", value: "Unknown")
                        } else if entry.speciesID == FishSpeciesCatalog.otherSpeciesID {
                            detailRow(label: "Group", value: "Other")
                        }
                    }
                }
                .padding(16)
            }
            .frame(maxWidth: 340)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: .black.opacity(0.18), radius: 24, y: 10)
            .padding(.horizontal, 28)
            .transition(.scale(scale: 0.92).combined(with: .opacity))
            .allowsHitTesting(photoPlayerSession == nil)
        }
        .mediaPhotoPlayer(session: $photoPlayerSession)
    }

    @ViewBuilder
    private var photoBlock: some View {
        ZStack {
            WorkbenchTheme.pageBackground
            if entry.hasRealPhoto {
                Button {
                    if let item = MediaPhotoItem.from(catchEntry: entry) {
                        withAnimation(.easeInOut(duration: 0.22)) {
                            photoPlayerSession = MediaPhotoPlayerSession.single(item)
                        }
                    }
                } label: {
                    CatchPhotoImage(
                        fileName: entry.photoFileName,
                        photoURL: entry.photoURL,
                        assetName: entry.photoAssetName,
                        contentMode: .fit
                    )
                    .padding(10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("View photo")
            } else {
                SpeciesIllustrationView(assetName: illustrationAsset, size: 96)
            }
        }
    }

    @ViewBuilder
    private func detailRow(label: String, value: String?) -> some View {
        let text = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !text.isEmpty {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(label)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .frame(width: 58, alignment: .leading)
                Text(text)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.ink)
                Spacer(minLength: 0)
            }
        }
    }

    private func metaPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(WorkbenchTheme.deepSea)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(WorkbenchTheme.mint.opacity(0.22))
            .clipShape(Capsule())
    }

    private func timeText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }
}

/// Simple wrapping row for meta pills without external layout deps.
private struct FlowMetaRow<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        // Prefer a compact HStack wrap via flexible layout; falls back to wrapping visually for few pills.
        HStack(spacing: 8) {
            content
        }
    }
}
