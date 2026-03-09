import SwiftUI
import TaxinaChatSDK

/// Manages the high-level application state for routing.
class AppState: ObservableObject {
    @Published var isAuthenticated = false
    @Published var currentSession: ChatSessionResponse?
    
    // Check if the user is already authenticated on launch
    init() {
        if let token = APIClient.shared.currentToken, !token.isEmpty {
            isAuthenticated = true
        }
    }
    
    // Optional: Add a logout method
    func logout() {
        APIClient.shared.logout { _ in
            DispatchQueue.main.async {
                self.isAuthenticated = false
                self.currentSession = nil
            }
        }
    }
}

@main
struct TaxinaChatDemoApp: App {
    let demoDelegate = DemoChatDelegate()
    @StateObject private var appState = AppState()
    
    init() {
        TaxinaChat.shared.delegate = demoDelegate
    }
    
    var body: some Scene {
        WindowGroup {
            if !appState.isAuthenticated {
                LoginView(isAuthenticated: $appState.isAuthenticated)
            } else if appState.currentSession == nil {
                SessionListView(selectedSession: $appState.currentSession)
            } else {
                // We have a session, show the chat
                ZStack(alignment: .bottom) {
                    // Map Background (Simulation of host app)
                    Color(red: 0.9, green: 0.9, blue: 0.85)
                        .edgesIgnoringSafeArea(.all)
                        .overlay(
                            VStack {
                                Text("HOST APP UI")
                                    .font(.largeTitle)
                                    .fontWeight(.bold)
                                    .foregroundColor(Color.gray.opacity(0.4))
                                Image(systemName: "map.fill")
                                    .resizable()
                                    .frame(width: 100, height: 100)
                                    .foregroundColor(Color.gray.opacity(0.3))
                                
                                Button("Leave Chat") {
                                    TaxinaChat.shared.disconnect()
                                    appState.currentSession = nil
                                }
                                .padding()
                                .background(Color.red.opacity(0.8))
                                .foregroundColor(.white)
                                .cornerRadius(8)
                                .padding(.top, 40)
                            }
                        )
                    
                    // Chat View SDK Presentation
                    TaxinaChat.shared.makeView(
                        driverDetails: DriverDetails(
                            name: "Rajesh Kumar", // Could be fetched dynamically in a real app
                            carNumber: "KA-01-AB-1234",
                            carModel: "Swift Dzire",
                            rating: 4.8
                        )
                    )
                    .frame(maxWidth: 400)
                    .frame(height: 400) // Adjust height as needed
                    .padding(.horizontal)
                    .padding(.bottom, 20)
                }
                .frame(minWidth: 400, minHeight: 700)
            }
        }
    }
}

// MARK: - Demo Delegate

class DemoChatDelegate: TaxinaChatDelegate {
    func taxinaChatDidRequestCall(_ chat: TaxinaChat) {
        print("📞 Host App: Call requested")
    }

    func taxinaChatDidRequestLocationShare(_ chat: TaxinaChat) {
        print("📍 Host App: Location share requested")
    }
    func taxinaChatDidRequestVoiceRecord(_ chat: TaxinaChat) {
        print("🎤 Host App: Voice record requested")
    }
    func taxinaChat(_ chat: TaxinaChat, didFailWithError error: Error) {
        print("❌ Error: \(error.localizedDescription)")
    }
}
