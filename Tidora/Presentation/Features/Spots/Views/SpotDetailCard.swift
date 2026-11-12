import SwiftUI

struct SpotDetailCard: View {
    let trip: TripSession
    var onOpenTrip: (TripSession) -> Void

    private var recap: TripRecap {
        TripTimelineCalculator.makeRecap(trip: trip)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(WorkbenchTheme.hairline)
                .frame(width: 36, height: 4)
                .frame(maxWidth: .infinity)
                .padding(.top, 10)
                .padding(.bottom, 14)

            VStack(alignment: .leading, spacing: 12) {
                Text(trip.spot?.name ?? "Unspecified spot")
                    .font(.system(size: 22, weight: .bold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)

                Text(dateLine(trip.startedAt))
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)

                Text("\(DurationText.format(recap.effectiveFishingSeconds)) active · \(recap.catchCount) catches")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)

                if let notes = trip.notes, !notes.isEmpty {
                    Text(notes)
                        .font(.system(size: 13))
                        .foregroundStyle(WorkbenchTheme.secondary)
                        .lineLimit(2)
                }

                Button {
                    onOpenTrip(trip)
                } label: {
                    Text("View Trip Log")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(WorkbenchTheme.mint)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 18)
        }
        .frame(maxWidth: .infinity)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 18, y: -2)
    }

    private func dateLine(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d · h:mm a"
        return formatter.string(from: date)
    }
}
