import Foundation

internal class PersistenceManager {
    static let shared = PersistenceManager()
    private let fileName = "chat_history.json"
    
    private init() {}
    
    private var fileURL: URL? {
        guard let documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first else { return nil }
        return documentsDirectory.appendingPathComponent(fileName)
    }
    
    func save(messages: [ChatMessage]) {
        guard let url = fileURL else { return }
        
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(messages)
            try data.write(to: url)
            // print("Saved \(messages.count) messages to disk.")
        } catch {
            print("Failed to save messages: \(error)")
        }
    }
    
    func load() -> [ChatMessage] {
        guard let url = fileURL else { return [] }
        
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let messages = try decoder.decode([ChatMessage].self, from: data)
            print("Loaded \(messages.count) messages from disk.")
            return messages
        } catch {
            // print("Failed to load messages (might be first run): \(error)")
            return []
        }
    }
}
