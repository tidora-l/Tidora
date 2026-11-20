import Foundation

private struct SocialUsersDTO: Decodable {
    var users: [SocialUser]
}

private struct SocialFriendsDTO: Decodable {
    var friends: [FriendshipItem]
}

private struct SocialBlocksDTO: Decodable {
    var blocks: [BlockedUserItem]
}

private struct SocialReportDTO: Decodable {
    var reportID: String
}

private struct SocialConversationsDTO: Decodable {
    var conversations: [DMConversation]
}

private struct SocialConversationDTO: Decodable {
    var conversation: DMConversationOpen
}

struct DMConversationOpen: Decodable, Equatable {
    var id: String
    var peer: SocialUser?
}

struct SocialMessagesPayload: Decodable {
    var conversationID: String
    var peer: SocialUser?
    var messages: [DMMessage]
}

private struct SocialMessageDTO: Decodable {
    var message: DMMessage
}

private struct FriendRequestBody: Encodable {
    var userID: String
}

private struct ReportBody: Encodable {
    var userID: String
    var reason: String
    var details: String?
    var alsoBlock: Bool?
}

private struct MessageBody: Encodable {
    var body: String
}

final class SocialRemote {
    private let apiClient: APIClient
    private let encoder: JSONEncoder

    init(apiClient: APIClient) {
        self.apiClient = apiClient
        encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
    }

    func searchUsers(query: String) async throws -> [SocialUser] {
        let endpoint = APIEndpoint(
            path: "/api/social/users/search",
            method: .get,
            queryItems: [URLQueryItem(name: "q", value: query)]
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<SocialUsersDTO>.self)
        return envelope.data.users
    }

    func listFriends() async throws -> [FriendshipItem] {
        let endpoint = APIEndpoint(path: "/api/social/friends", method: .get)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<SocialFriendsDTO>.self)
        return envelope.data.friends
    }

    func requestFriend(userID: String) async throws -> [FriendshipItem] {
        let body = try encoder.encode(FriendRequestBody(userID: userID))
        let endpoint = APIEndpoint(path: "/api/social/friends", method: .post, body: body)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<SocialFriendsDTO>.self)
        return envelope.data.friends
    }

    func acceptFriend(friendshipID: String) async throws -> [FriendshipItem] {
        let endpoint = APIEndpoint(
            path: "/api/social/friends/\(friendshipID)/accept",
            method: .post
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<SocialFriendsDTO>.self)
        return envelope.data.friends
    }

    func declineFriend(friendshipID: String) async throws -> [FriendshipItem] {
        let endpoint = APIEndpoint(
            path: "/api/social/friends/\(friendshipID)/decline",
            method: .post
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<SocialFriendsDTO>.self)
        return envelope.data.friends
    }

    func removeFriend(friendshipID: String) async throws -> [FriendshipItem] {
        let endpoint = APIEndpoint(
            path: "/api/social/friends/\(friendshipID)/remove",
            method: .post
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<SocialFriendsDTO>.self)
        return envelope.data.friends
    }

    func listBlocks() async throws -> [BlockedUserItem] {
        let endpoint = APIEndpoint(path: "/api/social/blocks", method: .get)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<SocialBlocksDTO>.self)
        return envelope.data.blocks
    }

    func block(userID: String) async throws -> [BlockedUserItem] {
        let body = try encoder.encode(FriendRequestBody(userID: userID))
        let endpoint = APIEndpoint(path: "/api/social/blocks", method: .post, body: body)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<SocialBlocksDTO>.self)
        return envelope.data.blocks
    }

    func unblock(userID: String) async throws -> [BlockedUserItem] {
        let endpoint = APIEndpoint(
            path: "/api/social/blocks/\(userID)/unblock",
            method: .post
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<SocialBlocksDTO>.self)
        return envelope.data.blocks
    }

    func report(
        userID: String,
        reason: String,
        details: String?,
        alsoBlock: Bool = true
    ) async throws {
        let body = try encoder.encode(
            ReportBody(
                userID: userID,
                reason: reason,
                details: details,
                alsoBlock: alsoBlock
            )
        )
        let endpoint = APIEndpoint(path: "/api/social/reports", method: .post, body: body)
        _ = try await apiClient.send(endpoint, as: APIEnvelope<SocialReportDTO>.self)
    }

    func listConversations() async throws -> [DMConversation] {
        let endpoint = APIEndpoint(path: "/api/social/conversations", method: .get)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<SocialConversationsDTO>.self)
        return envelope.data.conversations
    }

    func openConversation(userID: String) async throws -> DMConversationOpen {
        let body = try encoder.encode(FriendRequestBody(userID: userID))
        let endpoint = APIEndpoint(path: "/api/social/conversations", method: .post, body: body)
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<SocialConversationDTO>.self)
        return envelope.data.conversation
    }

    func listMessages(conversationID: String) async throws -> SocialMessagesPayload {
        let endpoint = APIEndpoint(
            path: "/api/social/conversations/\(conversationID)/messages",
            method: .get
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<SocialMessagesPayload>.self)
        return envelope.data
    }

    func sendMessage(conversationID: String, text: String) async throws -> DMMessage {
        let body = try encoder.encode(MessageBody(body: text))
        let endpoint = APIEndpoint(
            path: "/api/social/conversations/\(conversationID)/messages",
            method: .post,
            body: body
        )
        let envelope = try await apiClient.send(endpoint, as: APIEnvelope<SocialMessageDTO>.self)
        return envelope.data.message
    }
}
