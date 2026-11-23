import Foundation
import Observation

@Observable
@MainActor
final class StoriesViewModel {
    private(set) var stories: [FishingStory] = []
    private(set) var errorMessage: String?

    var draftTitle = ""
    var draftBody = ""
    var draftSpecies = ""
    var draftLocation = ""

    private let storiesStore: StoriesPort

    init(storiesStore: StoriesPort) {
        self.storiesStore = storiesStore
    }

    var canPublish: Bool {
        !draftTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !draftBody.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func onAppear() {
        refresh(force: false)
    }

    func refresh(force: Bool = true) {
        let gate = DataFreshnessGate.shared
        guard gate.begin(
            .stories,
            ttl: DataFreshnessGate.TTL.stories,
            force: force || stories.isEmpty
        ) else {
            return
        }
        do {
            stories = try storiesStore.loadStories().sorted { $0.createdAt > $1.createdAt }
            errorMessage = nil
            gate.end(.stories, success: true)
        } catch {
            gate.end(.stories, success: false)
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }

    func resetDraft() {
        draftTitle = ""
        draftBody = ""
        draftSpecies = ""
        draftLocation = ""
    }

    func publishDraft() -> Bool {
        let title = draftTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let body = draftBody.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, !body.isEmpty else { return false }

        let story = FishingStory(
            title: title,
            body: body,
            speciesHint: draftSpecies.nilIfBlank,
            locationHint: draftLocation.nilIfBlank
        )

        do {
            try storiesStore.upsertStory(story)
            resetDraft()
            DataFreshnessGate.shared.invalidate(.stories)
            refresh(force: true)
            return true
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
            return false
        }
    }

    func deleteStory(_ story: FishingStory) {
        do {
            try storiesStore.deleteStory(id: story.id)
            DataFreshnessGate.shared.invalidate(.stories)
            refresh(force: true)
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }
}

private extension String {
    var nilIfBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
