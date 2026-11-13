import Foundation
import SwiftData

@MainActor
final class SwiftDataWeatherSnapshotStore: WeatherSnapshotPort {
    private let modelContext: ModelContext

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
    }

    func loadSnapshot(tripID: String) throws -> WeatherSnapshotPayload? {
        let descriptor = FetchDescriptor<WeatherSnapshotRecord>(
            predicate: #Predicate { $0.tripID == tripID && $0.isDraft == false }
        )
        return try modelContext.fetch(descriptor).first?.toPayload()
    }

    func loadDraft(tripID: String) throws -> WeatherSnapshotPayload? {
        let descriptor = FetchDescriptor<WeatherSnapshotRecord>(
            predicate: #Predicate { $0.tripID == tripID && $0.isDraft == true }
        )
        return try modelContext.fetch(descriptor).first?.toPayload()
    }

    func loadAllConfirmedSnapshots() throws -> [WeatherSnapshotPayload] {
        let descriptor = FetchDescriptor<WeatherSnapshotRecord>(
            predicate: #Predicate { $0.isDraft == false }
        )
        return try modelContext.fetch(descriptor).compactMap { try? $0.toPayload() }
    }

    func upsertSnapshot(_ payload: WeatherSnapshotPayload) throws {
        let tripID = payload.tripID
        let isDraft = payload.isDraft
        let descriptor = FetchDescriptor<WeatherSnapshotRecord>(
            predicate: #Predicate { $0.tripID == tripID && $0.isDraft == isDraft }
        )
        if let existing = try modelContext.fetch(descriptor).first {
            try existing.apply(payload)
        } else {
            let record = try WeatherSnapshotRecord(payload: payload)
            modelContext.insert(record)
        }
        try modelContext.save()
    }

    func deleteDraft(tripID: String) throws {
        let descriptor = FetchDescriptor<WeatherSnapshotRecord>(
            predicate: #Predicate { $0.tripID == tripID && $0.isDraft == true }
        )
        for record in try modelContext.fetch(descriptor) {
            modelContext.delete(record)
        }
        try modelContext.save()
    }

    func deleteSnapshots(tripID: String) throws {
        let descriptor = FetchDescriptor<WeatherSnapshotRecord>(
            predicate: #Predicate { $0.tripID == tripID }
        )
        for record in try modelContext.fetch(descriptor) {
            modelContext.delete(record)
        }
        try modelContext.save()
    }
}
