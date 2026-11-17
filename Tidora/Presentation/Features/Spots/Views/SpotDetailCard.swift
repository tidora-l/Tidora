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

            HStack(alignment: .top, spacing: 14) {
                Group {
                    if trip.catches.isEmpty {
                        ZStack {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            WorkbenchTheme.deepSea.opacity(0.06),
                                            WorkbenchTheme.mint.opacity(0.16),
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 72, height: 72)
                            WorkbenchIcon(icon: .bucket, size: 36, color: WorkbenchTheme.deepSea.opacity(0.4))
                        }
                    } else {
                        CatchPhotoStack(catches: trip.catches, size: 72, maxVisible: 3)
                    }
                }
                .frame(width: 86, height: 84, alignment: .bottomLeading)

                VStack(alignment: .leading, spacing: 6) {
                    Text(trip.spot?.name ?? "Unspecified spot")
                        .font(.system(size: 20, weight: .bold, design: .serif))
                        .foregroundStyle(WorkbenchTheme.ink)
                        .lineLimit(2)

                    Text(dateLine(trip.startedAt))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.secondary)

                    Text(statsLine)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.ink)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 18)

            if let notes = trip.notes, !notes.isEmpty {
                Text(notes)
                    .font(.system(size: 13))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .lineLimit(2)
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
            }

            Button {
                onOpenTrip(trip)
            } label: {
                Text("View Trip")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(WorkbenchTheme.mint)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 18)
        }
        .frame(maxWidth: .infinity)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.12), radius: 18, y: -2)
    }

    private var statsLine: String {
        let active = DurationText.format(recap.effectiveFishingSeconds)
        if recap.catchCount == 0 {
            return "\(active) active · Skunked"
        }
        let label = recap.catchCount == 1 ? "1 catch" : "\(recap.catchCount) catches"
        return "\(active) active · \(label)"
    }

    private func dateLine(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d · h:mm a"
        return formatter.string(from: date)
    }
}
