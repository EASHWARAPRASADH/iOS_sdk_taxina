import Foundation

/// Protocol for receiving WebSocket events
internal protocol WebSocketManagerDelegate: AnyObject {
    func webSocketDidConnect()
    func webSocketDidDisconnect(error: Error?)
    func webSocketDidReceive(text: String)
    func webSocketDidReceive(data: Data)
}

/// Manages the WebSocket connection using URLSessionWebSocketTask
internal class WebSocketManager: NSObject {
    
    private let request: URLRequest
    private var webSocketTask: URLSessionWebSocketTask?
    private let session: URLSession
    
    internal weak var delegate: WebSocketManagerDelegate?
    internal var isConnected: Bool = false
    
    // Resilience
    private var isIntentionalDisconnect: Bool = false
    private var retryAttempt: Int = 0
    private let maxRetries: Int = 5
    
    init(request: URLRequest) {
        self.request = request
        self.session = URLSession(configuration: .default)
        super.init()
    }
    
    internal func connect() {
        guard !isConnected else { return }
        isIntentionalDisconnect = false
        
        webSocketTask = session.webSocketTask(with: request)
        webSocketTask?.resume()
        
        ping()
        receiveMessage()
    }
    
    internal func disconnect() {
        isIntentionalDisconnect = true
        webSocketTask?.cancel(with: .goingAway, reason: nil)
        webSocketTask = nil
        isConnected = false
        // No delegate callback needed for manual disconnect usually, but depends on contract.
        // delegate?.webSocketDidDisconnect(error: nil)
    }
    
    private func scheduleReconnect() {
        guard !isIntentionalDisconnect, retryAttempt < maxRetries else { return }
        
        let delay = pow(2.0, Double(retryAttempt)) // Exponential: 1, 2, 4, 8...
        print("WebSocket disconnected. Reconnecting in \(delay)s (Attempt \(retryAttempt + 1)/\(maxRetries))")
        
        DispatchQueue.global().asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.retryAttempt += 1
            self?.connect()
        }
    }
    
    internal func send(text: String) {
        let message = URLSessionWebSocketTask.Message.string(text)
        webSocketTask?.send(message) { [weak self] error in
            if let error = error {
                print("WebSocket sending error: \(error)")
                self?.handleError(error)
            }
        }
    }
    
    private func receiveMessage() {
        webSocketTask?.receive { [weak self] result in
            guard let self = self else { return }
            
            switch result {
            case .failure(let error):
                self.handleError(error)
            case .success(let message):
                switch message {
                case .string(let text):
                    self.delegate?.webSocketDidReceive(text: text)
                case .data(let data):
                    self.delegate?.webSocketDidReceive(data: data)
                @unknown default:
                    break
                }
                
                // Continue receiving
                self.receiveMessage()
            }
        }
    }
    
    private func ping() {
        webSocketTask?.sendPing { [weak self] error in
            guard let self = self else { return }
            if let error = error {
                 self.handleError(error)
            } else {
                if !self.isConnected {
                    self.isConnected = true
                    self.retryAttempt = 0 // Reset on success
                    self.delegate?.webSocketDidConnect()
                }
                // Schedule next ping if needed, or rely on server heartbeat
            }
        }
    }
    
    private func handleError(_ error: Error) {
        // Prepare to reconnect or notify delegate
        isConnected = false
        delegate?.webSocketDidDisconnect(error: error)
        scheduleReconnect()
    }
}
