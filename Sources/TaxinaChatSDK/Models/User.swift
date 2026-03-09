import Foundation

/// User model matching the backend User schema.
public struct User: Codable, Identifiable {
    public let id: String
    public let name: String
    public let phone: String
    public let role: UserRole
    public let isOnline: Bool?
    public let createdAt: Date?
    
    enum CodingKeys: String, CodingKey {
        case id
        case name
        case phone
        case role
        case isOnline
        case createdAt
    }
    
    public init(id: String, name: String, phone: String, role: UserRole, isOnline: Bool? = nil, createdAt: Date? = nil) {
        self.id = id
        self.name = name
        self.phone = phone
        self.role = role
        self.isOnline = isOnline
        self.createdAt = createdAt
    }
    
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // Backend sends `id` or `_id` depending on context
        if let id = try container.decodeIfPresent(String.self, forKey: .id) {
            self.id = id
        } else {
            self.id = UUID().uuidString
        }
        self.name = try container.decode(String.self, forKey: .name)
        self.phone = try container.decode(String.self, forKey: .phone)
        self.role = try container.decode(UserRole.self, forKey: .role)
        self.isOnline = try container.decodeIfPresent(Bool.self, forKey: .isOnline)
        self.createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt)
    }
}

public enum UserRole: String, Codable {
    case admin = "ADMIN"
    case customer = "CUSTOMER"
    case driver = "DRIVER"
}
