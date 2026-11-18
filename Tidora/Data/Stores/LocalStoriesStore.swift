import Foundation

final class LocalStoriesStore: StoriesPort {
    private let jsonStore: LocalJSONFileStore
    private let fileName = "fishing_stories.json"

    init(jsonStore: LocalJSONFileStore? = nil) {
        self.jsonStore = jsonStore ?? LocalJSONFileStore()
    }

    func loadStories() throws -> [FishingStory] {
        try jsonStore.read([FishingStory].self, from: fileName) ?? []
    }

    func upsertStory(_ story: FishingStory) throws {
        var stories = try loadStories()
        var next = story
        next.updatedAt = Date()
        if let index = stories.firstIndex(where: { $0.id == next.id }) {
            stories[index] = next
        } else {
            stories.insert(next, at: 0)
        }
        try jsonStore.write(stories, to: fileName)
    }

    func replaceAllStories(_ stories: [FishingStory]) throws {
        try jsonStore.write(stories, to: fileName)
    }

    func deleteStory(id: String) throws {
        var stories = try loadStories()
        stories.removeAll { $0.id == id }
        try jsonStore.write(stories, to: fileName)
    }
}
