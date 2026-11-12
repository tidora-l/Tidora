import Foundation

protocol StoriesPort {
    func loadStories() throws -> [FishingStory]
    func upsertStory(_ story: FishingStory) throws
    func deleteStory(id: String) throws
}
