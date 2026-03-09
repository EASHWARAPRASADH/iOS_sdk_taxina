import Foundation

/// REST API client for communicating with the Taxina backend.
/// Covers authentication, chat sessions, and admin question endpoints.
public class APIClient {
    public static let shared = APIClient()
    
    private var baseURL: String = ""
    private var authToken: String?
    
    private let session = URLSession.shared
    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let dateString = try container.decode(String.self)
            
            // Try ISO8601 with fractional seconds first
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: dateString) { return date }
            
            // Fallback without fractional seconds
            formatter.formatOptions = [.withInternetDateTime]
            if let date = formatter.date(from: dateString) { return date }
            
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Cannot decode date: \(dateString)")
        }
        return d
    }()
    
    private init() {}
    
    // MARK: - Configuration
    
    /// Configure the API client with the backend URL.
    public func configure(baseURL: String) {
        self.baseURL = baseURL.hasSuffix("/") ? String(baseURL.dropLast()) : baseURL
    }
    
    /// Set the auth token for authenticated requests.
    public func setToken(_ token: String?) {
        self.authToken = token
    }
    
    public var currentToken: String? { authToken }
    public var currentBaseURL: String { baseURL }
    
    // MARK: - Auth Endpoints
    
    /// Register a new user.
    /// POST /api/auth/register
    public func register(name: String, phone: String, password: String, role: String = "CUSTOMER", completion: @escaping (Result<AuthData, Error>) -> Void) {
        let body: [String: Any] = [
            "name": name,
            "phone": phone,
            "password": password,
            "role": role
        ]
        
        request(method: "POST", path: "/api/auth/register", body: body, authenticated: false) { (result: Result<APIResponse<AuthData>, Error>) in
            switch result {
            case .success(let response):
                if response.success, let data = response.data {
                    self.authToken = data.token
                    completion(.success(data))
                } else {
                    completion(.failure(APIError.serverError(response.message ?? "Registration failed")))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    /// Login with phone and password.
    /// POST /api/auth/login
    public func login(phone: String, password: String, completion: @escaping (Result<AuthData, Error>) -> Void) {
        let body: [String: Any] = [
            "phone": phone,
            "password": password
        ]
        
        request(method: "POST", path: "/api/auth/login", body: body, authenticated: false) { (result: Result<APIResponse<AuthData>, Error>) in
            switch result {
            case .success(let response):
                if response.success, let data = response.data {
                    self.authToken = data.token
                    completion(.success(data))
                } else {
                    completion(.failure(APIError.serverError(response.message ?? "Login failed")))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    /// Logout the current user.
    /// POST /api/auth/logout
    public func logout(completion: @escaping (Result<Void, Error>) -> Void) {
        request(method: "POST", path: "/api/auth/logout", body: nil, authenticated: true) { (result: Result<APIResponse<EmptyData>, Error>) in
            switch result {
            case .success(let response):
                if response.success {
                    self.authToken = nil
                    completion(.success(()))
                } else {
                    completion(.failure(APIError.serverError(response.message ?? "Logout failed")))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    /// Get the current user's profile.
    /// GET /api/auth/me
    public func getProfile(completion: @escaping (Result<User, Error>) -> Void) {
        struct ProfileData: Decodable { let user: User }
        
        request(method: "GET", path: "/api/auth/me", body: nil, authenticated: true) { (result: Result<APIResponse<ProfileData>, Error>) in
            switch result {
            case .success(let response):
                if response.success, let data = response.data {
                    completion(.success(data.user))
                } else {
                    completion(.failure(APIError.serverError(response.message ?? "Failed to get profile")))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    // MARK: - Chat Endpoints
    
    /// Create a new chat session with a driver.
    /// POST /api/chat/create
    public func createSession(driverId: String, completion: @escaping (Result<ChatSessionResponse, Error>) -> Void) {
        let body: [String: Any] = ["driverId": driverId]
        
        request(method: "POST", path: "/api/chat/create", body: body, authenticated: true) { (result: Result<APIResponse<ChatSessionResponse>, Error>) in
            switch result {
            case .success(let response):
                if response.success, let data = response.data {
                    completion(.success(data))
                } else {
                    completion(.failure(APIError.serverError(response.message ?? "Failed to create session")))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    /// List the current user's chat sessions.
    /// GET /api/chat/list
    public func listSessions(completion: @escaping (Result<[ChatSessionResponse], Error>) -> Void) {
        request(method: "GET", path: "/api/chat/list", body: nil, authenticated: true) { (result: Result<APIResponse<[ChatSessionResponse]>, Error>) in
            switch result {
            case .success(let response):
                if response.success, let data = response.data {
                    completion(.success(data))
                } else {
                    completion(.failure(APIError.serverError(response.message ?? "Failed to list sessions")))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    /// Get chat history for a session.
    /// GET /api/chat/history/:sessionId
    public func getHistory(sessionId: String, limit: Int = 100, skip: Int = 0, completion: @escaping (Result<ChatHistoryData, Error>) -> Void) {
        let query = "?limit=\(limit)&skip=\(skip)"
        
        request(method: "GET", path: "/api/chat/history/\(sessionId)\(query)", body: nil, authenticated: true) { (result: Result<APIResponse<ChatHistoryData>, Error>) in
            switch result {
            case .success(let response):
                if response.success, let data = response.data {
                    completion(.success(data))
                } else {
                    completion(.failure(APIError.serverError(response.message ?? "Failed to get history")))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    /// Get unread message count for a session.
    /// GET /api/chat/unread/:sessionId
    public func getUnreadCount(sessionId: String, completion: @escaping (Result<Int, Error>) -> Void) {
        request(method: "GET", path: "/api/chat/unread/\(sessionId)", body: nil, authenticated: true) { (result: Result<APIResponse<UnreadCountData>, Error>) in
            switch result {
            case .success(let response):
                if response.success, let data = response.data {
                    completion(.success(data.unreadCount))
                } else {
                    completion(.failure(APIError.serverError(response.message ?? "Failed to get unread count")))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    /// Mark all messages as read in a session.
    /// POST /api/chat/mark-read/:sessionId
    public func markRead(sessionId: String, completion: @escaping (Result<Int, Error>) -> Void) {
        request(method: "POST", path: "/api/chat/mark-read/\(sessionId)", body: nil, authenticated: true) { (result: Result<APIResponse<MarkReadData>, Error>) in
            switch result {
            case .success(let response):
                if response.success, let data = response.data {
                    completion(.success(data.markedCount))
                } else {
                    completion(.failure(APIError.serverError(response.message ?? "Failed to mark read")))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    /// Search messages in a session.
    /// GET /api/chat/search/:sessionId?q=query
    public func searchMessages(sessionId: String, query: String, completion: @escaping (Result<[ChatMessage], Error>) -> Void) {
        let encodedQuery = query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query
        
        request(method: "GET", path: "/api/chat/search/\(sessionId)?q=\(encodedQuery)", body: nil, authenticated: true) { (result: Result<APIResponse<[ChatMessage]>, Error>) in
            switch result {
            case .success(let response):
                if response.success, let data = response.data {
                    completion(.success(data))
                } else {
                    completion(.failure(APIError.serverError(response.message ?? "Search failed")))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    /// Get active admin questions.
    /// GET /api/admin/questions/active
    public func getActiveQuestions(completion: @escaping (Result<[AdminQuestion], Error>) -> Void) {
        request(method: "GET", path: "/api/admin/questions/active", body: nil, authenticated: true) { (result: Result<APIResponse<[AdminQuestion]>, Error>) in
            switch result {
            case .success(let response):
                if response.success, let data = response.data {
                    completion(.success(data))
                } else {
                    completion(.failure(APIError.serverError(response.message ?? "Failed to get questions")))
                }
            case .failure(let error):
                completion(.failure(error))
            }
        }
    }
    
    // MARK: - Voice Upload
    
    /// Upload a voice message file.
    /// POST /api/chat/upload-voice (multipart/form-data, field: "voice")
    public func uploadVoice(audioData: Data, completion: @escaping (Result<String, Error>) -> Void) {
        guard let url = URL(string: "\(baseURL)/api/chat/upload-voice") else {
            completion(.failure(APIError.invalidURL))
            return
        }
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "POST"
        
        if let token = authToken {
            urlRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        let boundary = "Boundary-\(UUID().uuidString)"
        urlRequest.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        
        var body = Data()
        let filename = "voice-\(UUID().uuidString).m4a"
        
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"voice\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: audio/m4a\r\n\r\n".data(using: .utf8)!)
        body.append(audioData)
        body.append("\r\n".data(using: .utf8)!)
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)
        
        urlRequest.httpBody = body
        
        session.dataTask(with: urlRequest) { [weak self] data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard let data = data, let self = self else {
                completion(.failure(APIError.noData))
                return
            }
            
            do {
                let apiResponse = try self.decoder.decode(APIResponse<VoiceUploadData>.self, from: data)
                if apiResponse.success, let uploadData = apiResponse.data {
                    completion(.success(uploadData.voiceUrl))
                } else {
                    completion(.failure(APIError.serverError(apiResponse.message ?? "Upload failed")))
                }
            } catch {
                completion(.failure(error))
            }
        }.resume()
    }
    
    // MARK: - Internal HTTP Helper
    
    private func request<T: Decodable>(method: String, path: String, body: [String: Any]?, authenticated: Bool, completion: @escaping (Result<T, Error>) -> Void) {
        guard let url = URL(string: "\(baseURL)\(path)") else {
            completion(.failure(APIError.invalidURL))
            return
        }
        
        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = method
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        if authenticated, let token = authToken {
            urlRequest.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        if let body = body {
            urlRequest.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        
        session.dataTask(with: urlRequest) { [weak self] data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard let httpResponse = response as? HTTPURLResponse else {
                completion(.failure(APIError.noData))
                return
            }
            
            guard let data = data, let self = self else {
                completion(.failure(APIError.noData))
                return
            }
            
            // Log for debugging
            #if DEBUG
            if let bodyString = String(data: data, encoding: .utf8) {
                print("APIClient [\(method) \(path)] \(httpResponse.statusCode): \(bodyString.prefix(500))")
            }
            #endif
            
            guard (200...299).contains(httpResponse.statusCode) else {
                // Try to parse error message from response
                if let errorResponse = try? self.decoder.decode(APIResponse<EmptyData>.self, from: data) {
                    completion(.failure(APIError.httpError(statusCode: httpResponse.statusCode, message: errorResponse.message ?? "Request failed")))
                } else {
                    completion(.failure(APIError.httpError(statusCode: httpResponse.statusCode, message: "HTTP \(httpResponse.statusCode)")))
                }
                return
            }
            
            do {
                let decoded = try self.decoder.decode(T.self, from: data)
                completion(.success(decoded))
            } catch {
                print("APIClient decode error for \(path): \(error)")
                completion(.failure(error))
            }
        }.resume()
    }
}

// MARK: - Error Types

public enum APIError: LocalizedError {
    case invalidURL
    case noData
    case serverError(String)
    case httpError(statusCode: Int, message: String)
    
    public var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid URL"
        case .noData: return "No data received"
        case .serverError(let msg): return msg
        case .httpError(let code, let msg): return "HTTP \(code): \(msg)"
        }
    }
}

/// Empty data placeholder for responses with no data field
public struct EmptyData: Decodable {}
