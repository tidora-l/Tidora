import SwiftUI

struct ChallengeCatchesSheet: View {
    let displayName: String
    let accent: Color
    let catches: [ChallengeCatchItem]
    var isLoading: Bool
    var onClose: () -> Void

    private var measurementSystem: MeasurementSystemPreference {
        MeasurementSystemPreference.resolved(from: UserDefaultsPreferencesStore())
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.42)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)

            VStack(spacing: 0) {
                HStack(alignment: .center, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(displayName)
                            .font(.system(size: 17, weight: .bold, design: .serif))
                            .foregroundStyle(WorkbenchTheme.ink)
                            .lineLimit(1)
                        Text("\(catches.count) recorded catch\(catches.count == 1 ? "" : "es")")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }
                    Spacer(minLength: 8)
                    Button("Close", action: onClose)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                }
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 10)

                Capsule()
                    .fill(accent)
                    .frame(width: 36, height: 3)
                    .padding(.bottom, 8)

                Group {
                    if isLoading {
                        PageLoadingView(style: .embedded, size: 120)
                            .frame(maxWidth: .infinity, minHeight: 160)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    } else if catches.isEmpty {
                        Text("No catches recorded for this angler.")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(WorkbenchTheme.secondary)
                            .multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity, minHeight: 100)
                            .padding(.horizontal, 16)
                    } else {
                        ScrollView(.vertical, showsIndicators: false) {
                            LazyVStack(spacing: 10) {
                                ForEach(catches) { item in
                                    catchRow(item)
                                }
                            }
                            .padding(.horizontal, 12)
                            .padding(.bottom, 12)
                        }
                        .frame(maxHeight: 420)
                    }
                }
            }
            .frame(maxWidth: 340)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.18), radius: 20, y: 8)
            .padding(.horizontal, 28)
        }
    }

    private func catchRow(_ item: ChallengeCatchItem) -> some View {
        HStack(spacing: 12) {
            photoThumb(item)
                .frame(width: 72, height: 72)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(item.isUnknownSpecies ? "Unknown Species" : item.speciesName)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    if item.quantity > 1 {
                        metaPill("×\(item.quantity)")
                    }
                    if let length = CatchMeasurementConverter.lengthDisplay(
                        cm: item.lengthCm,
                        system: measurementSystem
                    ) {
                        metaPill(length)
                    }
                    if let weight = CatchMeasurementConverter.weightDisplay(
                        kg: item.weightKg,
                        system: measurementSystem
                    ) {
                        metaPill(weight)
                    }
                }

                if let caughtAt = item.caughtAt {
                    Text(caughtAt.formatted(date: .omitted, time: .shortened))
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    @ViewBuilder
    private func photoThumb(_ item: ChallengeCatchItem) -> some View {
        ZStack {
            WorkbenchTheme.pageBackground
            if item.hasRealPhoto {
                CatchPhotoImage(
                    fileName: item.photoFileName,
                    photoURL: item.photoURL,
                    contentMode: .fill
                )
            } else if let asset = FishSpeciesCatalog.illustrationAssetName(
                speciesID: item.speciesID,
                isUnknown: item.isUnknownSpecies,
                isOther: item.speciesID == FishSpeciesCatalog.otherSpeciesID
            ) {
                // Prefer catalog art when no catch photo is synced yet.
                SpeciesIllustrationView(assetName: asset, size: 48)
            } else {
                PaperPlaceholderImage()
            }
        }
    }

    private func metaPill(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(WorkbenchTheme.deepSea)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(WorkbenchTheme.mint.opacity(0.22))
            .clipShape(Capsule())
    }
}
