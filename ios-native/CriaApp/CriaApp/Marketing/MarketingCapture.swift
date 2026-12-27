#if DEBUG
import CriaKit
import Foundation

/// Marketing screenshots: `scripts/screenshots.sh` launches a Debug build once per scene with
/// `-MarketingCapture <scene> -MarketingReadyFile <path>`. The app then runs against `DemoServer` (no account, no network)
/// with its own database and in-memory credentials, opens the scene and writes the ready file. The script takes the
/// picture from outside the app, so the status bar, keyboard and glass are the real ones.
@MainActor
struct MarketingCapture {
    enum Scene: String {
        case today, quickadd, board, task, upcoming, timeline, browse
    }

    /// Set for the whole launch when the app was started for a screenshot.
    static let current = MarketingCapture(defaults: .standard)

    let scene: Scene
    private let readyFile: URL
    private let isDark: Bool

    private init?(defaults: UserDefaults) {
        guard let name = defaults.string(forKey: "MarketingCapture"), let path = defaults.string(forKey: "MarketingReadyFile"),
              let scene = Scene(rawValue: name) else { return nil }
        self.scene = scene
        readyFile = URL(fileURLWithPath: path)
        isDark = defaults.string(forKey: "MarketingAppearance") == "dark"
    }

    /// A new folder per launch, so the real database is never opened and every scene starts from the same data.
    let dataDirectory = FileManager.default.temporaryDirectory
        .appendingPathComponent("marketing-\(UUID().uuidString)", isDirectory: true)

    func makeCore() -> HTTPCore { HTTPCore(transport: DemoServer(artwork: DemoArtwork.png)) }

    func makeCredentialStore() -> CredentialStore {
        let store = CredentialStore(slot: MemorySlot())
        try? store.save(DemoServer.credentials)
        return store
    }

    /// Before any view reads the preferences: the scene's appearance, project icons, and no notifications (their
    /// permission alert would cover the screen).
    func prepare() {
        try? FileManager.default.createDirectory(at: dataDirectory, withIntermediateDirectories: true)
        var custom = Customisation.default
        custom.projectIcons = DemoContent.projectIcons
        PreferencesStore().save(LocalPreferences(
            colorScheme: isDark ? .dark : .light, notificationsEnabled: false, appIconBadge: false, custom: custom
        ))
        #if os(macOS)
        MarketingStage.prepare()
        #endif
    }

    /// After the first sync: opens the scene, waits for it to settle and reports.
    func show(in model: AppModel, services: AppServices) async {
        #if os(macOS)
        await MarketingStage.arrange(isDark: isDark)
        #endif
        // A project opens on the default view until one has been chosen in it.
        if let view = projectView { UserDefaults.standard.set(view, forKey: GeneralSettings.defaultViewDefaultsKey) }
        for link in links {
            model.pendingURL = URL(string: link)
            try? await Task.sleep(for: .seconds(2))
        }
        try? await Task.sleep(for: .seconds(3))
        let errors = services.coordinator.status.current.errors.map { "\($0.step) \($0.message)" }
        let report = errors.isEmpty ? "ready" : "error: " + errors.joined(separator: "; ")
        try? report.write(to: readyFile, atomically: true, encoding: .utf8)
    }

    private var projectView: String? {
        switch scene {
        case .board: "kanban"
        case .timeline: "gantt"
        default: nil
        }
    }

    private var links: [String] {
        switch scene {
        case .today: return ["cria://today"]
        case .quickadd:
            let line = "Book a table for two tomorrow at 19:30 *family +Home !3"
            let title = line.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
            return ["cria://today", "cria://add?title=\(title)"]
        case .board: return ["cria://project/\(DemoContent.websiteProject)"]
        case .timeline: return ["cria://project/\(DemoContent.kitchenProject)"]
        case .task:
            #if os(macOS)
            // The task opens in the inspector, over its project.
            return ["cria://project/\(DemoContent.tripProject)", "cria://task/\(DemoContent.tripTask)"]
            #else
            return ["cria://task/\(DemoContent.tripTask)"]
            #endif
        case .upcoming: return ["cria://upcoming"]
        // A project that does not exist opens Browse itself.
        case .browse: return ["cria://project/0"]
        }
    }
}
#endif
