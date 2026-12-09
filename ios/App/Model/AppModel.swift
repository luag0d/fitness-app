import BandKit
import Foundation
import Observation
import UIKit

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

enum ExportState: Equatable {
    case none
    case running(notifications: Int)
    case ready(ExportResult, ExportCheck)
    case failed(String)
}

/// Location of the database: Application Support, excluded from backups, so the
/// health data stays on this iPhone and never ends up in iCloud.
enum StoreLocation {
    static func databasePath() throws -> String {
        let base = try FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                               appropriateFor: nil, create: true)
        var directory = base.appendingPathComponent("Daten", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try directory.setResourceValues(values)
        return directory.appendingPathComponent("fitness.sqlite").path
    }
}

/// State and actions of the screen. One SyncSession per connection, so the
/// handshake runs exactly once per connection.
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

    private(set) var bluetooth: BluetoothState = .unknown
    private(set) var phase: Phase = .idle
    private(set) var discovered: [DiscoveredBand] = []
    private(set) var rememberedBand: RememberedBand?
    private(set) var connectedName: String?
    private(set) var report: SessionReport?
    private(set) var log: [String] = []
    private(set) var storedNotifications: Int?
    private(set) var storeError: String?
    private(set) var export: ExportState = .none
    private(set) var reportCopied = false

    private let central = BandCentral()
    @ObservationIgnored private var store: SQLiteStore?
    @ObservationIgnored private var session: SyncSession?
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var scanTimeout: Task<Void, Never>?

    init() {
        do {
            store = try SQLiteStore(path: try StoreLocation.databasePath())
        } catch {
            storeError = "Speicher lässt sich nicht öffnen: \(error)"
        }
        rememberedBand = RememberedBand.load()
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
        case .connecting: "Verbinde …"
        case .preparing: "Koppeln und Handshake …"
        case .ready: "Bereit: \(connectedName ?? "Armband")"
        case .downloading: "Download läuft"
        }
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
        connect(id: band.id)
    }

    func connectRemembered() {
        guard let band = rememberedBand else { return }
        connect(id: band.id)
    }

    func disconnect() {
        central.disconnect()
    }

    func startDownload(_ mode: DownloadMode) {
        guard let session, phase == .ready else { return }
        phase = .downloading
        UIApplication.shared.isIdleTimerDisabled = true
        startRefreshLoop()
        Task {
            do {
                try await session.startDownload(mode)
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
        Task {
            do {
                let directory = FileManager.default.temporaryDirectory.appendingPathComponent("Export", isDirectory: true)
                try? FileManager.default.removeItem(at: directory)
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                let url = directory.appendingPathComponent(Exporter.fileName(at: Date()))
                let result = try await Exporter.write(store: store, to: url, appVersion: AppInfo.label) { count in
                    Task { @MainActor in self.exportProgress(count) }
                }
                let check = try await Task.detached(priority: .userInitiated) { try Exporter.verify(url) }.value
                self.export = .ready(result, check)
                self.appendLog("Export: \(result.notifications) Pakete, \(result.sessions) Sitzungen, Kontrolle \(check.matches(result) ? "vollständig" : "UNVOLLSTÄNDIG")")
            } catch {
                self.export = .failed("Export fehlgeschlagen: \(error)")
            }
        }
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
            UIPasteboard.general.string = String(decoding: data, as: UTF8.self)
            self.reportCopied = true
            try? await Task.sleep(for: .seconds(2))
            self.reportCopied = false
        }
    }

    // MARK: - Events

    private func connect(id: UUID) {
        guard bluetooth == .poweredOn, phase == .idle || phase == .scanning else { return }
        scanTimeout?.cancel()
        phase = .connecting
        central.connect(to: id, timeout: BandCentral.manualConnectTimeout)
    }

    private func handle(_ event: CentralEvent) {
        switch event {
        case let .state(state):
            bluetooth = state
            if state != .poweredOn, phase == .scanning { phase = .idle }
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
            stopRefreshLoop()
            UIApplication.shared.isIdleTimerDisabled = false
        case let .log(text):
            appendLog(text)
        }
    }

    private func startSession(name: String, connectMs: Int) {
        guard let store else {
            appendLog("Ohne Speicher wird nichts heruntergeladen")
            central.disconnect()
            return
        }
        let session = SyncSession(transport: central, store: store, deviceName: name,
                                  appVersion: AppInfo.label, gattConnectMs: connectMs)
        self.session = session
        phase = .preparing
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
                self.report = await session.report()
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
            break
        case .changed:
            guard self.session === session, refreshTask == nil else { return }
            Task { self.report = await session.report() }
        case let .downloadFinished(reason):
            appendLog("Download beendet: \(reason.label)")
            stopRefreshLoop()
            UIApplication.shared.isIdleTimerDisabled = false
            Task {
                self.report = await session.report()
                await self.refreshStoredCount()
                if self.session === session, self.phase == .downloading {
                    self.phase = await session.isReady ? .ready : .idle
                }
            }
        }
    }

    // MARK: - Helpers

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
