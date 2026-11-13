import Foundation
import Observation

@Observable
@MainActor
final class PastTripViewModel {
    var methodName: String
    var totalMinutesText = "60"
    var catchCountText = "0"
    var spotName = ""
    var notes = ""
    var errorMessage: String?

    private let coordinator: TripSessionCoordinator
    private let catalog: FishingCatalogPort

    init(coordinator: TripSessionCoordinator, catalog: FishingCatalogPort) {
        self.coordinator = coordinator
        self.catalog = catalog
        self.methodName = catalog.lastMethodName()
    }

    func savePastTrip() throws {
        guard let minutes = Int(totalMinutesText), minutes > 0 else {
            throw TripSessionError.invalidState("Enter a valid total duration in minutes")
        }
        let catchCount = Int(catchCountText) ?? 0
        let endedAt = Date()
        let startedAt = endedAt.addingTimeInterval(TimeInterval(-minutes * 60))

        var catches: [CatchEntry] = []
        let unknownSegmentID = UUID().uuidString
        for _ in 0..<max(0, catchCount) {
            catches.append(
                CatchEntry(
                    id: UUID().uuidString,
                    speciesID: nil,
                    speciesName: "Unknown Species",
                    isUnknownSpecies: true,
                    quantity: 1,
                    lengthCm: nil,
                    weightKg: nil,
                    photoAssetName: "paper",
                    photoFileName: nil,
                    caughtAt: startedAt.addingTimeInterval(60),
                    lureSegmentID: unknownSegmentID,
                    methodName: methodName,
                    baitName: "Not Recorded",
                    baitCategoryID: nil
                )
            )
        }

        let trimmedSpot = spotName.trimmingCharacters(in: .whitespacesAndNewlines)
        let spot = trimmedSpot.isEmpty ? nil : SpotRef(id: UUID().uuidString, name: trimmedSpot)

        let trip = TripSession(
            id: UUID().uuidString,
            status: .completed,
            spot: spot,
            methodName: methodName,
            startedAt: startedAt,
            endedAt: endedAt,
            segments: [
                LureSegment(
                    id: unknownSegmentID,
                    lure: .notRecorded,
                    startedAt: startedAt,
                    endedAt: endedAt
                )
            ],
            methodSegments: [
                MethodSegment(
                    id: UUID().uuidString,
                    methodName: methodName,
                    startedAt: startedAt,
                    endedAt: endedAt
                )
            ],
            pauses: [],
            catches: catches,
            weatherNote: nil,
            tideNote: nil,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : notes,
            isPastTripEntry: true,
            hasUnknownLureTiming: true
        )

        try coordinator.addPastTrip(trip)
        catalog.saveLastMethodName(methodName)
    }
}
