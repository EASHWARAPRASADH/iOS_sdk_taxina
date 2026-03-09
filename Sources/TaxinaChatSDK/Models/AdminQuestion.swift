import Foundation

/// Admin question model matching the backend AdminQuestion schema.
/// These are pre-configured quick questions with suggested answers.
public struct AdminQuestion: Codable, Identifiable {
    public let id: String
    public let questionText: String
    public let answers: [String]
    public let category: String?
    public let priority: Int?
    
    enum CodingKeys: String, CodingKey {
        case id = "_id"
        case questionText
        case answers
        case category
        case priority
    }
    
    public init(id: String, questionText: String, answers: [String], category: String? = nil, priority: Int? = nil) {
        self.id = id
        self.questionText = questionText
        self.answers = answers
        self.category = category
        self.priority = priority
    }
}
