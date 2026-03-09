import Foundation

public enum UploadError: Error {
    case invalidURL
    case serializationError
    case serverError(statusCode: Int)
    case noData
}

internal class UploadService {
    static let shared = UploadService()
    
    private init() {}
    
    /// Uploads voice data to the backend using multipart/form-data.
    /// - Parameters:
    ///   - data: The binary audio data to upload.
    ///   - fileName: The filename (e.g., "voice.m4a").
    ///   - mimeType: The MIME type (e.g., "audio/m4a").
    ///   - endpointUrl: The server upload endpoint (e.g., "http://host:5000/api/chat/upload-voice").
    ///   - authToken: JWT auth token.
    ///   - completion: Result containing the uploaded file's voiceUrl.
    func upload(data: Data, fileName: String, mimeType: String, endpointUrl: String, authToken: String? = nil, completion: @escaping (Result<String, Error>) -> Void) {
        
        guard let url = URL(string: endpointUrl) else {
            completion(.failure(UploadError.invalidURL))
            return
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        
        // Authorization
        if let token = authToken {
            request.addValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        
        // Boundaries
        let boundary = UUID().uuidString
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        
        // Body Construction
        var body = Data()
        
        // File Part — field name MUST be "voice" to match backend multer: upload.single('voice')
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"voice\"; filename=\"\(fileName)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        body.append(data)
        body.append("\r\n".data(using: .utf8)!)
        
        // Close Boundary
        body.append("--\(boundary)--\r\n".data(using: .utf8)!)
        
        request.httpBody = body
        
        // Upload Task
        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                completion(.failure(error))
                return
            }
            
            guard let httpResponse = response as? HTTPURLResponse else {
                completion(.failure(UploadError.noData))
                return
            }
            
            guard (200...299).contains(httpResponse.statusCode) else {
                completion(.failure(UploadError.serverError(statusCode: httpResponse.statusCode)))
                return
            }
            
            guard let data = data else {
                completion(.failure(UploadError.noData))
                return
            }
            
            // Backend returns: { success: true, data: { voiceUrl: "/uploads/voices/...", filename: "...", size: ... } }
            do {
                if let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
                   let dataObj = json["data"] as? [String: Any],
                   let voiceUrl = dataObj["voiceUrl"] as? String {
                    completion(.success(voiceUrl))
                } else if let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any],
                          let uploadUrl = json["url"] as? String {
                    // Fallback for generic upload responses
                    completion(.success(uploadUrl))
                } else {
                    completion(.failure(UploadError.serializationError))
                }
            } catch {
                completion(.failure(error))
            }
        }.resume()
    }
}
