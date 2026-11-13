import Foundation

protocol WeatherSnapshotPort {
    func loadSnapshot(tripID: String) throws -> WeatherSnapshotPayload?
    func loadDraft(tripID: String) throws -> WeatherSnapshotPayload?
    func loadAllConfirmedSnapshots() throws -> [WeatherSnapshotPayload]
    func upsertSnapshot(_ payload: WeatherSnapshotPayload) throws
    func deleteDraft(tripID: String) throws
    func deleteSnapshots(tripID: String) throws
}
