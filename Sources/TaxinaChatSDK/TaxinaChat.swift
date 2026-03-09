import SwiftUI

/// Delegate protocol for host app interactions.
public protocol TaxinaChatDelegate: AnyObject {
    func taxinaChatDidRequestCall(_ chat: TaxinaChat)

    func taxinaChatDidRequestLocationShare(_ chat: TaxinaChat)
    func taxinaChatDidRequestVoiceRecord(_ chat: TaxinaChat)
    func taxinaChat(_ chat: TaxinaChat, didFailWithError error: Error)
    
    // Optional: typing and question callbacks
    func taxinaChat(_ chat: TaxinaChat, otherUserIsTyping isTyping: Bool, userName: String?)
    func taxinaChat(_ chat: TaxinaChat, didReceiveQuestions questions: [AdminQuestion])
}

/// Default implementations for optional delegate methods.
public extension TaxinaChatDelegate {
    func taxinaChat(_ chat: TaxinaChat, otherUserIsTyping isTyping: Bool, userName: String?) {}
    func taxinaChat(_ chat: TaxinaChat, didReceiveQuestions questions: [AdminQuestion]) {}
}

/// Main facade for the TaxinaChatSDK.
/// Use `TaxinaChat.shared` to configure, login, connect, and launch the chat UI.
public class TaxinaChat {
    public static let shared = TaxinaChat()
    
    public weak var delegate: TaxinaChatDelegate?
    
    private let client = ChatClient.shared
    private let apiClient = APIClient.shared
    
    private init() {
        client.onError = { [weak self] error in
            guard let self = self else { return }
            self.delegate?.taxinaChat(self, didFailWithError: error)
        }
    }
    
    // MARK: - Configuration (Legacy)
    
    /// Configure with a known user ID (if already authenticated).
    public func configure(userId: String, role: String) {
        client.configure(userId: userId, role: role)
    }
    
    // MARK: - Authentication
    
    /// Register a new user.
    public func register(name: String, phone: String, password: String, role: String = "CUSTOMER", backendUrl: String, completion: @escaping (Result<AuthData, Error>) -> Void) {
        apiClient.configure(baseURL: backendUrl)
        client.register(name: name, phone: phone, password: password, role: role, completion: completion)
    }
    
    /// Login with phone and password.
    public func login(phone: String, password: String, backendUrl: String, completion: @escaping (Result<AuthData, Error>) -> Void) {
        apiClient.configure(baseURL: backendUrl)
        client.login(phone: phone, password: password, completion: completion)
    }
    
    // MARK: - Connection
    
    /// Connect using a known ride/session ID and auth token (manual setup).
    public func connect(rideId: String, backendUrl: String, authToken: String) {
        apiClient.configure(baseURL: backendUrl)
        apiClient.setToken(authToken)
        client.connect(chatSessionId: rideId, backendUrl: backendUrl, authToken: authToken)
    }
    
    /// Create a new chat session with a driver and connect (requires prior login).
    public func createSessionAndConnect(driverId: String, backendUrl: String, completion: @escaping (Result<ChatSessionResponse, Error>) -> Void) {
        apiClient.configure(baseURL: backendUrl)
        client.createSessionAndConnect(driverId: driverId, backendUrl: backendUrl, completion: completion)
    }
    
    /// Disconnect from the current session.
    public func disconnect() {
        client.disconnect()
    }
    
    // MARK: - View
    
    /// Create the chat SwiftUI view.
    @ViewBuilder
    public func makeView(driverDetails: DriverDetails? = nil) -> some View {
        ChatView(driverDetails: driverDetails)
    }
    
    // MARK: - Delegate Actions (called by ChatView)
    
    internal func requestCall() {
        delegate?.taxinaChatDidRequestCall(self)
    }
    

    
    internal func requestLocationShare() {
        delegate?.taxinaChatDidRequestLocationShare(self)
    }
    
    internal func requestVoiceRecord() {
        delegate?.taxinaChatDidRequestVoiceRecord(self)
    }
}
