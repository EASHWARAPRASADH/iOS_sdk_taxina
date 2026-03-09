import Foundation

public enum MessageStatus: String, Codable {
    case sending
    case sent
    case delivered
    case read
}

public enum MessageType: String, Codable {
    case text = "TEXT"
    case audio = "VOICE"
    case question = "QUESTION"
    case answer = "ANSWER"
    case location = "LOCATION" 
}

public struct ChatMessage: Codable, Identifiable {
    public let id: String
    public let text: String?
    public let senderId: String
    public let timestamp: Date
    public var status: MessageStatus
    public var type: MessageType
    public let voiceUrl: String?
    public let voiceDuration: Double?
    
    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case text
        case senderId
        case timestamp = "createdAt"
        case status // Backend might not send this, we need to handle default
        case type
        case voiceUrl
        case voiceDuration
    }

    public init(id: String, text: String?, senderId: String, timestamp: Date, status: MessageStatus = .sent, type: MessageType = .text, voiceUrl: String? = nil, voiceDuration: Double? = nil) {
        self.id = id
        self.text = text
        self.senderId = senderId
        self.timestamp = timestamp
        self.status = status
        self.type = type
        self.voiceUrl = voiceUrl
        self.voiceDuration = voiceDuration
    }
    
    private struct SenderObject: Codable {
        let id: String
        enum CodingKeys: String, CodingKey {
            case id = "_id"
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        text = try container.decodeIfPresent(String.self, forKey: .text)
        
        // Robust senderId decoding (String or Object)
        if let idString = try? container.decode(String.self, forKey: .senderId) {
            senderId = idString
        } else if let senderObj = try? container.decode(SenderObject.self, forKey: .senderId) {
            senderId = senderObj.id
        } else {
            throw DecodingError.typeMismatch(String.self, DecodingError.Context(codingPath: container.codingPath + [CodingKeys.senderId], debugDescription: "Expected String or Object for senderId"))
        }
        
        timestamp = try container.decode(Date.self, forKey: .timestamp)
        type = try container.decode(MessageType.self, forKey: .type)
        voiceUrl = try container.decodeIfPresent(String.self, forKey: .voiceUrl)
        voiceDuration = try container.decodeIfPresent(Double.self, forKey: .voiceDuration)
        
        // Default status if missing
        status = try container.decodeIfPresent(MessageStatus.self, forKey: .status) ?? .sent
    }
}
