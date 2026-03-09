import Foundation
import Combine

public class ChatClient: ObservableObject {
    public static let shared = ChatClient()
    
    @Published public var messages: [ChatMessage] = []
    @Published public var isConnected: Bool = false
    @Published public var isTyping: Bool = false  // Other user typing
    @Published public var typingUserName: String?
    @Published public var currentUser: User?
    @Published public var questions: [AdminQuestion] = []
    
    public private(set) var userId: String?
    public private(set) var role: String?
    private var socketManager: SocketManager?
    private var chatSessionId: String?
    private var apiClient = APIClient.shared
    
    private init() {
        // Load cached messages on startup
        self.messages = PersistenceManager.shared.load()
    }
    
    public func configure(userId: String, role: String) {
        self.userId = userId
        self.role = role
    }
    
    public var onError: ((Error) -> Void)?
    
    // MARK: - Auth
    
    /// Register a new user and auto-configure the client.
    public func register(name: String, phone: String, password: String, role: String = "CUSTOMER", completion: @escaping (Result<AuthData, Error>) -> Void) {
        apiClient.register(name: name, phone: phone, password: password, role: role) { [weak self] result in
            switch result {
            case .success(let authData):
                self?.configure(userId: authData.user.id, role: authData.user.role.rawValue)
                DispatchQueue.main.async {
                    self?.currentUser = authData.user
                }
                completion(.success(authData))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    /// Login and auto-configure the client.
    public func login(phone: String, password: String, completion: @escaping (Result<AuthData, Error>) -> Void) {
        apiClient.login(phone: phone, password: password) { [weak self] result in
            switch result {
            case .success(let authData):
                self?.configure(userId: authData.user.id, role: authData.user.role.rawValue)
                DispatchQueue.main.async {
                    self?.currentUser = authData.user
                }
                completion(.success(authData))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    // MARK: - Session Management
    
    /// Create a chat session with a driver, then connect.
    public func createSessionAndConnect(driverId: String, backendUrl: String, completion: @escaping (Result<ChatSessionResponse, Error>) -> Void) {
        guard let token = apiClient.currentToken else {
            completion(.failure(APIError.serverError("Not authenticated. Call login() first.")))
            return
        }
        
        apiClient.createSession(driverId: driverId) { [weak self] result in
            switch result {
            case .success(let session):
                self?.connect(chatSessionId: session.id, backendUrl: backendUrl, authToken: token)
                completion(.success(session))
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    /// Connect to a specific chat session.
    public func connect(chatSessionId: String, backendUrl: String, authToken: String) {
        self.chatSessionId = chatSessionId
        
        // Configure API client base URL
        apiClient.configure(baseURL: backendUrl)
        apiClient.setToken(authToken)
        
        socketManager = SocketManager()
        socketManager?.delegate = self
        socketManager?.connect(url: backendUrl, token: authToken)
    }
    
    /// Disconnect from the current session.
    public func disconnect() {
        if let sessionId = chatSessionId {
            socketManager?.leaveChat(sessionId: sessionId)
        }
        socketManager?.disconnect()
    }
    
    // MARK: - Load History
    
    /// Load chat history from the backend REST API.
    public func loadHistory(completion: ((Result<[ChatMessage], Error>) -> Void)? = nil) {
        guard let sessionId = chatSessionId else {
            completion?(.failure(APIError.serverError("No active session")))
            return
        }
        
        apiClient.getHistory(sessionId: sessionId) { [weak self] result in
            switch result {
            case .success(let historyData):
                DispatchQueue.main.async {
                    // Replace messages with server data (merge with local cache)
                    self?.messages = historyData.messages
                    PersistenceManager.shared.save(messages: historyData.messages)
                }
                completion?(.success(historyData.messages))
            case .failure(let error):
                print("Failed to load history: \(error)")
                completion?(.failure(error))
            }
        }
    }
    
    // MARK: - Sending Messages
    
    public func sendMessage(_ text: String, type: MessageType = .text) {
        guard let userId = userId, let chatSessionId = chatSessionId else { return }
        
        // Optimistic Update
        let tempId = UUID().uuidString
        let payload = ChatMessage(id: tempId, text: text, senderId: userId, timestamp: Date(), status: .sending, type: type)
        
        DispatchQueue.main.async {
            self.messages.append(payload)
            PersistenceManager.shared.save(messages: self.messages)
        }
        
        // Emit via Socket
        socketManager?.sendMessage(
            chatSessionId: chatSessionId,
            text: text,
            type: type.rawValue
        )
    }
    
    public func sendVoiceMessage(audioData: Data, duration: TimeInterval) {
        guard let _ = userId, let chatSessionId = chatSessionId, let _ = apiClient.currentToken else {
            print("ChatClient: Missing configuration for voice upload")
            return
        }
        
        // Upload via APIClient
        apiClient.uploadVoice(audioData: audioData) { [weak self] result in
            guard let self = self else { return }
            
            switch result {
            case .success(let voiceUrl):
                self.socketManager?.sendMessage(
                    chatSessionId: chatSessionId,
                    text: nil,
                    type: MessageType.audio.rawValue,
                    voiceUrl: voiceUrl,
                    voiceDuration: duration
                )
                
            case .failure(let error):
                print("Voice Upload Failed: \(error)")
                self.onError?(error)
            }
        }
    }
    
    /// Send a quick question message.
    public func sendQuestion(questionId: String, questionText: String) {
        guard let chatSessionId = chatSessionId else { return }
        
        socketManager?.sendMessage(
            chatSessionId: chatSessionId,
            text: questionText,
            type: MessageType.question.rawValue,
            questionId: questionId
        )
        
        // Also notify the driver via question_tapped event
        socketManager?.questionTapped(questionId: questionId, chatSessionId: chatSessionId)
    }
    
    /// Send a quick answer to a question (driver only).
    public func sendAnswer(questionId: String, answer: String) {
        guard let chatSessionId = chatSessionId else { return }
        
        socketManager?.sendMessage(
            chatSessionId: chatSessionId,
            text: answer,
            type: MessageType.answer.rawValue,
            questionId: questionId
        )
        
        socketManager?.answerSelected(questionId: questionId, answer: answer, chatSessionId: chatSessionId)
    }
    
    // MARK: - Typing
    
    public func sendTypingIndicator(_ isTyping: Bool) {
        guard let chatSessionId = chatSessionId else { return }
        socketManager?.sendTyping(chatSessionId: chatSessionId, isTyping: isTyping)
    }
    
    // MARK: - Read Receipts
    
    public func markMessageRead(_ messageId: String) {
        guard let chatSessionId = chatSessionId else { return }
        socketManager?.markRead(messageId: messageId, chatSessionId: chatSessionId)
    }
    
    /// Mark all messages as read (REST API).
    public func markAllRead(completion: ((Int) -> Void)? = nil) {
        guard let sessionId = chatSessionId else { return }
        apiClient.markRead(sessionId: sessionId) { result in
            if case .success(let count) = result {
                completion?(count)
            }
        }
    }
    
    // MARK: - Quick Questions
    
    /// Request admin questions from the server.
    public func loadQuestions() {
        apiClient.getActiveQuestions { [weak self] result in
            if case .success(let questions) = result {
                DispatchQueue.main.async {
                    self?.questions = questions
                }
            }
        }
    }
    
    // MARK: - Session Listing
    
    /// List all chat sessions for the current user.
    public func listSessions(completion: @escaping (Result<[ChatSessionResponse], Error>) -> Void) {
        apiClient.listSessions(completion: completion)
    }
    
    /// Get unread count for the current session.
    public func getUnreadCount(completion: @escaping (Result<Int, Error>) -> Void) {
        guard let sessionId = chatSessionId else {
            completion(.failure(APIError.serverError("No active session")))
            return
        }
        apiClient.getUnreadCount(sessionId: sessionId, completion: completion)
    }
}

// MARK: - SocketManagerDelegate

extension ChatClient: SocketManagerDelegate {
    public func socketDidConnect() {
        DispatchQueue.main.async {
            self.isConnected = true
            // Join the specific chat room
            if let sessionId = self.chatSessionId {
                self.socketManager?.joinChat(sessionId: sessionId)
            }
            // Load chat history from REST API
            self.loadHistory()
            // Load admin questions
            self.loadQuestions()
        }
    }
    
    public func socketDidDisconnect(reason: String) {
        DispatchQueue.main.async {
            self.isConnected = false
        }
    }
    
    public func socketDidReceiveMessage(_ message: ChatMessage) {
        DispatchQueue.main.async {
            // 1. Avoid exact ID duplicates
            if self.messages.contains(where: { $0.id == message.id }) { return }
            
            // 2. Handle optimistic updates:
            // If this is *my* message, look for a pending message with matching text/type to replace
            if message.senderId == self.userId,
               let pendingIdx = self.messages.lastIndex(where: {
                   $0.status == .sending &&
                   $0.text == message.text &&
                   $0.type == message.type
               }) {
                print("ChatClient: Replaced pending message with server confirmed message")
                self.messages[pendingIdx] = message
                PersistenceManager.shared.save(messages: self.messages)
                return
            }
            
            // 3. Append new message
            self.messages.append(message)
            PersistenceManager.shared.save(messages: self.messages)
        }
    }
    
    public func socketDidReceiveError(_ error: String) {
        print("Socket Error: \(error)")
    }
    
    public func socketDidConfirmMessage(messageId: String) {
        DispatchQueue.main.async {
            // Find the most recent "sending" message and update its status
            if let idx = self.messages.lastIndex(where: { $0.status == .sending }) {
                self.messages[idx].status = .sent
                PersistenceManager.shared.save(messages: self.messages)
            }
        }
    }
    
    public func socketDidReceiveMessageRead(messageId: String, readBy: String, readAt: Date?) {
        DispatchQueue.main.async {
            if let idx = self.messages.firstIndex(where: { $0.id == messageId }) {
                self.messages[idx].status = .read
                PersistenceManager.shared.save(messages: self.messages)
            }
        }
    }
    
    public func socketDidReceiveTyping(userId: String, userName: String, isTyping: Bool) {
        DispatchQueue.main.async {
            self.isTyping = isTyping
            self.typingUserName = isTyping ? userName : nil
        }
    }
    
    public func socketDidReceiveUserJoined(userId: String, userName: String, userRole: String) {
        print("User joined: \(userName) (\(userRole))")
    }
    
    public func socketDidReceiveUserLeft(userId: String, userName: String, userRole: String) {
        print("User left: \(userName) (\(userRole))")
    }
}
