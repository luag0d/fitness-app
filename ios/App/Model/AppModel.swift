import BackgroundTasks
import BandKit
import Foundation
import Observation
import UIKit
import UniformTypeIdentifiers

/// The band chosen once; its identifier is enough to reconnect without scanning.
struct RememberedBand: Codable, Equatable {
    let id: UUID
    let name: String

    private static let key = "rememberedBand"

    static func load() -> RememberedBand? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(RememberedBand.self, from: data)
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}

/// Settings and times of the automatic sync, kept in UserDefaults (readable while locked).
enum SyncDefaults {
    private static let autoSyncKey = "autoSync"
    private static let lastCompletedKey = "lastCompletedSyncAt"
    private static let lastAttemptKey = "lastSyncAttemptAt"

    /// On unless switched off.
    static var autoSync: Bool {
        get { UserDefaults.standard.object(forKey: autoSyncKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: autoSyncKey) }
    }

    static var lastCompletedAt: Date? {
        get { UserDefaults.standard.object(forKey: lastCompletedKey) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: lastCompletedKey) }
    }

    static var lastAttemptAt: Date? {
        get { UserDefaults.standard.object(forKey: lastAttemptKey) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: lastAttemptKey) }
    }
}

/// Date of the last complete export, kept in UserDefaults like `SyncDefaults`.
enum ExportDefaults {
    private static let lastExportKey = "lastExportAt"

    static var lastExportAt: Date? {
        get { UserDefaults.standard.object(forKey: lastExportKey) as? Date }
        set { UserDefaults.standard.set(newValue, forKey: lastExportKey) }
    }
}

enum ExportState: Equatable {
    case none
    case running(notifications: Int)
    case ready(ExportResult, ExportCheck)
    case failed(String)
}

/// Location of the database: Application Support, excluded from backups, so the
/// health data stays on this iPhone and never ends up in iCloud. Readable after the
/// first unlock, so the sync can write while the iPhone is locked.
enum StoreLocation {
    static func databasePath() throws -> String {
        try directory().appendingPathComponent("fitness.sqlite").path
    }

    /// The folder "Daten" for the database and the profile (profil.json).
    static func directory() throws -> URL {
        let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                               appropriateFor: nil, create: true)
        var directory = base.appendingPathComponent("Daten", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)
        // Not .complete: then SQLite could not write while the iPhone is locked.
        // New files in the directory (database, WAL, SHM) inherit this class.
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication],
                                              ofItemAtPath: directory.path)
        return directory
    }
}

/// State and actions of the screen. One SyncSession per connection, so the
/// handshake runs exactly once per connection; on that connection any number of
/// downloads run one after another.
///
/// Automatic sync (step 4): with `autoSync` on, the app keeps an open connection
/// request for the remembered band and asks `AutoSyncPolicy` on every wake-up
/// (connected, foreground, band activity, background refresh) whether to download.
@MainActor
@Observable
final class AppModel {
    enum Phase: Equatable {
        case idle
        case scanning
        case connecting
        case preparing
        case ready
        case downloading
    }

    static let refreshTaskID = "de.fitnesstracker.app.sync"

    private(set) var bluetooth: BluetoothState = .unknown
    private(set) var phase: Phase = .idle
    private(set) var discovered: [DiscoveredBand] = []
    private(set) var rememberedBand: RememberedBand?
    private(set) var connectedName: String?
    private(set) var report: SessionReport?
    private(set) var log: [String] = []
    private(set) var storedNotifications: Int?
    /// Size of the database in bytes, nil until read or if reading failed.
    private(set) var storedBytes: Int?
    private(set) var storeError: String?
    private(set) var export: ExportState = .none
    private(set) var reportCopied = false
    /// Time of the last export whose check matched, nil if there was none.
    private(set) var lastExportAt = ExportDefaults.lastExportAt
    private(set) var autoSync = SyncDefaults.autoSync
    private(set) var lastCompletedSyncAt = SyncDefaults.lastCompletedAt
    /// Trigger of the running download, nil if none runs.
    private(set) var runningTrigger: SyncTrigger?
    /// The latest full downloads of all connections, newest first.
    private(set) var recentSyncs: [DownloadSummary] = []
    /// "Puls heute" from the derived heart rates, nil until the first evaluation.
    private(set) var heartToday: HeartDaySummary?
    /// True while deriving needs more than one step, e.g. the first run after an update
    /// that works through all stored notifications. Today's values come last.
    private(set) var derivingHeartRates = false

    private let central = BandCentral()
    private let policy = AutoSyncPolicy.standard
    @ObservationIgnored private var store: SQLiteStore?
    @ObservationIgnored private var session: SyncSession?
    @ObservationIgnored private var sessionWasReady = false
    @ObservationIgnored private var runningMode: DownloadMode?
    @ObservationIgnored private var failuresInRow = 0
    @ObservationIgnored private var reconnectNotBefore: Date?
    @ObservationIgnored private var reconnectTask: Task<Void, Never>?
    @ObservationIgnored private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var scanTimeout: Task<Void, Never>?
    @ObservationIgnored private var evaluationTask: Task<Void, Never>?
    @ObservationIgnored private var evaluateAgain = false
    /// "Daten und Export" was left while the export ran: delete the file once it is done.
    @ObservationIgnored private var discardAfterExport = false

    init() {
        do {
            store = try SQLiteStore(path: try StoreLocation.databasePath())
        } catch {
            storeError = "Speicher lässt sich nicht öffnen: \(error)"
        }
        rememberedBand = RememberedBand.load()
        // An export file left over from the last run is not needed any more.
        try? FileManager.default.removeItem(at: Self.exportDirectory)
        let events = central.events
        Task {
            for await event in events { self.handle(event) }
        }
        Task { await refreshStoredCount() }
    }

    var statusText: String {
        switch phase {
        case .idle: "Nicht verbunden"
        case .scanning: "Suche läuft"
        case .connecting: autoSync ? "Warte auf \(rememberedBand?.name ?? "Armband") …" : "Verbinde …"
        case .preparing: "Koppeln und Handshake …"
        case .ready: "Bereit: \(connectedName ?? "Armband")"
        case .downloading:
            runningTrigger.map { $0 == .manual ? "Download läuft" : "Automatischer Sync läuft" } ?? "Download läuft"
        }
    }

    /// True if stored data has not been exported completely for 7 days. The export is the
    /// only backup, the database is excluded from backups.
    var exportDue: Bool {
        ExportReminder.isDue(lastExportAt: lastExportAt, now: Date()) && (storedNotifications ?? 0) > 0
    }

    // MARK: - Actions

    func startScan() {
        guard bluetooth == .poweredOn, phase == .idle else { return }
        discovered = []
        phase = .scanning
        central.startScan()
        scanTimeout?.cancel()
        scanTimeout = Task {
            try? await Task.sleep(for: .seconds(30))
            guard !Task.isCancelled, self.phase == .scanning else { return }
            self.stopScan()
        }
    }

    func stopScan() {
        scanTimeout?.cancel()
        central.stopScan()
        if phase == .scanning { phase = .idle }
    }

    func connect(to band: DiscoveredBand) {
        rememberedBand = RememberedBand(id: band.id, name: band.name)
        rememberedBand?.save()
        failuresInRow = 0
        reconnectNotBefore = nil
        connect(id: band.id)
    }

    func connectRemembered() {
        guard let band = rememberedBand else { return }
        failuresInRow = 0
        reconnectNotBefore = nil
        connect(id: band.id)
    }

    /// Disconnecting by hand also switches the automatic sync off, otherwise it would
    /// reconnect at once.
    func disconnect() {
        if autoSync { setAutoSync(false) }
        reconnectTask?.cancel()
        reconnectTask = nil
        central.disconnect()
        if phase == .connecting { phase = .idle }
    }

    func setAutoSync(_ enabled: Bool) {
        guard enabled != autoSync else { return }
        autoSync = enabled
        SyncDefaults.autoSync = enabled
        appendLog(enabled ? "Automatischer Sync an" : "Automatischer Sync aus")
        if enabled {
            failuresInRow = 0
            reconnectNotBefore = nil
            autoConnectIfNeeded()
            considerSync(.foreground)
        } else if phase == .connecting {
            // An open request without timeout would otherwise wait forever.
            central.disconnect()
        }
    }

    func startDownload(_ mode: DownloadMode, trigger: SyncTrigger = .manual) {
        guard let session, phase == .ready else { return }
        phase = .downloading
        runningTrigger = trigger
        runningMode = mode
        if mode == .full {
            let now = Date()
            SyncDefaults.lastAttemptAt = now
        }
        // By hand the user waits in front of the screen; an automatic sync may let it lock.
        if trigger == .manual { UIApplication.shared.isIdleTimerDisabled = true }
        beginBackgroundTime()
        if isActive { startRefreshLoop() }
        Task {
            do {
                try await session.startDownload(mode, trigger: trigger)
            } catch {
                // The session reports the end itself (downloadFinished), here only the reason.
                self.appendLog("Download nicht gestartet: \(error)")
            }
        }
    }

    func abortDownload() {
        guard let session else { return }
        Task { await session.abortDownload() }
    }

    func createExport() {
        guard let store else { return }
        if case .running = export { return }
        export = .running(notifications: 0)
        discardAfterExport = false
        Task {
            do {
                let directory = Self.exportDirectory
                try? FileManager.default.removeItem(at: directory)
                // Readable only while the iPhone is unlocked or the file is open, e.g. while sharing.
                let protection: [FileAttributeKey: Any] = [.protectionKey: FileProtectionType.completeUnlessOpen]
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true,
                                                        attributes: protection)
                let url = directory.appendingPathComponent(Exporter.fileName(at: Date()))
                let result = try await Exporter.write(store: store, to: url, appVersion: AppInfo.label) { count in
                    Task { @MainActor in self.exportProgress(count) }
                }
                try FileManager.default.setAttributes(protection, ofItemAtPath: url.path)
                let check = try await Task.detached(priority: .userInitiated) { try Exporter.verify(url) }.value
                self.export = .ready(result, check)
                // Left before it was done, the file could not be shared, so it does not count.
                if check.matches(result), !self.discardAfterExport {
                    let now = Date()
                    self.lastExportAt = now
                    ExportDefaults.lastExportAt = now
                }
                self.appendLog("Export: \(result.notifications) Pakete, \(result.sessions) Sitzungen, Kontrolle \(check.matches(result) ? "vollständig" : "UNVOLLSTÄNDIG")")
            } catch {
                // While the iPhone is locked the finished file cannot be opened again for the check.
                self.export = .failed(UIApplication.shared.isProtectedDataAvailable
                    ? "Export fehlgeschlagen: \(error)"
                    : "Export unterbrochen, weil das iPhone gesperrt war. Entsperren und neu exportieren.")
            }
            if self.discardAfterExport {
                self.discardAfterExport = false
                self.discardExport()
            }
        }
    }

    /// Folder of the export file in tmp. It is emptied at launch and when "Daten und Export"
    /// is left, so the file does not stay on the iPhone after sharing.
    private static var exportDirectory: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Export", isDirectory: true)
    }

    /// Deletes the export file and forgets it. A running export is deleted once it is done.
    func discardExport() {
        if case .running = export {
            discardAfterExport = true
            return
        }
        try? FileManager.default.removeItem(at: Self.exportDirectory)
        export = .none
    }

    /// "Daten und Export" is shown again: a running export stays for sharing.
    func keepExport() {
        discardAfterExport = false
    }

    /// Copies the measurement report (JSON) of the current or most recent session.
    func copyReport() {
        Task {
            var current = report
            if let session { current = await session.report() }
            if current == nil, let store { current = try? await store.sessions().last }
            guard let current, let data = try? SessionReport.encoder(pretty: true).encode(current) else {
                self.appendLog("Noch kein Messprotokoll vorhanden")
                return
            }
            // Only on this iPhone, not via Universal Clipboard, and gone after ten minutes.
            UIPasteboard.general.setItems([[UTType.utf8PlainText.identifier: String(decoding: data, as: UTF8.self)]],
                                          options: [.localOnly: true, .expirationDate: Date().addingTimeInterval(10 * 60)])
            self.reportCopied = true
            try? await Task.sleep(for: .seconds(2))
            self.reportCopied = false
        }
    }

    // MARK: - Wake-ups

    /// The app came to the foreground.
    func appBecameActive() {
        autoConnectIfNeeded()
        considerSync(.foreground)
        if phase == .downloading { startRefreshLoop() }
        Task {
            await refreshStoredCount()
            await loadRecentSyncs()
        }
        refreshEvaluation()
    }

    // MARK: - Evaluation

    /// Derives heart rates from new notifications, then evaluates today. Runs after a
    /// finished download, when the app comes to the foreground and on a new day. Only
    /// one run at a time; a call during a run starts one more afterwards.
    func refreshEvaluation() {
        guard let store else { return }
        if evaluationTask != nil {
            evaluateAgain = true
            return
        }
        evaluationTask = Task {
            repeat {
                evaluateAgain = false
                await evaluate(store)
            } while evaluateAgain
            evaluationTask = nil
        }
    }

    private func evaluate(_ store: SQLiteStore) async {
        defer { derivingHeartRates = false }
        do {
            // Small steps: a sync writing at the same time waits for one step at most.
            var otherVersions = 0
            while true {
                let progress = try await store.deriveHeartRates()
                otherVersions += progress.otherVersions
                if progress.finished { break }
                derivingHeartRates = true
                await Task.yield()
            }
            if otherVersions > 0 {
                appendLog("Auswertung: \(otherVersions) Datensätze in unbekanntem Format übersprungen")
            }
            let calendar = Calendar.current
            let start = calendar.startOfDay(for: Date())
            let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start.addingTimeInterval(86_400)
            let samples = try await store.heartSamples(from: UInt32(start.timeIntervalSince1970),
                                                       to: UInt32(end.timeIntervalSince1970))
            heartToday = await Task.detached(priority: .utility) {
                HeartDay.summary(samples: samples, dayStart: start, calendar: calendar)
            }.value
        } catch {
            appendLog("Auswertung fehlgeschlagen: \(error)")
        }
    }

    /// The app went to the background: no screen updates, ask iOS for a later refresh.
    func appEnteredBackground() {
        stopRefreshLoop()
        scheduleBackgroundRefresh()
    }

    /// iOS granted a background refresh. A started download keeps the app awake through
    /// its own Bluetooth traffic and background time, so the task ends once it is decided.
    func handleBackgroundRefresh(_ task: BGAppRefreshTask) {
        scheduleBackgroundRefresh()
        appendLog("Hintergrund-Aktualisierung")
        autoConnectIfNeeded()
        let decision = considerSync(.backgroundRefresh)
        Task {
            await decision?.value
            task.setTaskCompleted(success: true)
        }
    }

    func scheduleBackgroundRefresh() {
        guard autoSync, rememberedBand != nil else { return }
        let request = BGAppRefreshTaskRequest(identifier: Self.refreshTaskID)
        request.earliestBeginDate = Date().addingTimeInterval(policy.backgroundInterval)
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            appendLog("Hintergrund-Aktualisierung nicht angemeldet: \(error)")
        }
    }

    // MARK: - Automatic sync

    /// Opens a connection request for the remembered band, unless one is open or a
    /// backoff after failures is still running.
    private func autoConnectIfNeeded() {
        guard autoSync, let band = rememberedBand, bluetooth == .poweredOn, phase == .idle,
              reconnectTask == nil else { return }
        if let notBefore = reconnectNotBefore, notBefore > Date() {
            let wait = notBefore.timeIntervalSinceNow
            reconnectTask = Task {
                try? await Task.sleep(for: .seconds(wait))
                self.reconnectTask = nil
                guard !Task.isCancelled else { return }
                self.autoConnectIfNeeded()
            }
            return
        }
        reconnectNotBefore = nil
        connect(id: band.id)
    }

    /// Asks the policy and starts a full download if one is due. The returned task ends
    /// once that is decided (and the download, if any, has started).
    @discardableResult
    private func considerSync(_ trigger: SyncTrigger) -> Task<Void, Never>? {
        guard autoSync, let session, phase == .ready else { return nil }
        return Task {
            let isReady = await session.isReady
            let isDownloading = await session.isDownloading
            guard self.session === session, self.phase == .ready else { return }
            let due = self.policy.shouldSync(trigger, now: Date(), lastCompletedAt: SyncDefaults.lastCompletedAt,
                                             lastAttemptAt: SyncDefaults.lastAttemptAt,
                                             isReady: isReady, isDownloading: isDownloading)
            guard due else { return }
            self.appendLog("Automatischer Sync (Anlass: \(trigger.rawValue))")
            self.startDownload(.full, trigger: trigger)
        }
    }

    // MARK: - Events

    private func connect(id: UUID) {
        guard bluetooth == .poweredOn, phase == .idle || phase == .scanning else { return }
        scanTimeout?.cancel()
        phase = .connecting
        central.connect(to: id, timeout: autoSync ? nil : BandCentral.manualConnectTimeout)
    }

    private func handle(_ event: CentralEvent) {
        switch event {
        case let .state(state):
            bluetooth = state
            if state != .poweredOn, phase == .scanning { phase = .idle }
            if state == .poweredOn { autoConnectIfNeeded() }
        case let .discovered(band):
            guard phase == .scanning else { return }
            if let index = discovered.firstIndex(where: { $0.id == band.id }) {
                discovered[index] = band
            } else {
                discovered.append(band)
            }
        case let .connected(id, name, connectMs):
            connectedName = name
            if rememberedBand?.id == id, rememberedBand?.name != name {
                rememberedBand = RememberedBand(id: id, name: name)
                rememberedBand?.save()
            }
            appendLog("Verbunden mit \(name) nach \(connectMs) ms")
            startSession(name: name, connectMs: connectMs)
        case let .disconnected(reason):
            appendLog(reason ?? "Getrennt")
            session?.connectionLost()
            session = nil
            connectedName = nil
            phase = .idle
            runningTrigger = nil
            runningMode = nil
            stopRefreshLoop()
            UIApplication.shared.isIdleTimerDisabled = false
            // A connection that never got ready counts as a failure and delays the next attempt.
            if sessionWasReady {
                failuresInRow = 0
            } else {
                failuresInRow += 1
            }
            sessionWasReady = false
            let delay = policy.reconnectDelay(failuresInRow: failuresInRow)
            reconnectNotBefore = delay == .zero ? nil : Date().addingTimeInterval(TimeInterval(delay.components.seconds))
            autoConnectIfNeeded()
            endBackgroundTime()
        case let .log(text):
            appendLog(text)
        }
    }

    private func startSession(name: String, connectMs: Int) {
        guard let store else {
            appendLog("Ohne Speicher wird nichts heruntergeladen")
            setAutoSync(false)
            central.disconnect()
            return
        }
        let session = SyncSession(transport: central, store: store, deviceName: name,
                                  appVersion: AppInfo.label, gattConnectMs: connectMs)
        self.session = session
        sessionWasReady = false
        phase = .preparing
        // Handshake and first download may happen in the background.
        beginBackgroundTime()
        central.setNotificationHandler { characteristic, bytes, receivedAt in
            session.receive(characteristic, bytes, at: receivedAt)
        }
        Task {
            for await event in session.events { self.handle(event, from: session) }
            // Stream ends after the disconnect: keep the final report on screen.
            self.report = await session.report()
            await self.refreshStoredCount()
        }
        Task {
            do {
                try await session.prepare()
                guard self.session === session else { return }
                self.phase = .ready
                self.sessionWasReady = true
                self.failuresInRow = 0
                self.report = await session.report()
                await self.considerSync(.connected)?.value
                // No download started: the extra background time is no longer needed.
                if self.phase == .ready { self.endBackgroundTime() }
            } catch {
                self.appendLog("Vorbereitung fehlgeschlagen: \(error)")
                if self.session === session { self.central.disconnect() }
            }
        }
    }

    private func handle(_ event: SessionEvent, from session: SyncSession) {
        switch event {
        case let .log(line):
            appendLog(line)
        case .bandActivity:
            guard self.session === session else { return }
            considerSync(.bandActivity)
        case .changed:
            guard self.session === session, refreshTask == nil, isActive else { return }
            Task { self.report = await session.report() }
        case let .downloadFinished(reason):
            appendLog("Download beendet: \(reason.label)")
            if runningMode == .full, reason == .completed || reason == .idle {
                let now = Date()
                lastCompletedSyncAt = now
                SyncDefaults.lastCompletedAt = now
            }
            runningTrigger = nil
            runningMode = nil
            stopRefreshLoop()
            UIApplication.shared.isIdleTimerDisabled = false
            Task {
                if self.isActive {
                    self.report = await session.report()
                    await self.refreshStoredCount()
                    await self.loadRecentSyncs()
                    self.refreshEvaluation()
                }
                if self.session === session, self.phase == .downloading {
                    self.phase = await session.isReady ? .ready : .idle
                }
                self.endBackgroundTime()
            }
        }
    }

    // MARK: - Helpers

    private var isActive: Bool { UIApplication.shared.applicationState == .active }

    /// Extra time after the last Bluetooth event, so the last commit and the report get written.
    private func beginBackgroundTime() {
        guard backgroundTask == .invalid else { return }
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Sync") { [weak self] in
            MainActor.assumeIsolated { self?.endBackgroundTime() }
        }
    }

    private func endBackgroundTime() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    private func startRefreshLoop() {
        refreshTask?.cancel()
        refreshTask = Task {
            while !Task.isCancelled {
                if let session = self.session { self.report = await session.report() }
                await self.refreshStoredCount()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    private func stopRefreshLoop() {
        refreshTask?.cancel()
        refreshTask = nil
    }

    private func refreshStoredCount() async {
        guard let store else { return }
        storedNotifications = try? await store.notificationCount()
        storedBytes = try? await store.databaseBytes()
    }

    private func loadRecentSyncs() async {
        guard let store, let sessions = try? await store.sessions() else { return }
        recentSyncs = Array(sessions.flatMap(\.downloads)
            .filter { $0.mode == .full }
            .sorted { $0.startedAt > $1.startedAt }
            .prefix(20))
    }

    private func exportProgress(_ count: Int) {
        if case .running = export { export = .running(notifications: count) }
    }

    private func appendLog(_ line: String) {
        let time = Date().formatted(date: .omitted, time: .standard)
        log.append("\(time) \(line)")
        if log.count > 500 { log.removeFirst(log.count - 500) }
    }
}

extension EndReason {
    var label: String {
        switch self {
        case .completed: "fertig, alle Blöcke gespeichert und quittiert"
        case .probeCompleted: "Probe fertig, nichts quittiert"
        case .aborted: "abgebrochen"
        case .idle: "keine Daten mehr vom Armband (Leerlauf)"
        case .storageError: "Speicherfehler, nicht quittiert"
        case .error: "Fehler"
        case .disconnected: "Verbindung getrennt"
        }
    }
}

extension SyncTrigger {
    var label: String {
        switch self {
        case .manual: "von Hand"
        case .connected: "Verbindung"
        case .foreground: "App geöffnet"
        case .bandActivity: "Armband aktiv"
        case .backgroundRefresh: "Hintergrund"
        }
    }
}
