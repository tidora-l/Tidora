import Foundation

struct SocialUser: Codable, Equatable, Identifiable, Hashable {
    var id: String
    var displayName: String
}

struct FriendshipItem: Codable, Equatable, Identifiable {
    var friendshipID: String
    var status: String
    var direction: String
    var user: SocialUser
    var createdAt: Date?
    var updatedAt: Date?

    var id: String { friendshipID }

    var isAccepted: Bool { status == "accepted" }
    var isPendingIncoming: Bool { status == "pending" && direction == "incoming" }
    var isPendingOutgoing: Bool { status == "pending" && direction == "outgoing" }
}

struct BlockedUserItem: Codable, Equatable, Identifiable {
    var user: SocialUser
    var createdAt: Date?

    var id: String { user.id }
}

struct DMConversation: Codable, Equatable, Identifiable {
    var id: String
    var peer: SocialUser
    var lastMessage: String?
    var lastMessageAt: Date?
    var unreadCount: Int
}

struct DMMessage: Codable, Equatable, Identifiable {
    var id: String
    var conversationID: String
    var senderID: String
    var body: String
    var createdAt: Date
    var readAt: Date?
}

struct FishAtlasEntry: Identifiable, Equatable {
    var id: String
    var speciesID: String?
    var speciesName: String
    var catalogNumber: Int?
    var assetName: String?
    var catchCount: Int
    var bestPhotoFileName: String?
    var bestPhotoURL: String?
    var isUnlocked: Bool
    var groupTitle: String
}
