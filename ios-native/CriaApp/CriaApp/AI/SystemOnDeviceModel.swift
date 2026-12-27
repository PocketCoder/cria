import CriaKit
import Foundation
import Observation
import os
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Apple's on-device model (Foundation Models, iOS 26 with Apple Intelligence). Older systems and devices report
/// `unsupportedOS`, and the app then shows no AI buttons.
struct SystemOnDeviceModel: OnDeviceModel {
    private static let log = Logger(subsystem: "io.cria.app", category: "ai")

    func availability() async -> String {
        #if canImport(FoundationModels)
        if #available(iOS 26, macOS 26, *) {
            switch SystemLanguageModel.default.availability {
            case .available: return AIFeatures.available
            case .unavailable(let reason): return "unavailable: \(reason)"
            }
        }
        #endif
        return "unsupportedOS"
    }

    func generate(instructions: String, prompt: String) async throws -> String {
        #if canImport(FoundationModels)
        if #available(iOS 26, macOS 26, *) {
            do {
                let session = LanguageModelSession(instructions: instructions)
                return try await session.respond(to: prompt).content
            } catch is CancellationError {
                throw AIModelError(message: "cancelled")
            } catch {
                // The screen shows a plain sentence, so the detail is kept here. Private: it can quote the task's text.
                Self.log.error("generate failed: \(String(describing: error), privacy: .private)")
                throw AIModelError(message: String(describing: error))
            }
        }
        #endif
        throw AIModelError(message: "unsupportedOS")
    }
}

struct AIModelError: Error, CustomStringConvertible {
    let message: String
    var description: String { message }

    /// What a screen shows when an AI action fails: the model's own errors by code, anything else (the store, say) as
    /// elsewhere in the app.
    static func text(for error: any Error) -> String {
        guard let error = error as? AIModelError else { return ErrorMessage.text(for: error) }
        return AIPrompts.errorMessage(error.message)
    }
}

/// Whether the AI buttons show. Checked once per launch and again on demand; defaults to hidden until known.
@MainActor @Observable
final class AIStatus {
    static let shared = AIStatus()

    let features = AIFeatures(model: SystemOnDeviceModel())
    private(set) var isOfferable = false
    private(set) var reason: String?

    /// Called on every task, quick-add and settings open. Writing an unchanged value still invalidates every view
    /// that reads it, so only a change is written.
    func refresh() async {
        let next = await features.unavailableReason()
        if next != reason { reason = next }
        let offerable = AIFeatures.isOfferable(reason: next)
        if offerable != isOfferable { isOfferable = offerable }
    }

    /// Text for the button's disabled state, nil when ready to run.
    var notReadyMessage: String? {
        reason.map { AIPrompts.errorMessage($0) }
    }
}
