import SwiftUI

struct AnglerPersonalBestsSection: View {
    let longest: AnglerPersonalBest?
    let heaviest: AnglerPersonalBest?
    let system: MeasurementSystemPreference
    var onSelect: (AnglerPersonalBest) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Personal bests")
                .font(.system(size: 20, weight: .bold, design: .serif))
                .foregroundStyle(WorkbenchTheme.ink)

            if longest == nil && heaviest == nil {
                emptyState
            } else {
                HStack(alignment: .top, spacing: 12) {
                    bestCard(
                        title: "Longest catch",
                        best: longest,
                        metric: longest.flatMap {
                            CatchMeasurementConverter.lengthDisplay(
                                cm: $0.catchEntry.lengthCm,
                                system: system
                            )
                        }
                    )
                    bestCard(
                        title: "Heaviest catch",
                        best: heaviest,
                        metric: heaviest.flatMap {
                            CatchMeasurementConverter.weightDisplay(
                                kg: $0.catchEntry.weightKg,
                                system: system
                            )
                        }
                    )
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your next catch could be a personal best.")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.ink)
            Text("Log length or weight on a catch to unlock these cards.")
                .font(.system(size: 13))
                .foregroundStyle(WorkbenchTheme.secondary)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    @ViewBuilder
    private func bestCard(title: String, best: AnglerPersonalBest?, metric: String?) -> some View {
        if let best, let metric {
            Button {
                onSelect(best)
            } label: {
                VStack(alignment: .leading, spacing: 0) {
                    ZStack {
                        LinearGradient(
                            colors: [
                                WorkbenchTheme.deepSea.opacity(0.08),
                                WorkbenchTheme.mint.opacity(0.2),
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        SpeciesIllustrationView(
                            assetName: FishSpeciesCatalog.illustrationAssetName(for: best.catchEntry),
                            size: 86
                        )
                        .padding(.top, 8)
                    }
                    .frame(height: 108)
                    .frame(maxWidth: .infinity)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(title)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.secondary)
                        Text(metric)
                            .font(.system(size: 22, weight: .bold, design: .rounded))
                            .foregroundStyle(WorkbenchTheme.deepSea)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text(best.catchEntry.isUnknownSpecies ? "Unknown Species" : best.catchEntry.speciesName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(WorkbenchTheme.ink)
                            .lineLimit(1)
                        Text(dateLine(best.catchEntry.caughtAt))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(WorkbenchTheme.secondary)
                    }
                    .padding(12)
                }
                .background(WorkbenchTheme.surface)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
            }
            .buttonStyle(.plain)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.secondary)
                Text("—")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .foregroundStyle(WorkbenchTheme.deepSea.opacity(0.35))
                Text("No record yet")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 168, alignment: .topLeading)
            .background(WorkbenchTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
    }

    private func dateLine(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d, yyyy"
        return formatter.string(from: date)
    }
}
