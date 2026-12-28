import AVFoundation
import Foundation
import Observation
import Speech
import SwiftUI

/// Why listening could not start, as a sentence the user can act on.
private enum SpeechCaptureError: LocalizedError {
    case noMicrophone

    var errorDescription: String? { "No microphone was found. Connect one, or type instead." }
}

/// The audio engine and recogniser. Deliberately not main-actor: the audio tap and the recognition callback run on
/// other queues, and closures made inside a main-actor method would assert there.
private final class SpeechEngine: @unchecked Sendable {
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    /// Starts listening. `onUpdate` gets the transcript so far and whether the recogniser has finished.
    func start(recognizer: SFSpeechRecognizer, onUpdate: @escaping @Sendable (String?, Bool) -> Void) throws {
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.record, mode: .measurement, options: .duckOthers)
        try session.setActive(true, options: .notifyOthersOnDeactivation)
        #endif
        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        // With no input device the format is empty, and `installTap` would raise an exception Swift cannot catch.
        guard format.sampleRate > 0, format.channelCount > 0 else { throw SpeechCaptureError.noMicrophone }
        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        request.addsPunctuation = true
        // Never Apple's servers: `SpeechCapture.start()` refuses a language with no on-device recognition.
        request.requiresOnDeviceRecognition = true
        self.request = request
        // A tap left by an earlier failed start would crash `installTap`, so clear the bus first.
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
        engine.prepare()
        do {
            try engine.start()
        } catch {
            input.removeTap(onBus: 0)
            self.request = nil
            throw error
        }
        task = recognizer.recognitionTask(with: request) { result, error in
            onUpdate(result?.bestTranscription.formattedString, result?.isFinal == true || error != nil)
        }
    }

    func stop() {
        if engine.isRunning { engine.stop() }
        // Always: a start that threw after installing the tap leaves it behind with the engine stopped.
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.finish()
        request = nil
        task = nil
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        #endif
    }
}

/// Live speech to text for Ramble, like Todoist's voice capture: the sheet starts listening as it opens, the words
/// appear as you talk, and the mic button pauses and resumes.
@MainActor @Observable
final class SpeechCapture {
    enum State: Equatable {
        case idle
        case listening
        /// Microphone or speech permission refused.
        case denied
        /// This language has no on-device recognition. Apple's servers would do it, but Cria sends no audio off the device.
        case notOnDevice
        /// No recogniser for this language, or the audio session could not start. Carries a reason when there is one.
        case unavailable(String?)
    }

    private(set) var state = State.idle
    /// Everything recognised since `start()`.
    private(set) var transcript = ""
    private let engine = SpeechEngine()
    /// Identifies the running session, so a late callback from an earlier one cannot touch a new one.
    private var session = UUID()
    /// After `stop()` the recogniser still delivers its last words; they are kept until it says it is final.
    private var awaitingFinal = false
    /// True from `start()` until it settles, so a second tap during the permission prompt does not start twice.
    private var isStarting = false

    var isListening: Bool { state == .listening }
    /// Listening, or finishing the last words. The transcript may still change.
    var isCapturing: Bool { isListening || awaitingFinal }

    /// Only the Settings app can put this right.
    var needsSettings: Bool { state == .denied }

    var problem: String? {
        switch state {
        case .denied: "Allow microphone and speech recognition for Cria in Settings to dictate."
        case .notOnDevice:
            "This device can't recognise speech in your language on its own, and Cria doesn't send audio anywhere else. "
                + "You can still type."
        case .unavailable(let reason): reason ?? "Speech recognition isn't available right now. You can still type."
        default: nil
        }
    }

    func toggle() async {
        if isListening { stop() } else { await start() }
    }

    func start() async {
        guard !isListening, !isStarting else { return }
        isStarting = true
        defer { isStarting = false }
        awaitingFinal = false
        session = UUID()
        transcript = ""
        guard await Self.authorised() else {
            state = .denied
            return
        }
        guard let recognizer = SFSpeechRecognizer(locale: .current) ?? SFSpeechRecognizer() else {
            state = .unavailable(nil)
            return
        }
        guard recognizer.supportsOnDeviceRecognition else {
            state = .notOnDevice
            return
        }
        guard recognizer.isAvailable else {
            state = .unavailable(nil)
            return
        }
        do {
            let current = session
            try engine.start(recognizer: recognizer) { [weak self] text, finished in
                Task { @MainActor in self?.receive(text, finished: finished, session: current) }
            }
            state = .listening
        } catch {
            engine.stop()
            state = .unavailable((error as? SpeechCaptureError)?.errorDescription)
        }
    }

    func stop() {
        guard state == .listening else { return }
        engine.stop()
        state = .idle
        awaitingFinal = true
    }

    /// Stops and waits briefly (up to about a second) for the recogniser's last words, so text read straight after
    /// includes everything said.
    func finish() async {
        stop()
        var waits = 0
        while awaitingFinal && waits < 10 {
            try? await Task.sleep(for: .milliseconds(100))
            waits += 1
        }
        // Late words after this would rewrite text the caller has already used.
        awaitingFinal = false
    }

    private func receive(_ text: String?, finished: Bool, session sender: UUID) {
        guard sender == session, isCapturing else { return }
        if let text { transcript = text }
        if finished {
            awaitingFinal = false
            stop()
        }
    }

    /// Not main-actor: the framework calls the completion handler on another queue, which would trip Swift 6's
    /// isolation check if the closure inherited the main actor.
    private nonisolated static func authorised() async -> Bool {
        let speech = await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
        guard speech else { return false }
        return await AVAudioApplication.requestRecordPermission()
    }
}

/// Stops listening when the microphone is taken away: a phone call or Siri, the headset being unplugged, or the app
/// going to the background. The words so far stay, and the mic button starts again.
struct StopListeningWhenInterrupted: ViewModifier {
    let speech: SpeechCapture
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        #if os(iOS)
        content
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { speech.stop() }
            }
            .task {
                for await _ in Self.interruptions() { speech.stop() }
            }
        #else
        content
        #endif
    }

    #if os(iOS)
    /// The audio session posts these on its own queue, so they are read there and handed over as plain signals.
    private nonisolated static func interruptions() -> AsyncStream<Void> {
        AsyncStream { continuation in
            let center = NotificationCenter.default
            nonisolated(unsafe) let tokens = [
                center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: nil) { note in
                    let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
                    if raw == AVAudioSession.InterruptionType.began.rawValue { continuation.yield() }
                },
                center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: nil) { note in
                    let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
                    if raw == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue { continuation.yield() }
                },
                center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: nil) { _ in
                    continuation.yield()
                }
            ]
            continuation.onTermination = { _ in
                for token in tokens { NotificationCenter.default.removeObserver(token) }
            }
        }
    }
    #endif
}
