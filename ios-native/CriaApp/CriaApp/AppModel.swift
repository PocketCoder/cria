import CriaKit
import Foundation
import Observation
import os
import UserNotifications
import WidgetKit

/// Launch stages, so a hang can be located from Console (subsystem io.cria.app, category launch).
let launchLog = Logger(subsystem: "io.cria.app", category: "launch")

/// Top-level app state: owns the auth session, and once signed in the local store and sync services.
@MainActor @Observable
final class AppModel {
    private(set) var status: AuthStatus = .unknown
    private(set) var services: AppServices?
    private(set) var startupError: String?
    /// A `cria://` link or Spotlight hit that arrived before the shell could act on it.
    var pendingURL: URL?
    let session: AuthSession
    let api: ApiClient
    private let loginService: LoginService
    private let core: HTTPCore
    /// Set while `start()` or `startServicesIfNeeded()` is running, so overlapping calls (a second scene, a sign-in
    /// racing the launch) cannot open the database twice.
    private var isStarting = false
    private var isStartingServices = false
    /// Unsent changes on this device that belong, or may belong, to another account. Nothing syncs until the user answers.
    private(set) var accountChange: AccountChange?
    private var sessionWatch: Task<Void, Never>?
    private var isSigningOut = false
    /// Why "delete local data" did not finish, for an alert. The account is signed out either way.
    private(set) var wipeError: String?
    #if os(macOS)
    /// The Tauri desktop app's stored sign-in, adopted only when the user asks (plan Phase 8). Never read at launch: the
    /// Keychain can block on an access prompt for another app's item.
    let legacyImport: LegacyCredentialImport = {
        let importDone = "cria.tauriCredentialImportDone"
        return LegacyCredentialImport(
            slot: LegacyCredentialImport.tauriSlot(bundleIdentifier: Bundle.main.bundleIdentifier ?? ""),
            hasRun: { UserDefaults.standard.bool(forKey: importDone) },
            markRun: { UserDefaults.standard.set(true, forKey: importDone) })
    }()
    #endif

    init() {
        let (core, credentials) = Self.makeNetwork()
        self.core = core
        let session = AuthSession(store: credentials, core: core, resolver: .shared)
        self.session = session
        self.api = ApiClient(session: session, core: core, resolver: .shared)
        self.loginService = LoginService(core: core, resolver: .shared)
    }

    /// The real network and Keychain, or the demo server in a Debug build launched for a marketing screenshot.
    private static func makeNetwork() -> (HTTPCore, CredentialStore) {
        #if DEBUG
        if let capture = MarketingCapture.current {
            capture.prepare()
            return (capture.makeCore(), capture.makeCredentialStore())
        }
        #endif
        return (HTTPCore(), CredentialStore())
    }

    private static func dataDirectory() -> URL {
        #if DEBUG
        if let capture = MarketingCapture.current { return capture.dataDirectory }
        #endif
        return CriaPaths.dataDirectory()
    }

    func start() async {
        guard !isStarting else { return }
        isStarting = true
        defer { isStarting = false }
        watchSession()
        launchLog.info("start: hydrating credentials")
        await session.hydrate()
        status = await session.status
        launchLog.info("start: hydrate finished")
        if case .authenticated(let credentials) = status {
            LinkShareSessionFlag.set(credentials.authMethod == .linkShare)
        }
        await startServicesIfNeeded()
        launchLog.info("start: finished")
    }

    /// The session can end by itself (a revoked or expired sign-in). Without this the app went on looking signed in while
    /// nothing synced. Local data and unsent changes stay for the next sign-in.
    private func watchSession() {
        guard sessionWatch == nil else { return }
        let session = session
        sessionWatch = Task { [weak self] in
            for await change in await session.statusChanges() where change == .unauthenticated {
                await self?.sessionEnded()
            }
        }
    }

    private func sessionEnded() async {
        guard case .authenticated = status, !isSigningOut, await session.status == .unauthenticated else { return }
        launchLog.error("session: ended by the server, signing out")
        await signOut()
    }

    /// The launch safety net: if credentials are still loading after the spinner's grace period, show the sign-in
    /// screen rather than spin forever. A late `hydrate()` still signs the user in.
    func leaveSpinnerIfStuck() {
        guard status == .unknown else { return }
        launchLog.error("start: still unknown after the grace period, showing sign-in")
        status = .unauthenticated
    }

    /// Retries opening the database and services after a startup error or a stall.
    func retryStartup() async {
        launchLog.info("retry requested")
        startupError = nil
        await startServicesIfNeeded()
    }

    #if os(macOS)
    /// User-initiated takeover of the Tauri desktop sign-in. Returns a message to show when nothing was adopted.
    func adoptDesktopSignIn() async -> String? {
        launchLog.info("takeover: reading the desktop app's Keychain item")
        let outcome = await legacyImport.adopt(into: session)
        launchLog.info("takeover: finished")
        switch outcome {
        case .adopted:
            await nameAdoptedAccount()
            status = await session.status
            if case .authenticated(let credentials) = status {
                LinkShareSessionFlag.set(credentials.authMethod == .linkShare)
            }
            await startServicesIfNeeded()
            return nil
        case .nothingToAdopt:
            return "No usable sign-in from the Cria desktop app was found, or access was refused. Sign in below."
        case .timedOut:
            return "The Keychain did not answer. If macOS showed an access prompt, answer it and try again, or sign in below."
        case .saveFailed:
            return "The sign-in was found but could not be saved to the Keychain. Sign in below."
        }
    }
    #endif

    #if os(macOS)
    /// The desktop app's sign-in does not say whose it is: ask the server, so another account's data is not reused.
    private func nameAdoptedAccount() async {
        guard case .authenticated(var credentials) = await session.status, credentials.account == nil,
              let user = try? await api.currentUser() else { return }
        // A refresh during that read may have replaced the tokens.
        if case .authenticated(let current) = await session.status { credentials = current }
        credentials.account = String(user.id)
        try? await session.signIn(credentials)
    }
    #endif

    func signedIn(_ result: SignInResult) async throws {
        try await session.signIn(result.credentials)
        status = await session.status
        if case .authenticated = status {
            LinkShareSessionFlag.set(result.credentials.authMethod == .linkShare)
        }
        await startServicesIfNeeded()
    }

    /// `wipeLocalData` also deletes the database, queued blobs and cached backgrounds.
    func signOut(wipeLocalData: Bool = false) async {
        isSigningOut = true
        defer { isSigningOut = false }
        accountChange = nil
        // First, so the widget, extensions and an in-flight reminder pass stop treating the account as signed in.
        SignedInFlag.set(false)
        LinkShareSessionFlag.set(false)
        await services?.stop()
        services = nil
        TimeTracker.shared.reset()
        await session.signOut()
        status = await session.status
        // The previous account's task titles must not stay in system search, Notification Centre or on the Home Screen.
        let center = UNUserNotificationCenter.current()
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
        AppIconBadge.clear()
        await SpotlightIndexer.shared.clear()
        if wipeLocalData { await wipeLocalFiles() }
        // After any wipe, so the widget does not read the old database one last time.
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Gives the views that still hold the store a moment to go away before the files are deleted, so the database is
    /// not unlinked while open. A failure is reported, not hidden.
    private func wipeLocalFiles() async {
        try? await Task.sleep(nanoseconds: 600_000_000)
        do {
            try LocalDataWipe.wipe(root: Self.dataDirectory())
            LocalDataWipe.forgetAccount()
            CommentDrafts.shared.reload()
            wipeError = nil
        } catch {
            wipeError = ErrorMessage.text(for: error)
        }
    }

    func dismissWipeError() {
        wipeError = nil
    }

    func setSyncActive(_ isActive: Bool) async {
        // The Keychain was not readable at launch (before first unlock): try again now the user is here.
        if isActive, case .unauthenticated = status, await session.credentialsUnavailable { await start() }
        await services?.coordinator.setActive(isActive)
    }

    /// The Mac: the periodic sync never pauses (a window in the background, hidden or closed to the menu bar still
    /// syncs, so another device's changes are there when the user looks), and coming to the front pulls at once.
    func keepSyncing(pullNow: Bool) async {
        await setSyncActive(true)
        if pullNow { await services?.coordinator.tick() }
    }

    func makeLoginModel() -> LoginViewModel {
        LoginViewModel(service: loginService) { [weak self] result in
            try await self?.signedIn(result)
        }
    }

    private func startServicesIfNeeded() async {
        guard case .authenticated(let credentials) = status, services == nil, !isStartingServices, accountChange == nil
        else { return }
        isStartingServices = true
        defer { isStartingServices = false }
        do {
            let root = Self.dataDirectory()
            launchLog.info("services: opening database")
            try CriaPaths.moveDataIntoGroup()
            guard let database = try openDatabase(root: root, for: AccountIdentity(credentials)) else { return }
            // Only once the data is known to be this account's: the widget and extensions write to it on this flag. A
            // Keychain that is not readable yet (before first unlock) never clears it, so the widget does not go blank.
            SignedInFlag.set(true)
            launchLog.info("services: database open, building services")
            let built = await AppServices(
                api: api,
                store: CriaStore(database: database),
                blobDirectory: root.appendingPathComponent("blobs", isDirectory: true),
                settings: UserSettingsService(session: session, core: core, resolver: .shared)
            )
            services = built
            startupError = nil
            launchLog.info("services: ready")
            Task {
                await built.start()
                #if DEBUG
                await MarketingCapture.current?.show(in: self, services: built)
                #endif
            }
            if credentials.account == nil, credentials.authMethod != .linkShare {
                Task { await recordOwner(credentials, services: built) }
            }
        } catch {
            launchLog.error("services: failed: \(String(describing: error), privacy: .public)")
            startupError = ErrorMessage.text(for: error)
        }
    }
}

extension AppModel {
    /// A sign-in stored by an older version does not say whose it is. Asked once per launch, so that a later sign-in can
    /// tell whether the data is its own.
    private func recordOwner(_ credentials: Credentials, services built: AppServices) async {
        guard let user = try? await api.currentUser(), services === built else { return }
        let identity = AccountIdentity(serverURL: credentials.serverURL, account: String(user.id))
        try? built.store.claim(for: identity)
    }

    /// Opens the database for this account. Another account's data with nothing left to send is replaced; with unsent
    /// changes it returns nil and `accountChange` asks, because sent from here they would change the wrong tasks.
    private func openDatabase(root: URL, for identity: AccountIdentity) throws -> CriaDatabase? {
        let url = CriaPaths.databaseURL(root: root)
        var database = try CriaDatabase.open(at: url)
        switch try CriaStore(database: database).accountDecision(for: identity) {
        case .proceed:
            break
        case .replace:
            launchLog.info("services: replacing another account's data")
            try database.close()
            try LocalDataWipe.wipe(root: root)
            LocalDataWipe.forgetAccount()
            CommentDrafts.shared.reload()
            database = try CriaDatabase.open(at: url)
        case .ask(let unsent, let server, let ownerKnown):
            launchLog.info("services: unsent changes from another sign-in, asking")
            try database.close()
            // The widget and extensions must not use this data while it is undecided.
            SignedInFlag.set(false)
            accountChange = AccountChange(unsent: unsent, server: server, ownerKnown: ownerKnown)
            return nil
        }
        try CriaStore(database: database).claim(for: identity)
        return database
    }

    /// The answer to `accountChange`: delete the old data, or (only offered when its owner is not known) take it over.
    func resolveAccountChange(keepChanges: Bool) async {
        guard accountChange != nil, case .authenticated(let credentials) = status else { return }
        do {
            let root = Self.dataDirectory()
            if keepChanges {
                let database = try CriaDatabase.open(at: CriaPaths.databaseURL(root: root))
                try CriaStore(database: database).claim(for: AccountIdentity(credentials))
                try database.close()
            } else {
                try LocalDataWipe.wipe(root: root)
                LocalDataWipe.forgetAccount()
                CommentDrafts.shared.reload()
            }
            startupError = nil
        } catch {
            startupError = ErrorMessage.text(for: error)
        }
        accountChange = nil
        await startServicesIfNeeded()
    }
}

/// See `AppModel.accountChange`.
struct AccountChange: Equatable {
    let unsent: Int
    /// The server the changes were made for, when known.
    let server: String?
    let ownerKnown: Bool
}
