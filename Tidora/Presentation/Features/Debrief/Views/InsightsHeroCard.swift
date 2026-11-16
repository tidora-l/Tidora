import SwiftUI

struct InsightsHeroCard: View {
    let overview: InsightsOverview

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Your recent fishing")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(.white.opacity(0.72))

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 12),
                    GridItem(.flexible(), spacing: 12),
                ],
                spacing: 16
            ) {
                metric("Completed trips", "\(overview.completedTrips)")
                metric("Catches", "\(overview.catchQuantity)")
                metric("Catch rate", InsightsFormatting.rate(overview.catchRatePerHour))
                metric("No-catch trips", InsightsFormatting.percent(overview.noCatchRate))
            }

            Divider()
                .background(.white.opacity(0.16))

            VStack(alignment: .leading, spacing: 6) {
                Text(InsightsFormatting.activeHours(overview.effectiveFishingSeconds))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.mint)
                Text(noCatchFootnote)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.66))
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [
                    WorkbenchTheme.deepSea,
                    Color(red: 0.08, green: 0.22, blue: 0.28),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var noCatchFootnote: String {
        let count = overview.noCatchTripCount
        if count == 0 {
            return "Every logged trip had at least one catch."
        }
        if count == 1 {
            return "1 trip logged with no catch — still useful signal."
        }
        return "\(count) trips logged with no catch — still useful signal."
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.58))
            Text(value)
                .font(.system(size: 28, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
