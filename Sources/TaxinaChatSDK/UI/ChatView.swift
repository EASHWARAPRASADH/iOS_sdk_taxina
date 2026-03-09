import SwiftUI

#if os(iOS)
import UIKit
#endif

// MARK: - Helper Components

#if os(iOS)
typealias BlurStyle = UIBlurEffect.Style
#else
enum BlurStyle {
    case systemMaterial
    case regular
    case systemChromeMaterial
    case systemUltraThinMaterial
}
#endif

#if !os(iOS)
struct RectCorner {
    static let allCorners = RectCorner()
}
#endif

struct VisualEffectBlur: View {
    var blurStyle: BlurStyle
    
    init(blurStyle: BlurStyle = .systemMaterial) {
        self.blurStyle = blurStyle
    }
    
    var body: some View {
        #if os(iOS)
        BlurView(style: blurStyle)
        #else
        Color.white.opacity(0.8)
        #endif
    }
}

#if os(iOS)
struct BlurView: UIViewRepresentable {
    var style: UIBlurEffect.Style
    func makeUIView(context: Context) -> UIVisualEffectView {
        return UIVisualEffectView(effect: UIBlurEffect(style: style))
    }
    func updateUIView(_ uiView: UIVisualEffectView, context: Context) {
        uiView.effect = UIBlurEffect(style: style)
    }
}
#endif

// MARK: - Rounded Corner Extension

extension View {
    #if os(iOS)
    func cornerRadius(_ radius: CGFloat, corners: UIRectCorner) -> some View {
        clipShape(RoundedCorner(radius: radius, corners: corners))
    }
    #else
    func cornerRadius(_ radius: CGFloat, corners: RectCorner) -> some View {
        clipShape(RoundedRectangle(cornerRadius: radius))
    }
    #endif
}

struct RoundedCorner: Shape {
    var radius: CGFloat = .infinity
    #if os(iOS)
    var corners: UIRectCorner = .allCorners
    #else
    var corners: RectCorner = .allCorners
    #endif

    func path(in rect: CGRect) -> Path {
        #if os(iOS)
        let path = UIBezierPath(roundedRect: rect, byRoundingCorners: corners, cornerRadii: CGSize(width: radius, height: radius))
        return Path(path.cgPath)
        #else
        return Path(roundedRect: rect, cornerRadius: radius)
        #endif
    }
}

// MARK: - ChatView

public struct ChatView: View {
    @ObservedObject private var client = ChatClient.shared
    @StateObject private var audioRecorder = AudioRecorder()
    @StateObject private var locationManager = LocationManager()
    @State private var messageText: String = ""
    
    // Configuration
    public var driverDetails: DriverDetails?
    
    // Callbacks
    public var onCallTapped: (() -> Void)?
    public var onLocationTapped: (() -> Void)?
    public var onVoiceTapped: (() -> Void)?
    
    public init(
        driverDetails: DriverDetails? = nil,
        onCallTapped: (() -> Void)? = nil,
        onLocationTapped: (() -> Void)? = nil,
        onVoiceTapped: (() -> Void)? = nil
    ) {
        self.driverDetails = driverDetails
        self.onCallTapped = onCallTapped
        self.onLocationTapped = onLocationTapped
        self.onVoiceTapped = onVoiceTapped
    }
    
    // Quick Replies Data
    private let quickReplies = ["I'm here", "Where are you?", "5 mins away", "Ok", "On my way"]
    
    // Bottom Sheet State
    @State private var offset: CGFloat = 0
    @State private var lastOffset: CGFloat = 0
    @GestureState private var gestureOffset: CGFloat = 0
    @State private var keyboardHeight: CGFloat = 0
    @State private var isCollapsed: Bool = false
    
    @State private var showAlert: Bool = false
    @State private var alertTitle: String = ""
    @State private var alertMessage: String = ""
    
    public var body: some View {
        GeometryReader { proxy in
            let height = proxy.frame(in: .global).height
            let headerHeight: CGFloat = 70
            let collapseOffset = height - headerHeight
            
            ZStack(alignment: .bottom) {
                // Main Sheet Container (Handle + Content)
                VStack(spacing: 0) {
                    // Drag Handle
                    Capsule()
                        .fill(Color.gray.opacity(0.5))
                        .frame(width: 40, height: 5)
                        .padding(.top, 10)
                        .padding(.bottom, 5)
                        .contentShape(Rectangle())
                    
                    // Header (Driver Profile)
                    headerView
                    
                    // Messages
                    messagesView(collapseOffset: collapseOffset)
                    
                    // Quick Replies
                    quickRepliesView(collapseOffset: collapseOffset)
                    
                    // Input Area
                    inputAreaView(collapseOffset: collapseOffset)
                }
                .background(VisualEffectBlur(blurStyle: BlurStyle.systemMaterial))
                #if os(iOS)
                .cornerRadius(20, corners: [.topLeft, .topRight])
                #else
                .cornerRadius(20)
                #endif
                .shadow(color: Color.black.opacity(0.1), radius: 5, x: 0, y: -5)
                // Ensure the entire surface captures touches for the gesture
                .contentShape(Rectangle())
                // Application of offset: Anchor (offset) + Active Drag (gestureOffset)
                .offset(y: max(0, offset + gestureOffset))
                .gesture(dragGesture(height: height, collapseOffset: collapseOffset))
            }
        }
        .alert(isPresented: $showAlert) {
            Alert(title: Text(alertTitle), message: Text(alertMessage), dismissButton: .default(Text("OK")))
        }
    }
    
    // MARK: - Subviews
    
    private var headerView: some View {
        HStack {
            if let driver = driverDetails {
                ZStack {
                    Circle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 44, height: 44)
                    
                    if driver.photoUrl != nil {
                        Image(systemName: "person.fill")
                            .foregroundColor(.gray)
                            .font(.system(size: 24))
                    } else {
                        Text(String(driver.name.prefix(1)))
                            .font(.headline)
                            .foregroundColor(.primary)
                    }
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text(driver.name)
                        .font(.headline)
                        .foregroundColor(.black) // Fixed: Enforce black color
                    HStack(spacing: 4) {
                        Text(driver.carNumber)
                            .font(.caption)
                            .bold()
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.yellow.opacity(0.3))
                            .cornerRadius(4)
                        
                        Text("• \(driver.carModel)")
                            .font(.caption)
                            .foregroundColor(.black.opacity(0.7))
                        
                        Image(systemName: "star.fill")
                            .font(.caption2)
                            .foregroundColor(.orange)
                        Text(String(format: "%.1f", driver.rating))
                            .font(.caption)
                            .foregroundColor(.black.opacity(0.7))
                    }
                }
            } else {
                Text("Chat with Driver")
                    .font(.headline)
                    .foregroundColor(.black)
            }
            
            Spacer()
            
            HStack(spacing: 16) {

                Button(action: {
                    onCallTapped?()
                    alertTitle = "Calling Driver"
                    alertMessage = "Connecting you to the driver..."
                    showAlert = true
                }) {
                    Image(systemName: "phone.circle.fill")
                        .font(.system(size: 28))
                        .foregroundColor(.green)
                }
            }
        }
        .padding(.horizontal)
        .padding(.bottom)
    }
    
    private func messagesView(collapseOffset: CGFloat) -> some View {
        // Calculate dynamic opacity based on current effective offset
        let effectiveOffset = max(0, offset + gestureOffset)
        let opacity = max(0, 1.0 - (effectiveOffset / collapseOffset))
        
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(client.messages) { message in
                        MessageBubble(message: message, isCurrentUser: message.senderId == client.userId)
                    }
                }
                .padding()
            }
            .onChange(of: client.messages.count) { _ in
                if let lastId = client.messages.last?.id {
                    proxy.scrollTo(lastId, anchor: .bottom)
                }
            }
        }
        .frame(maxHeight: .infinity)
        .background(Color.white.opacity(0.5))
        .opacity(opacity)
    }
    
    private func quickRepliesView(collapseOffset: CGFloat) -> some View {
        let effectiveOffset = max(0, offset + gestureOffset)
        let opacity = max(0, 1.0 - (effectiveOffset / collapseOffset))
        
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(quickReplies, id: \.self) { reply in
                    Button(action: { client.sendMessage(reply) }) {
                        Text(reply)
                            .font(.subheadline)
                            .padding(.vertical, 8)
                            .padding(.horizontal, 16)
                            .background(Color.blue.opacity(0.1))
                            .foregroundColor(.blue)
                            .cornerRadius(20)
                            .overlay(RoundedRectangle(cornerRadius: 20).stroke(Color.blue.opacity(0.3), lineWidth: 1))
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
        }
        .background(Color.white.opacity(0.8))
        .opacity(opacity)
    }
    
    private func inputAreaView(collapseOffset: CGFloat) -> some View {
        let effectiveOffset = max(0, offset + gestureOffset)
        let opacity = max(0, 1.0 - (effectiveOffset / collapseOffset))
        
        return HStack(spacing: 12) {
            Button(action: {
                onLocationTapped?()
                locationManager.requestLocation()
            }) {
                Image(systemName: "location.circle.fill")
                    .font(.system(size: 28))
                    .foregroundColor(.blue)
            }
            .onChange(of: locationManager.lastLocation) { location in
                if let loc = location {
                    let coordStr = "\(loc.coordinate.latitude),\(loc.coordinate.longitude)"
                    client.sendMessage("Shared Location: \(coordStr)", type: .location)
                }
            }
            
            TextField("Type a message...", text: $messageText)
                .textFieldStyle(PlainTextFieldStyle())
                .padding(10)
                .background(Color.gray.opacity(0.1))
                .cornerRadius(20)
                .frame(minHeight: 40)
            
            if messageText.isEmpty {
                Button(action: {
                    if audioRecorder.isRecording {
                        audioRecorder.stopRecording()
                        if let data = audioRecorder.getRecordingData() {
                            client.sendVoiceMessage(audioData: data, duration: 1.0)
                        }
                    } else {
                        audioRecorder.startRecording()
                    }
                }) {
                    Image(systemName: audioRecorder.isRecording ? "stop.circle.fill" : "mic.circle.fill")
                        .font(.system(size: 28))
                        .foregroundColor(audioRecorder.isRecording ? .red : .gray)
                }
            } else {
                Button(action: sendMessage) {
                    Image(systemName: "paperplane.fill")
                        .font(.system(size: 20))
                        .padding(10)
                        .background(Color.blue)
                        .foregroundColor(.white)
                        .clipShape(Circle())
                }
            }
        }
        .padding()
        .background(VisualEffectBlur(blurStyle: BlurStyle.systemMaterial))
        .opacity(opacity)
    }
    
    private func dragGesture(height: CGFloat, collapseOffset: CGFloat) -> some Gesture {
        #if os(iOS)
        DragGesture()
            .updating($gestureOffset) { value, out, _ in
                // Standard gesture updating: just track the translation
                out = value.translation.height
            }
            .onEnded { value in
                let dragAmount = value.translation.height
                let threshold = height * 0.2
                
                // Calculate where we would be if we just committed the drag
                let _ = offset + dragAmount
                
                // Logic based on dragging direction and current state
                withAnimation(.spring()) {
                    if isCollapsed {
                        // If dragged UP significantly, expand
                        // "dragAmount" is negative when dragging up
                        if dragAmount < -threshold {
                            isCollapsed = false
                            offset = 0
                        } else {
                            // Snap back to collapsed
                            offset = collapseOffset
                        }
                    } else {
                        // Expanded
                        // If dragged DOWN significantly, collapse
                        if dragAmount > threshold {
                            isCollapsed = true
                            offset = collapseOffset
                        } else {
                            // Snap back to expanded
                            offset = 0
                        }
                    }
                }
            }
        #else
        // On macOS, return a dummy gesture that does nothing to avoid blocking clicks
        DragGesture(minimumDistance: 10000)
        #endif
    }
    
    private func sendMessage() {
        guard !messageText.isEmpty else { return }
        client.sendMessage(messageText)
        messageText = ""
    }
}

// MARK: - MessageBubble

struct MessageBubble: View {
    let message: ChatMessage
    let isCurrentUser: Bool
    
    var body: some View {
        HStack {
            if isCurrentUser { Spacer() }
            
            VStack(alignment: isCurrentUser ? .trailing : .leading, spacing: 4) {
                Group {
                    if message.type == .text {
                        Text(message.text ?? "")
                            .padding(10)
                            .foregroundColor(isCurrentUser ? .white : .black)
                    } else if message.type == .audio {
                        audioContent
                    } else if message.type == .location {
                        locationContent
                    }
                }
                .background(isCurrentUser ? Color.blue : Color.gray.opacity(0.2))
                .cornerRadius(12)
                
                HStack(spacing: 4) {
                    Text(message.timestamp, style: .time)
                        .font(.caption2)
                        .foregroundColor(.gray)
                    
                    if isCurrentUser {
                        HStack(spacing: -2) {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10))
                            if message.status == .read {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 10))
                            }
                        }
                        .foregroundColor(message.status == .read ? .blue : .gray)
                    }
                }
            }
            
            if !isCurrentUser { Spacer() }
        }
    }
    
    private var audioContent: some View {
        HStack(spacing: 8) {
            Image(systemName: "play.circle.fill")
                .font(.system(size: 24))
                .foregroundColor(isCurrentUser ? .white : .blue)
            VStack(alignment: .leading, spacing: 2) {
                Text("Voice Note")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(isCurrentUser ? .white.opacity(0.8) : .gray)
                Text(message.text ?? "")
                    .font(.caption2)
                    .foregroundColor(isCurrentUser ? .white : .black)
            }
            HStack(spacing: 2) {
                ForEach(0..<5, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: 1)
                        .fill(isCurrentUser ? .white.opacity(0.6) : .blue.opacity(0.4))
                        .frame(width: 2, height: CGFloat.random(in: 10...20))
                }
            }
        }
        .padding(10)
    }
    
    private var locationContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.green.opacity(0.2)
                .frame(width: 150, height: 100)
                .overlay(
                    Image(systemName: "mappin.and.ellipse")
                        .font(.largeTitle)
                        .foregroundColor(.red)
                )
            HStack {
                Text("Shared Location")
                    .font(.caption)
                    .fontWeight(.bold)
                    .foregroundColor(isCurrentUser ? .white : .black)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundColor(isCurrentUser ? .white.opacity(0.7) : .gray)
            }
            .padding(8)
        }
    }
}
