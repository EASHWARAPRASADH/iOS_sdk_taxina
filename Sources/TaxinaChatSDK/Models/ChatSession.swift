import Foundation

/// Chat session model matching the backend ChatSession schema.
public struct ChatSessionResponse: Codable, Identifiable {
    public let id: String
    public let passengerId: ParticipantInfo?
    public let driverId: ParticipantInfo?
    public let status: ChatStatus
    public let lastMessageAt: Date?
    public let messageCount: Int?
    public let createdAt: Date?
    public let updatedAt: Date?
    
    public enum ChatStatus: String, Codable {
        case active = "ACTIVE"
        case closed = "CLOSED"
    }
    
    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case passengerId
        case driverId
        case status
        case lastMessageAt
        case messageCount
        case createdAt
        case updatedAt
    }
    
    public init(id: String, passengerId: ParticipantInfo?, driverId: ParticipantInfo?, status: ChatStatus, lastMessageAt: Date? = nil, messageCount: Int? = nil, createdAt: Date? = nil, updatedAt: Date? = nil) {
        self.id = id
        self.passengerId = passengerId
        self.driverId = driverId
        self.status = status
        self.lastMessageAt = lastMessageAt
        self.messageCount = messageCount
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

/// Participant info — when backend populates passengerId/driverId, it returns { _id, name }
public struct ParticipantInfo: Codable {
    public let id: String
    public let name: String?
    
    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case name
    }
    
    public init(from decoder: Decoder) throws {
        let container = try? decoder.container(keyedBy: CodingKeys.self)
        if let container = container, let id = try? container.decode(String.self, forKey: .id) {
            self.id = id
            self.name = try? container.decodeIfPresent(String.self, forKey: .name)
        } else {
            // If it's just a plain string (ObjectId not populated)
            let singleValue = try decoder.singleValueContainer()
            self.id = try singleValue.decode(String.self)
            self.name = nil
        }
    }
}
