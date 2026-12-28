import Foundation

public extension ApiClient {
    /// `supportsTimeTracking` for callers that remember the answer: throws when the server could not be asked, so a
    /// brief fault is not taken for "no time tracking".
    func checkTimeTracking() async throws -> Bool {
        let server = try await info()
        guard await currentVersion() == .apiV2 else { return false }
        return server.proFeatures.contains("time_tracking")
    }
}
