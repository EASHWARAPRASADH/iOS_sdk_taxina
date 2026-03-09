import SwiftUI
import TaxinaChatSDK

struct LoginView: View {
    @State private var phone = ""
    @State private var password = ""
    @State private var backendUrl = "http://localhost:5001" // Default for testing
    
    @State private var isLoggingIn = false
    @State private var errorMessage: String?
    
    @Binding var isAuthenticated: Bool
    
    // Fallback registration data
    let fallbackName = "New Phone User"
    let fallbackRole = "CUSTOMER"

    var body: some View {
        NavigationView {
            Form {
                Section(header: Text("Server Config")) {
                    TextField("Backend URL", text: $backendUrl)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                }
                
                Section(header: Text("Credentials"), footer: Text("Use phone 1111111111 and password123 for the seeded test customer.")) {
                    TextField("Phone Number", text: $phone)
                        .keyboardType(.phonePad)
                    
                    SecureField("Password", text: $password)
                }
                
                if let errorMessage = errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }
                
                Button(action: performLogin) {
                    HStack {
                        Spacer()
                        if isLoggingIn {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        } else {
                            Text("Login")
                                .fontWeight(.bold)
                        }
                        Spacer()
                    }
                }
                .disabled(isLoggingIn || phone.isEmpty || password.isEmpty || backendUrl.isEmpty)
                .listRowBackground(phone.isEmpty || password.isEmpty || backendUrl.isEmpty ? Color.gray.opacity(0.3) : Color.blue)
                .foregroundColor(.white)
            }
            .navigationTitle("Taxina Chat Login")
        }
    }
    
    private func performLogin() {
        isLoggingIn = true
        errorMessage = nil
        
        TaxinaChat.shared.login(phone: phone, password: password, backendUrl: backendUrl) { result in
            DispatchQueue.main.async {
                self.isLoggingIn = false
                switch result {
                case .success(let authData):
                    print("✅ Logged in as \(authData.user.name) (ID: \(authData.user.id))")
                    self.isAuthenticated = true
                    
                case .failure(let error):
                    print("Login failed: \(error.localizedDescription) - Attempting Registration")
                    // Fallback to register if login fails (useful for local testing)
                    TaxinaChat.shared.register(
                        name: fallbackName,
                        phone: phone,
                        password: password,
                        role: fallbackRole,
                        backendUrl: backendUrl
                    ) { regResult in
                        DispatchQueue.main.async {
                            switch regResult {
                            case .success(let authData):
                                print("✅ Registered and logged in as \(authData.user.name)")
                                self.isAuthenticated = true
                            case .failure(let regError):
                                self.errorMessage = "Login/Reg Failed: \(regError.localizedDescription)"
                            }
                        }
                    }
                }
            }
        }
    }
}
