import Foundation

final class LocalAIChatStore: AIChatPort {
    private let jsonStore: LocalJSONFileStore
    private let fileName = "ai_chat_messages.json"

    init(jsonStore: LocalJSONFileStore? = nil) {
        self.jsonStore = jsonStore ?? LocalJSONFileStore()
    }

    func loadMessages() throws -> [FishingChatMessageItem] {
        let messages = try jsonStore.read([FishingChatMessageItem].self, from: fileName) ?? []
        return messages.sorted { $0.createdAt < $1.createdAt }
    }

    func replaceAllMessages(_ messages: [FishingChatMessageItem]) throws {
        let sorted = messages.sorted { $0.createdAt < $1.createdAt }
        try jsonStore.write(sorted, to: fileName)
    }

    func appendMessage(_ message: FishingChatMessageItem) throws {
        var messages = try loadMessages()
        if let index = messages.firstIndex(where: { $0.id == message.id }) {
            messages[index] = message
        } else {
            messages.append(message)
        }
        try replaceAllMessages(messages)
    }
}
