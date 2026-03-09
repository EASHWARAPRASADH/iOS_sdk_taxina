import Foundation
import SocketIO

/// Protocol for receiving Socket.IO events
public protocol SocketManagerDelegate: AnyObject {
    func socketDidConnect()
    func socketDidDisconnect(reason: String)
    func socketDidReceiveMessage(_ message: ChatMessage)
    func socketDidReceiveError(_ error: String)
    
    // Message confirmation events
    func socketDidConfirmMessage(messageId: String)
    func socketDidReceiveMessageRead(messageId: String, readBy: String, readAt: Date?)
    
    // Typing indicator
    func socketDidReceiveTyping(userId: String, userName: String, isTyping: Bool)
    
    // Presence events
    func socketDidReceiveUserJoined(userId: String, userName: String, userRole: String)
    func socketDidReceiveUserLeft(userId: String, userName: String, userRole: String)
    
    // Quick questions
    func socketDidReceiveAdminQuestions(_ questions: [[String: Any]])
    func socketDidReceiveCustomerQuestion(question: [String: Any], askedBy: String, askedByName: String)
    func socketDidReceiveDriverAnswer(questionId: String, answer: String, answeredBy: String, answeredByName: String)
}

/// Default implementations so delegate methods are optional
public extension SocketManagerDelegate {
    func socketDidConfirmMessage(messageId: String) {}
    func socketDidReceiveMessageRead(messageId: String, readBy: String, readAt: Date?) {}
    func socketDidReceiveTyping(userId: String, userName: String, isTyping: Bool) {}
    func socketDidReceiveUserJoined(userId: String, userName: String, userRole: String) {}
    func socketDidReceiveUserLeft(userId: String, userName: String, userRole: String) {}
    func socketDidReceiveAdminQuestions(_ questions: [[String: Any]]) {}
    func socketDidReceiveCustomerQuestion(question: [String: Any], askedBy: String, askedByName: String) {}
    func socketDidReceiveDriverAnswer(questionId: String, answer: String, answeredBy: String, answeredByName: String) {}
}

public class SocketManager: ObservableObject {
    private var manager: SocketManagerSpec?
    private var socket: SocketIOClient?
    
    public weak var delegate: SocketManagerDelegate?
    @Published public var isConnected = false
    public private(set) var backendUrl: String?
    public private(set) var authToken: String?
    
    public init() {}
    
    public func connect(url: String, token: String, query: [String: String]? = nil, debug: Bool = false) {
        self.backendUrl = url
        self.authToken = token
        
        guard let socketURL = URL(string: url) else {
            delegate?.socketDidReceiveError("Invalid URL: \(url)")
            return
        }
        
        var connectParams: [String: Any] = ["auth": ["token": token]]
        
        if let query = query {
            connectParams["query"] = query
        }
        
        let config: SocketIOClientConfiguration = [
            .log(debug),
            .compress,
            .connectParams(["token": token]),
            .extraHeaders(["Authorization": "Bearer \(token)"]),
            .reconnects(true),
            .reconnectAttempts(5),
            .reconnectWait(1)
        ]
        
        self.manager = SocketIO.SocketManager(socketURL: socketURL, config: config)
        self.socket = manager?.defaultSocket
        
        setupEventListeners()
        
        socket?.connect()
    }
    
    public func disconnect() {
        socket?.disconnect()
    }
    
    private func setupEventListeners() {
        guard let socket = socket else { return }
        
        // ── Connection Events ──
        
        socket.on(clientEvent: .connect) { [weak self] data, ack in
            print("Socket connected")
            self?.isConnected = true
            self?.delegate?.socketDidConnect()
        }
        
        socket.on(clientEvent: .disconnect) { [weak self] data, ack in
            let reason = data.first as? String ?? "Unknown reason"
            print("Socket disconnected: \(reason)")
            self?.isConnected = false
            self?.delegate?.socketDidDisconnect(reason: reason)
        }
        
        socket.on(clientEvent: .error) { [weak self] data, ack in
            let error = data.first as? String ?? "Unknown error"
            print("Socket error: \(error)")
            self?.delegate?.socketDidReceiveError(error)
        }
        
        // ── Message Events ──
        
        socket.on("new_message") { [weak self] data, ack in
            guard let self = self, let dict = data.first as? [String: Any] else { return }
            
            do {
                let jsonData = try JSONSerialization.data(withJSONObject: dict)
                let decoder = JSONDecoder()
                decoder.dateDecodingStrategy = .custom { decoder in
                    let container = try decoder.singleValueContainer()
                    let dateString = try container.decode(String.self)
                    let formatter = ISO8601DateFormatter()
                    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                    if let date = formatter.date(from: dateString) { return date }
                    formatter.formatOptions = [.withInternetDateTime]
                    if let date = formatter.date(from: dateString) { return date }
                    throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date: \(dateString)")
                }
                let message = try decoder.decode(ChatMessage.self, from: jsonData)
                self.delegate?.socketDidReceiveMessage(message)
            } catch {
                print("Failed to decode message: \(error)")
                self.delegate?.socketDidReceiveError("Message decoding failed: \(error.localizedDescription)")
            }
        }
        
        // Message sent confirmation: { messageId, success }
        socket.on("message_sent") { [weak self] data, ack in
            guard let dict = data.first as? [String: Any],
                  let messageId = dict["messageId"] as? String else { return }
            self?.delegate?.socketDidConfirmMessage(messageId: messageId)
        }
        
        // Message read: { messageId, readBy, readAt }
        socket.on("message_read") { [weak self] data, ack in
            guard let dict = data.first as? [String: Any],
                  let messageId = dict["messageId"] as? String,
                  let readBy = dict["readBy"] as? String else { return }
            let readAt: Date? = nil // parse if needed
            self?.delegate?.socketDidReceiveMessageRead(messageId: messageId, readBy: readBy, readAt: readAt)
        }
        
        // Message error
        socket.on("message_error") { [weak self] data, ack in
            if let dict = data.first as? [String: Any], let message = dict["message"] as? String {
                self?.delegate?.socketDidReceiveError(message)
            }
        }
        
        // ── Typing Indicator ──
        
        socket.on("typing") { [weak self] data, ack in
            guard let dict = data.first as? [String: Any],
                  let userId = dict["userId"] as? String,
                  let userName = dict["userName"] as? String,
                  let isTyping = dict["isTyping"] as? Bool else { return }
            self?.delegate?.socketDidReceiveTyping(userId: userId, userName: userName, isTyping: isTyping)
        }
        
        // ── Presence Events ──
        
        socket.on("user_joined") { [weak self] data, ack in
            guard let dict = data.first as? [String: Any],
                  let userId = dict["userId"] as? String,
                  let userName = dict["userName"] as? String,
                  let userRole = dict["userRole"] as? String else { return }
            self?.delegate?.socketDidReceiveUserJoined(userId: userId, userName: userName, userRole: userRole)
        }
        
        socket.on("user_left") { [weak self] data, ack in
            guard let dict = data.first as? [String: Any],
                  let userId = dict["userId"] as? String,
                  let userName = dict["userName"] as? String,
                  let userRole = dict["userRole"] as? String else { return }
            self?.delegate?.socketDidReceiveUserLeft(userId: userId, userName: userName, userRole: userRole)
        }
        
        // ── Quick Questions ──
        
        socket.on("admin_questions") { [weak self] data, ack in
            guard let dict = data.first as? [String: Any],
                  let questions = dict["questions"] as? [[String: Any]] else { return }
            self?.delegate?.socketDidReceiveAdminQuestions(questions)
        }
        
        socket.on("customer_asked_question") { [weak self] data, ack in
            guard let dict = data.first as? [String: Any],
                  let question = dict["question"] as? [String: Any],
                  let askedBy = dict["askedBy"] as? String,
                  let askedByName = dict["askedByName"] as? String else { return }
            self?.delegate?.socketDidReceiveCustomerQuestion(question: question, askedBy: askedBy, askedByName: askedByName)
        }
        
        socket.on("driver_answered") { [weak self] data, ack in
            guard let dict = data.first as? [String: Any],
                  let questionId = dict["questionId"] as? String,
                  let answer = dict["answer"] as? String,
                  let answeredBy = dict["answeredBy"] as? String,
                  let answeredByName = dict["answeredByName"] as? String else { return }
            self?.delegate?.socketDidReceiveDriverAnswer(questionId: questionId, answer: answer, answeredBy: answeredBy, answeredByName: answeredByName)
        }
        
        // Messages loaded (via socket history request)
        socket.on("messages_loaded") { [weak self] data, ack in
            guard let self = self, let dict = data.first as? [String: Any],
                  let messagesArray = dict["messages"] as? [[String: Any]] else { return }
            
            for msgDict in messagesArray {
                do {
                    let jsonData = try JSONSerialization.data(withJSONObject: msgDict)
                    let decoder = JSONDecoder()
                    decoder.dateDecodingStrategy = .custom { decoder in
                        let container = try decoder.singleValueContainer()
                        let dateString = try container.decode(String.self)
                        let formatter = ISO8601DateFormatter()
                        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                        if let date = formatter.date(from: dateString) { return date }
                        formatter.formatOptions = [.withInternetDateTime]
                        if let date = formatter.date(from: dateString) { return date }
                        throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date: \(dateString)")
                    }
                    let message = try decoder.decode(ChatMessage.self, from: jsonData)
                    self.delegate?.socketDidReceiveMessage(message)
                } catch {
                    print("Failed to decode loaded message: \(error)")
                }
            }
        }
    }
    
    // MARK: - Sending Events
    
    public func joinChat(sessionId: String) {
        socket?.emit("join_chat", ["chatSessionId": sessionId])
    }
    
    public func leaveChat(sessionId: String) {
        socket?.emit("leave_chat", ["chatSessionId": sessionId])
    }
    
    public func checkActive() {
        if socket?.status == .connected {
             print("Socket is active")
        } else {
             print("Socket is NOT connected: \(String(describing: socket?.status))")
        }
    }
    
    public func sendMessage(chatSessionId: String, text: String?, type: String = "TEXT", voiceUrl: String? = nil, voiceDuration: Double? = nil, questionId: String? = nil) {
        guard let socket = manager?.defaultSocket, socket.status == .connected else {
            print("SocketManager: Socket not connected")
            return
        }
        
        var payload: [String: Any] = [
            "chatSessionId": chatSessionId,
            "type": type
        ]
        
        if let text = text {
            payload["text"] = text
        }
        
        if let voiceUrl = voiceUrl {
            payload["voiceUrl"] = voiceUrl
        }
        
        if let voiceDuration = voiceDuration {
            payload["voiceDuration"] = voiceDuration
        }
        
        if let questionId = questionId {
            payload["questionId"] = questionId
        }
        
        print("SocketManager: Sending message \(payload)")
        socket.emit("send_message", payload)
    }
    
    public func markRead(messageId: String, chatSessionId: String) {
        socket?.emit("mark_read", ["messageId": messageId, "chatSessionId": chatSessionId])
    }
    
    // MARK: - Typing Indicator
    
    public func sendTyping(chatSessionId: String, isTyping: Bool) {
        socket?.emit("typing", ["chatSessionId": chatSessionId, "isTyping": isTyping])
    }
    
    // MARK: - Quick Questions
    
    public func requestAdminQuestions() {
        socket?.emit("get_admin_questions")
    }
    
    public func questionTapped(questionId: String, chatSessionId: String) {
        socket?.emit("question_tapped", ["questionId": questionId, "chatSessionId": chatSessionId])
    }
    
    public func answerSelected(questionId: String, answer: String, chatSessionId: String) {
        socket?.emit("answer_selected", ["questionId": questionId, "answer": answer, "chatSessionId": chatSessionId])
    }
    
    public func requestDriverAnswers(questionId: String) {
        socket?.emit("driver_get_answers", ["questionId": questionId])
    }
    
    // MARK: - History via Socket
    
    public func requestMessages(chatSessionId: String, limit: Int = 50) {
        socket?.emit("get_messages", ["chatSessionId": chatSessionId, "limit": limit])
    }
}
