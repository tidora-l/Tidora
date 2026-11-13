import Foundation

protocol AIChatPort {
    func loadMessages() throws -> [FishingChatMessageItem]
    func replaceAllMessages(_ messages: [FishingChatMessageItem]) throws
    func appendMessage(_ message: FishingChatMessageItem) throws
}
