import Foundation

/// The text a screen shows for a thrown error. `String(describing:)` reads well only for errors that describe
/// themselves; a decoding failure or a Foundation error prints its internals, so every message shown to the user
/// goes through here instead. Logs keep the raw description.
public enum ErrorMessage {
    public static func text(for error: any Error) -> String {
        switch error {
        case is CancellationError:
            return "Cancelled."
        case is DecodingError:
            return "The server sent a reply Cria could not read. Check that the server is a Vikunja server and try again."
        case let error as URLError:
            return error.localizedDescription
        case let error as LocalizedError:
            if let text = error.errorDescription { return text }
        default:
            break
        }
        if let error = error as? CustomStringConvertible {
            let text = error.description
            if !text.isEmpty { return text }
        }
        return "Something unexpected happened (\(String(describing: type(of: error))))."
    }
}
