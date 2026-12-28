// Mirrored by hand in cc:, ato? and nee. Keep the three Shared directories identical.
import AppKit
import Combine
import Sparkle

/// Only an installation already staged by Sparkle may be resumed without a click.
struct LockedUpdate {
    private(set) var pending: String?
    private(set) var resuming: String?
    private(set) var requestingQuit = false
    private(set) var quitCancelled = false

    static func canRelaunch(optedIn: Bool, idle: Bool, session: [String: Any]?) -> Bool {
        // An absent lock flag is normal while unlocked. Never infer a lock from sleep or inactivity.
        optedIn && idle && session?["CGSSessionScreenIsLocked"] as? Bool == true
    }

    mutating func staged(_ version: String) {
        pending = version
    }

    mutating func begin(safe: Bool) -> Bool {
        guard safe, let pending, resuming == nil, !requestingQuit else { return false }
        resuming = pending
        return true
    }

    mutating func confirm(version: String, installing: Bool, safe: Bool) -> Bool {
        let expected = resuming
        resuming = nil
        guard installing, version == expected, version == pending, safe else { return false }
        requestingQuit = true
        pending = nil
        return true
    }

    mutating func allowQuit(safe: Bool) -> Bool {
        guard requestingQuit else { return true }
        requestingQuit = false
        quitCancelled = !safe
        return safe
    }
}

/// Drives Sparkle without its own windows; `AppAbout` renders `status` inside the settings panel.
@MainActor
final class AppUpdateController: NSObject, ObservableObject, SPUUserDriver, SPUUpdaterDelegate {
    enum Status: Equatable {
        case idle
        case message(String, isError: Bool)
        case askingPermission
        case checking
        case available(version: String, info: URL?, informationOnly: Bool)
        case downloading(fraction: Double?)
        case preparing(fraction: Double)
        case readyToInstall
        case installing

        var summary: String? {
            switch self {
            case .idle, .message: nil
            case .askingPermission: "Automatic checks?"
            case .checking: "Checking…"
            case .available(let version, _, _): "\(version) available"
            case .downloading: "Downloading…"
            case .preparing: "Preparing…"
            case .readyToInstall: "Relaunch"
            case .installing: "Installing…"
            }
        }

        var releaseNotes: URL? {
            guard case let .available(_, info, false) = self else { return nil }
            return info
        }
    }

    @Published private(set) var status = Status.idle
    @Published private(set) var canCheckForUpdates = false
    /// False for builds without a feed and signing key, which never start the updater.
    @Published private(set) var isConfigured = false
    var isIdleForUpdate: () -> Bool = { false }
    private var lockedUpdate = LockedUpdate()
    private var retryQuit: (() -> Void)?
    private var lockWatch: Task<Void, Never>?
    @Published private(set) var stagedVersion: String?
    var summary: String? { status.summary ?? stagedVersion.map { "\($0) ready" } }

    private static let lockPreference = "relaunchForUpdatesWhenLocked"
    var relaunchWhenLocked: Bool {
        get { UserDefaults.standard.bool(forKey: Self.lockPreference) }
        set {
            objectWillChange.send()
            UserDefaults.standard.set(newValue, forKey: Self.lockPreference)
            watchForLock()
        }
    }

    private var optedIn: Bool { checksAutomatically && installsAutomatically && relaunchWhenLocked }

    private var safeToRelaunch: Bool {
        LockedUpdate.canRelaunch(optedIn: optedIn, idle: isIdleForUpdate(),
                                 session: CGSessionCopyCurrentDictionary() as? [String: Any])
    }

    func allowsTermination() -> Bool {
        guard lockedUpdate.requestingQuit else { return true }
        let safe = safeToRelaunch
        let allowed = lockedUpdate.allowQuit(safe: safe)
        if !allowed { offerManualRetry() }
        return allowed
    }

    private func offerManualRetry() {
        guard lockedUpdate.quitCancelled, let retryQuit else { return }
        self.retryQuit = nil
        status = .readyToInstall
        choiceReply = { choice in
            if choice == .install { retryQuit() }
        }
    }

    var onNeedsAttention: () -> Void = {}
    private(set) var updater: SPUUpdater!

    private var availabilityObserver: AnyCancellable?
    private var permissionReply: ((SUUpdatePermissionResponse) -> Void)?
    private var choiceReply: ((SPUUserUpdateChoice) -> Void)?
    private var cancellation: (() -> Void)?
    private var resultExpiry: Task<Void, Never>?
    private var expectedLength: UInt64 = 0
    private var receivedLength: UInt64 = 0

    override init() {
        super.init()
        updater = SPUUpdater(hostBundle: .main, applicationBundle: .main, userDriver: self, delegate: self)
        availabilityObserver = updater.publisher(for: \.canCheckForUpdates)
            .receive(on: RunLoop.main)
            .sink { [weak self] in self?.canCheckForUpdates = $0 }
    }

    func start() {
        let feedURL = (Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String).flatMap(URL.init(string:))
        let publicKey = (Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard feedURL?.scheme == "https", feedURL?.host != nil, publicKey?.isEmpty == false else {
            status = .message("Updates aren’t configured for this build.", isError: false)
            return
        }
        do {
            try updater.start()
            isConfigured = true
        } catch {
            status = .message(error.localizedDescription, isError: true)
        }
    }

    // MARK: Preferences

    var checksAutomatically: Bool {
        get { updater.automaticallyChecksForUpdates }
        set {
            objectWillChange.send()
            updater.automaticallyChecksForUpdates = newValue
            watchForLock()
        }
    }

    var installsAutomatically: Bool {
        get { updater.automaticallyDownloadsUpdates }
        set {
            objectWillChange.send()
            updater.automaticallyDownloadsUpdates = newValue
            watchForLock()
        }
    }

    func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem,
                 immediateInstallationBlock: @escaping () -> Void) -> Bool {
        lockedUpdate.staged(item.versionString)
        stagedVersion = item.displayVersionString
        watchForLock()
        // Retaining the immediate installer would suspend Sparkle's scheduler until the next lock.
        return false
    }

    private func watchForLock() {
        lockWatch?.cancel()
        lockWatch = nil
        guard lockedUpdate.pending != nil, optedIn else { return }
        lockWatch = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(20)) } catch { return }
                guard let self, self.optedIn, self.lockedUpdate.pending != nil else { return }
                guard self.canCheckForUpdates, !self.updater.sessionInProgress,
                      self.choiceReply == nil else { continue }
                let safe = self.safeToRelaunch
                if self.lockedUpdate.begin(safe: safe) {
                    // Sparkle resumes the installer on a check. Revalidate the actual stage in showUpdateFound.
                    self.updater.checkForUpdates()
                    return
                }
            }
        }
    }

    private func clearStagedUpdate() {
        lockWatch?.cancel()
        lockWatch = nil
        lockedUpdate = LockedUpdate()
        retryQuit = nil
        stagedVersion = nil
    }

    // MARK: User actions

    func checkForUpdates() {
        updater.checkForUpdates()
    }

    func allowAutomaticChecks(_ allow: Bool) {
        let reply = permissionReply
        permissionReply = nil
        status = .idle
        reply?(SUUpdatePermissionResponse(automaticUpdateChecks: allow, sendSystemProfile: false))
    }

    func install() {
        guard case let .available(_, info, informationOnly) = status, informationOnly else {
            return reply(.install)
        }
        // Information-only items cannot be installed in place; their page explains the manual steps.
        if let info { NSWorkspace.shared.open(info) }
        reply(.dismiss)
    }

    func later() {
        clearStagedUpdate()
        reply(.dismiss)
    }

    func cancel() {
        let cancellation = cancellation
        self.cancellation = nil
        cancellation?()
    }

    /// Keep the reason visible when this build cannot check for updates.
    func clearResult() {
        if case .message = status, canCheckForUpdates { status = .idle }
    }

    private func showResult(_ text: String, isError: Bool) {
        status = .message(text, isError: isError)
        resultExpiry?.cancel()
        resultExpiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(isError ? 10 : 4))
            guard !Task.isCancelled else { return }
            self?.clearResult()
        }
    }

    private func reply(_ choice: SPUUserUpdateChoice) {
        let reply = choiceReply
        choiceReply = nil
        reply?(choice)
    }

    // MARK: SPUUserDriver

    func show(_ request: SPUUpdatePermissionRequest, reply: @escaping (SUUpdatePermissionResponse) -> Void) {
        permissionReply = reply
        status = .askingPermission
        onNeedsAttention()
    }

    func showUserInitiatedUpdateCheck(cancellation: @escaping () -> Void) {
        self.cancellation = cancellation
        status = .checking
    }

    func showUpdateFound(
        with appcastItem: SUAppcastItem,
        state: SPUUserUpdateState,
        reply: @escaping (SPUUserUpdateChoice) -> Void
    ) {
        if lockedUpdate.resuming != nil {
            let safe = safeToRelaunch
            if lockedUpdate.confirm(version: appcastItem.versionString,
                                    installing: state.stage == .installing && !appcastItem.isInformationOnlyUpdate,
                                    safe: safe) {
                stagedVersion = nil
                status = .installing
                reply(.install)
                return
            }
            if state.stage == .installing, lockedUpdate.pending == appcastItem.versionString {
                reply(.dismiss)
                watchForLock()
                return
            }
        }
        clearStagedUpdate()
        offerUpdate(version: appcastItem.displayVersionString, info: appcastItem.infoURL,
                    informationOnly: appcastItem.isInformationOnlyUpdate, userInitiated: state.userInitiated,
                    reply: reply)
    }

    func offerUpdate(version: String, info: URL?, informationOnly: Bool, userInitiated: Bool,
                     reply: @escaping (SPUUserUpdateChoice) -> Void) {
        cancellation = nil
        choiceReply = reply
        // Scheduled offers are surfaced by the settings badge without stealing focus.
        status = .available(version: version, info: info, informationOnly: informationOnly)
    }

    // The appcasts carry a link instead of release notes.
    func showUpdateReleaseNotes(with downloadData: SPUDownloadData) {}
    func showUpdateReleaseNotesFailedToDownloadWithError(_ error: Error) {}

    // Sparkle words its results in the system language whenever the host bundle carries that
    // localization, which would put one translated sentence into an English interface.
    func showUpdateNotFoundWithError(_ error: Error, acknowledgement: @escaping () -> Void) {
        clearStagedUpdate()
        showResult("You’re up to date.", isError: false)
        acknowledgement()
    }

    func showUpdaterError(_ error: Error, acknowledgement: @escaping () -> Void) {
        if lockedUpdate.resuming != nil || lockedUpdate.requestingQuit { clearStagedUpdate() }
        showResult("Couldn’t check for updates.", isError: true)
        acknowledgement()
    }

    func showDownloadInitiated(cancellation: @escaping () -> Void) {
        self.cancellation = cancellation
        expectedLength = 0
        receivedLength = 0
        status = .downloading(fraction: nil)
    }

    func showDownloadDidReceiveExpectedContentLength(_ expectedContentLength: UInt64) {
        expectedLength = expectedContentLength
    }

    func showDownloadDidReceiveData(ofLength length: UInt64) {
        receivedLength += length
        status = .downloading(
            fraction: expectedLength > 0 ? min(1, Double(receivedLength) / Double(expectedLength)) : nil
        )
    }

    func showDownloadDidStartExtractingUpdate() {
        cancellation = nil
        status = .preparing(fraction: 0)
    }

    func showExtractionReceivedProgress(_ progress: Double) {
        status = .preparing(fraction: min(1, max(0, progress)))
    }

    func showReady(toInstallAndRelaunch reply: @escaping (SPUUserUpdateChoice) -> Void) {
        choiceReply = reply
        status = .readyToInstall
        onNeedsAttention()
    }

    func showInstallingUpdate(
        withApplicationTerminated applicationTerminated: Bool,
        retryTerminatingApplication: @escaping () -> Void
    ) {
        status = .installing
        if lockedUpdate.requestingQuit || lockedUpdate.quitCancelled {
            retryQuit = retryTerminatingApplication
            offerManualRetry()
        }
    }

    func showUpdateInstalledAndRelaunched(_ relaunched: Bool, acknowledgement: @escaping () -> Void) {
        acknowledgement()
    }

    func showUpdateInFocus() {
        onNeedsAttention()
    }

    func dismissUpdateInstallation() {
        if lockedUpdate.requestingQuit || lockedUpdate.quitCancelled || lockedUpdate.resuming != nil {
            clearStagedUpdate()
        }
        choiceReply = nil
        cancellation = nil
        // Sparkle ends the session right after an acknowledged result; keep that result readable.
        if case .message = status { return }
        status = .idle
    }
}
