import AVFAudio
import SwiftUI
import ThinkARKit

/// Listen through the glass microphone and show how loud it is.
struct MicrophoneView: View {
    @Environment(ObservableGlass.self) private var glass
    @State private var isListening = false
    @State private var level: Double = 0
    @State private var call = CallStatus()

    var body: some View {
        Form {
            Section {
                Button(isListening ? "Stop listening" : "Listen") { isListening.toggle() }
                LevelMeter(level: level)
            } footer: {
                Text("ThinkARKit turns the glass microphone on while you listen. 16 kHz mono PCM: hand the frames to your own speech or AI service.")
            }
            CallErrorRow(status: call)
        }
        .navigationTitle("Microphone")
        // The microphone runs while this task does, and stops when the
        // button or leaving the screen cancels it.
        .task(id: isListening) {
            guard isListening else {
                level = 0
                return
            }
            await call.run {
                // ThinkARKit checks the permission; asking for it is the app's.
                guard await AVAudioApplication.requestRecordPermission() else {
                    throw MicrophoneDenied()
                }
                for try await frame in glass.client.microphone() {
                    level = AudioLevel.of(frame)
                }
            }
            // Only a stream that ended on its own; a cancelled one was replaced.
            if !Task.isCancelled { isListening = false }
        }
    }

    private struct MicrophoneDenied: LocalizedError {
        var errorDescription: String? { "Allow the microphone in Settings to listen through the glasses." }
    }
}

/// A bar from 0 (silence) to 1 (full scale).
struct LevelMeter: View {
    let level: Double

    var body: some View {
        GeometryReader { space in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.meterTrack)
                Capsule().fill(Theme.meterFill).frame(width: space.size.width * level)
            }
        }
        .frame(height: Theme.Size.meterHeight)
        .accessibilityLabel("Microphone level")
        .accessibilityValue("\(Int(level * 100)) percent")
    }
}

/// How loud a frame of 16-bit little-endian PCM is, 0–1 (its RMS).
enum AudioLevel {
    static func of(_ frame: Data) -> Double {
        let count = frame.count / MemoryLayout<Int16>.size
        guard count > 0 else { return 0 }
        let sumOfSquares = frame.withUnsafeBytes { bytes in
            (0 ..< count).reduce(0.0) { sum, index in
                let sample = Double(Int16(littleEndian: bytes.loadUnaligned(fromByteOffset: index * 2, as: Int16.self)))
                return sum + sample * sample
            }
        }
        return min(1, (sumOfSquares / Double(count)).squareRoot() / Double(Int16.max))
    }
}
