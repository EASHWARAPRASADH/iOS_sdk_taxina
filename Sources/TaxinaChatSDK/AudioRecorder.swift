import Foundation
import AVFoundation

internal class AudioRecorder: NSObject, AVAudioRecorderDelegate, ObservableObject {
    var audioRecorder: AVAudioRecorder?
    @Published var isRecording = false
    
    // Path to the temporary audio file
    var recordingURL: URL?
    
    override init() {
        super.init()
    }
    
    func startRecording() {
        #if os(iOS)
        let audioSession = AVAudioSession.sharedInstance()
        switch audioSession.recordPermission {
        case .granted:
            beginRecordingSession()
        case .denied:
            print("Microphone permission denied")
            return
        case .undetermined:
            audioSession.requestRecordPermission { allowed in
                if allowed {
                    self.beginRecordingSession()
                }
            }
        @unknown default:
            return
        }
        #else
        // macOS handling (Sandbox entitlement needed)
        beginRecordingSession()
        #endif
    }
    
    private func beginRecordingSession() {
        // AudioSession Setup
        #if os(iOS)
        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(.playAndRecord, mode: .default)
            try audioSession.setActive(true)
        } catch {
            print("Failed to setup AudioSession: \(error)")
        }
        #endif
        
        do {
            let docDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            let audioFilename = docDir.appendingPathComponent("voice_recording.m4a")
            self.recordingURL = audioFilename
            
            let settings: [String: Any] = [
                AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
                AVSampleRateKey: 44100,
                AVNumberOfChannelsKey: 1,
                AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
            ]
            
            audioRecorder = try AVAudioRecorder(url: audioFilename, settings: settings)
            audioRecorder?.delegate = self
            audioRecorder?.record()
            
            DispatchQueue.main.async {
                self.isRecording = true
            }
            
        } catch {
            print("Failed to start recording: \(error)")
        }
    }
    
    func stopRecording() {
        audioRecorder?.stop()
        audioRecorder = nil
        
        DispatchQueue.main.async {
            self.isRecording = false
        }
    }
    
    func getRecordingData() -> Data? {
        guard let url = recordingURL else { return nil }
        do {
            return try Data(contentsOf: url)
        } catch {
            print("Error reading audio data: \(error)")
            return nil
        }
    }
}
