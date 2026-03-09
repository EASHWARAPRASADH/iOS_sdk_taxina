import Foundation

/// Generic API response wrapper matching the backend format:
/// `{ success: Bool, message: String?, data: T? }`
public struct APIResponse<T: Decodable>: Decodable {
    public let success: Bool
    public let message: String?
    public let data: T?
}

/// Auth response: `{ user: User, token: String }`
public struct AuthData: Decodable {
    public let user: User
    public let token: String
}

/// Chat history response from GET /api/chat/history/:sessionId
public struct ChatHistoryData: Decodable {
    public let chatSession: ChatSessionResponse
    public let messages: [ChatMessage]
    public let totalMessages: Int
}

/// Unread count response
public struct UnreadCountData: Decodable {
    public let unreadCount: Int
}

/// Mark read response
public struct MarkReadData: Decodable {
    public let markedCount: Int
}

/// Voice upload response
public struct VoiceUploadData: Decodable {
    public let voiceUrl: String
    public let filename: String?
    public let size: Int?
}
