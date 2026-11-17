import SwiftUI
import UIKit

enum ReviewMetricDetailKind: Equatable {
    case catches
    case active
    case paused
}

struct ReviewMetricDetailOverlay: View {
    let kind: ReviewMetricDetailKind
    let trip: TripSession
    var onClose: () -> Void
    @State private var photoPlayerSession: MediaPhotoPlayerSession?

    private var measurementSystem: MeasurementSystemPreference {
        MeasurementSystemPreference.resolved(from: UserDefaultsPreferencesStore())
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.35)
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)

            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(title)
                        .font(.system(size: 18, weight: .bold, design: .serif))
                        .foregroundStyle(WorkbenchTheme.ink)
                    Spacer()
                    Button("Close", action: onClose)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(WorkbenchTheme.deepSea)
                }
                .padding(.horizontal, 18)
                .padding(.top, 18)
                .padding(.bottom, 12)

                Divider().overlay(WorkbenchTheme.hairline)

                Group {
                    switch kind {
                    case .catches:
                        catchesGallery
                    case .active:
                        intervalList(
                            intervals: TripTimelineCalculator.activeIntervals(trip: trip),
                            emptyText: "No active fishing intervals."
                        )
                    case .paused:
                        intervalList(
                            intervals: TripTimelineCalculator.pauseIntervals(trip: trip),
                            emptyText: "No pause intervals."
                        )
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

    private var title: String {
        switch kind {
        case .catches: return "Catch Gallery"
        case .active: return "Active Time"
        case .paused: return "Paused Time"
        }
    }

    @ViewBuilder
    private var catchesGallery: some View {
        if trip.catches.isEmpty {
            Text("No catches logged on this trip.")
                .font(.system(size: 14))
                .foregroundStyle(WorkbenchTheme.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 12)
        } else {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(trip.catches.sorted(by: { $0.caughtAt < $1.caughtAt })) { entry in
                        catchCard(entry)
                    }
                }
            }
            .frame(maxHeight: 420)
        }
    }

    private func catchCard(_ entry: CatchEntry) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            catchPhoto(entry)
                .frame(height: 140)
                .frame(maxWidth: .infinity)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            Text(entry.isUnknownSpecies ? "Unknown Species" : entry.speciesName)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.ink)
                .lineLimit(2)

            HStack(spacing: 8) {
                metaPill(timeText(entry.caughtAt))
                if entry.quantity > 1 {
                    metaPill("×\(entry.quantity)")
                }
                if let length = CatchMeasurementConverter.lengthDisplay(cm: entry.lengthCm, system: measurementSystem) {
                    metaPill(length)
                }
                if let weight = CatchMeasurementConverter.weightDisplay(kg: entry.weightKg, system: measurementSystem) {
                    metaPill(weight)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                if let bait = entry.baitName, !bait.isEmpty {
                    Text("Bait · \(bait)")
                        .font(.system(size: 12))
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
                if let method = entry.methodName, !method.isEmpty {
                    Text("Method · \(method)")
                        .font(.system(size: 12))
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
            }
        }
        .padding(12)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    @ViewBuilder
    private func catchPhoto(_ entry: CatchEntry) -> some View {
        let illustration = FishSpeciesCatalog.illustrationAssetName(for: entry)
        ZStack {
            WorkbenchTheme.pageBackground
            if entry.hasRealPhoto {
                Button {
                    openPhotoPlayer(startingAt: entry.id)
                } label: {
                    CatchPhotoImage(
                        fileName: entry.photoFileName,
                        photoURL: entry.photoURL,
                        assetName: entry.photoAssetName,
                        contentMode: .fit
                    )
                    .padding(8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("View photo")
            } else {
                SpeciesIllustrationView(assetName: illustration, size: 88)
            }
        }
    }

    private func openPhotoPlayer(startingAt catchID: String) {
        let items = MediaPhotoItem.from(catchEntries: trip.catches)
        guard !items.isEmpty else { return }
        withAnimation(.easeInOut(duration: 0.22)) {
            photoPlayerSession = MediaPhotoPlayerSession(
                items: items,
                initialItemID: catchID
            )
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

    private func intervalList(
        intervals: [(start: Date, end: Date)],
        emptyText: String
    ) -> some View {
        Group {
            if intervals.isEmpty {
                Text(emptyText)
                    .font(.system(size: 14))
                    .foregroundStyle(WorkbenchTheme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 12)
            } else {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(Array(intervals.enumerated()), id: \.offset) { index, interval in
                            let seconds = interval.end.timeIntervalSince(interval.start)
                            HStack(spacing: 10) {
                                Text("#\(index + 1)")
                                    .font(.system(size: 12, weight: .bold, design: .rounded))
                                    .foregroundStyle(WorkbenchTheme.deepSea)
                                    .frame(width: 28, height: 28)
                                    .background(WorkbenchTheme.mint.opacity(0.25))
                                    .clipShape(Circle())

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("\(timeText(interval.start)) – \(timeText(interval.end))")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(WorkbenchTheme.ink)
                                    Text(DurationText.format(seconds))
                                        .font(.system(size: 12))
                                        .foregroundStyle(WorkbenchTheme.secondary)
                                }
                                Spacer()
                            }
                            .padding(12)
                            .background(WorkbenchTheme.pageBackground)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    }
                }
                .frame(maxHeight: 320)
            }
        }
    }

    private func timeText(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }
}
