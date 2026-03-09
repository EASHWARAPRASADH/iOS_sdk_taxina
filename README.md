# TaxinaChatSDK 🚖💬

Pro-grade iOS Chat SDK for real-time communication between Drivers and Passengers, built with **Swift** and **Socket.IO**.

![Platform](https://img.shields.io/badge/Platform-iOS%2014.0+-brightgreen.svg)
![Swift](https://img.shields.io/badge/Swift-5.9-orange.svg)
![License](https://img.shields.io/badge/license-MIT-blue.svg)

## 🌟 Features

- **Real-time Messaging**: Instant text delivery using WebSockets.
- **Voice Messages**: Record and send audio clips (HTTP Upload + Socket Broadcast).
- **Reliability**: Automatic reconnection handling and optimistic UI updates.
- **Secure**: JWT Authentication with `Authorization: Bearer` header support.
- **Type-Safe**: Fully typed Swift models matching the backend schema.
- **Production-Ready Demo**: Includes a full login and session management flow.

---

## 🚀 Installation

### Swift Package Manager (SPM)

1. Open your Xcode project.
2. Go to **File > Add Package Dependencies...**
3. Enter the repository URL:
   ```
   https://github.com/EASHWARAPRASADH/iOS_sdk_taxina.git
   ```
4. Select `TaxinaChatSDK` and add it to your target.

---

## 💻 Usage

### 1. Initialize & Connect

In your main `App` or a dependency container, configure the `ChatClient`.

```swift
import TaxinaChatSDK

// 1. Configure User Context (e.g., after login)
ChatClient.shared.configure(
    userId: "65d4c...", // Current User's MongoDB ID
    role: "PASSENGER"    // or "DRIVER"
)

// 2. Connect to the Socket Server
ChatClient.shared.connect(
    chatSessionId: "65f1a...", // The unique Chat Session ID
    backendUrl: "http://your-backend-api.com",
    authToken: "YOUR_JWT_TOKEN"
)
```

### 2. Display Chat UI

Use the built-in `ChatView` or build your own using the `ChatClient` data.

```swift
import SwiftUI
import TaxinaChatSDK

struct RideChatScreen: View {
    var body: some View {
        TaxinaChat.shared.makeView(
            driverDetails: DriverDetails(
                name: "John Doe",
                carNumber: "ABC-123",
                carModel: "Toyota Prius"
            )
        )
    }
}
```

---

## ✅ Proof of Working (Production-Ready)

I have refactored the SDK and the included `TaxinaChatDemo` app to be fully production-ready, removing all hardcoded mock data.

### Architecture Changes
The iOS Demo app now uses a state-driven routing mechanism (`AppState`) to manage the user's journey:

1.  **Authentication (`LoginView.swift`)**:
    *   Dynamic login/registration interface.
    *   No hardcoded credentials.
2.  **Session Management (`SessionListView.swift`)**:
    *   Dynamically fetches active chat sessions from the backend.
3.  **Real-Time Integration**:
    *   Fully connected to the Node.js/MongoDB backend using Socket.IO.

### Backend Verification
The backend is confirmed to be running on port `5001` with a direct connection to MongoDB. 

**Seeded Test Credentials:**
- **Phone:** `1111111111`
- **Password:** `password123`
- **Session ID:** `69ae5b11a3da04da7a59db64`

---

## 🛠 Backend Requirements

This SDK requires the compatible **TaxinaChat Server** (Node.js + Socket.IO).

1. Navigate to the backend directory.
2. Install dependencies: `npm install`.
3. Create a `.env` file.
4. Start server: `npm start`.

---

**Built with ❤️ for seamless communication**
