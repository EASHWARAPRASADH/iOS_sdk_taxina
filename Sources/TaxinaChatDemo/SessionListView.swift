import SwiftUI
import TaxinaChatSDK

struct SessionListView: View {
    @StateObject private var client = ChatClient.shared
    @State private var sessions: [ChatSessionResponse] = []
    @State private var isLoading = false
    @State private var errorMessage: String?
    
    @Binding var selectedSession: ChatSessionResponse?
    let baseProtocol = "http://"
    let backendUrl = "localhost:5001" // In a real app, this would be injected or from UserDefaults
    
    var body: some View {
        NavigationView {
            Group {
                if isLoading {
                    ProgressView("Loading Sessions...")
                } else if let errorMessage = errorMessage {
                    VStack {
                        Text("Error: \(errorMessage)")
                            .foregroundColor(.red)
                            .multilineTextAlignment(.center)
                            .padding()
                        Button("Retry") {
                            loadSessions()
                        }
                    }
                } else if sessions.isEmpty {
                    VStack {
                        Text("No active chat sessions.")
                            .foregroundColor(.secondary)
                        // In a real app, add a "Create Session" button here
                    }
                } else {
                    List(sessions) { session in
                        Button(action: {
                            selectSession(session)
                        }) {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Session: \(session.id)")
                                    .font(.headline)
                                
                                HStack {
                                    Text("Status: ")
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                    Text(session.status.rawValue)
                                        .font(.subheadline)
                                        .bold()
                                        .foregroundColor(session.status == .active ? .green : .gray)
                                }
                                
                                Text("Participants: \(session.participants.count)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .refreshable {
                        loadSessions()
                    }
                }
            }
            .navigationTitle("Your Chats")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Logout") {
                        // Handle logout (notify AppState)
                        APIClient.shared.logout { _ in }
                    }
                }
            }
            .onAppear {
                loadSessions()
            }
        }
    }
    
    private func loadSessions() {
        isLoading = true
        errorMessage = nil
        
        client.listSessions { result in
            DispatchQueue.main.async {
                isLoading = false
                switch result {
                case .success(let fetchedSessions):
                    self.sessions = fetchedSessions
                case .failure(let error):
                    self.errorMessage = error.localizedDescription
                }
            }
        }
    }
    
    private func selectSession(_ session: ChatSessionResponse) {
        // Connect to the socket for this session
        if let token = APIClient.shared.currentToken {
            TaxinaChat.shared.connect(
                rideId: session.id,
                backendUrl: baseProtocol + backendUrl,
                authToken: token
            )
            selectedSession = session
        } else {
            errorMessage = "Not authenticated"
        }
    }
}
