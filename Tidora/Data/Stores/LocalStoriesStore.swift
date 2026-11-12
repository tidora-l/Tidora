import Foundation

final class LocalStoriesStore: StoriesPort {
    private let jsonStore: LocalJSONFileStore
    private let fileName = "fishing_stories.json"

    init(jsonStore: LocalJSONFileStore = LocalJSONFileStore()) {
        self.jsonStore = jsonStore
    }

    func loadStories() throws -> [FishingStory] {
        try jsonStore.read([FishingStory].self, from: fileName) ?? []
    }

    func upsertStory(_ story: FishingStory) throws {
        var stories = try loadStories()
        if let index = stories.firstIndex(where: { $0.id == story.id }) {
            stories[index] = story
        } else {
            stories.insert(story, at: 0)
        }
        try jsonStore.write(stories, to: fileName)
    }

    func deleteStory(id: String) throws {
        var stories = try loadStories()
        stories.removeAll { $0.id == id }
        try jsonStore.write(stories, to: fileName)
    }
}
