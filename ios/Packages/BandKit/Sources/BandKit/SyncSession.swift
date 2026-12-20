// One connection to the band: bonding, one-time handshake, probe and full download.
// See docs/protokoll.md for the protocol. Rules enforced here:
// - the handshake runs exactly once per connection (one session per connection),
// - every notification is stored before it is parsed,
// - outside a download at most `outsideDownloadPerMinute` packets per minute are kept,
//   answers the session waits for always; the rest is neither stored nor parsed, so a
//   foreign device cannot fill the database,
// - a block is acknowledged only after its notifications are durably committed.

import Foundation

public enum SessionEvent: Sendable {
    case log(String)
    case changed
    case downloadFinished(EndReason)
    /// A packet arrived outside a download while the session is ready, at most once per
    /// `SyncConfig.activityInterval`. In the background this is a chance to sync.
    case bandActivity
}

public enum SyncError: Error, Equatable, Sendable {
    case notReady
    case downloadRunning
    case handshakeAlreadyDone
}

public struct SyncConfig: Sendable {
    public var responseTimeout: Duration
    public var settleBeforeDownload: Duration
    public var probeIdleTimeout: Duration
    public var fullIdleTimeout: Duration
    public var flushInterval: Duration
    /// Minimum distance between two `SessionEvent.bandActivity`.
    public var activityInterval: Duration
    /// Window of `SyncSession.outsideDownloadPerMinute`; shorter only in tests.
    public var outsideDownloadWindow: Duration

    public init(responseTimeout: Duration, settleBeforeDownload: Duration, probeIdleTimeout: Duration,
                fullIdleTimeout: Duration, flushInterval: Duration, activityInterval: Duration = .seconds(60),
                outsideDownloadWindow: Duration = .seconds(60)) {
        self.responseTimeout = responseTimeout
        self.settleBeforeDownload = settleBeforeDownload
        self.probeIdleTimeout = probeIdleTimeout
        self.fullIdleTimeout = fullIdleTimeout
        self.flushInterval = flushInterval
        self.activityInterval = activityInterval
        self.outsideDownloadWindow = outsideDownloadWindow
    }

    public static let standard = SyncConfig(
        responseTimeout: .milliseconds(2500),
        settleBeforeDownload: .milliseconds(1500),
        probeIdleTimeout: .seconds(15),
        fullIdleTimeout: .seconds(60),
        flushInterval: .seconds(2)
    )
}

public actor SyncSession {
    /// Finished downloads kept in the report. A connection can last for days with many downloads.
    public static let keptDownloads = 50
    /// Packets kept per minute while no download runs (own choice). After the handshake, which
    /// stops the realtime stream, the band only sends events there. Answers the session waits
    /// for do not count, so a stream before the end of the handshake cannot swallow them.
    public static let outsideDownloadPerMinute = 120

    public nonisolated let id: String
    /// Log lines and state changes for the UI. Single consumer.
    public nonisolated let events: AsyncStream<SessionEvent>

    private nonisolated let eventSink: AsyncStream<SessionEvent>.Continuation
    private nonisolated let inputs: AsyncStream<Input>
    private nonisolated let inputSink: AsyncStream<Input>.Continuation

    private enum Input: Sendable {
        case notification(Characteristic, [UInt8], Date)
        case disconnected
    }

    private enum Slot {
        case waiting(id: Int, continuation: CheckedContinuation<Frame?, Never>?)
        case arrived(Frame)
    }

    private let transport: any BandTransport
    private let store: any RawStore
    private let config: SyncConfig
    private let appVersion: String
    private let clock = ContinuousClock()

    private var connection: ConnectionInfo
    private var handshakeDone = false
    private var ready = false
    private var connected = true
    private var seq: UInt8 = 0
    private var reassemblers: [Characteristic: Reassembler] = [:]
    private var slots: [UInt8: Slot] = [:]
    private var nextSlotID = 0
    private var download: DownloadState?
    private var nextDownloadID = 0
    private var downloads: [DownloadSummary] = []
    private var downloadsTotal = 0
    private var recordsTotal = 0
    private var lastActivityAt: ContinuousClock.Instant?
    private var outsideWindowStart: ContinuousClock.Instant?
    private var outsideInWindow = 0
    private var droppedOutsideDownload = 0
    private var pending: [RawNotification] = []
    private var written = 0
    private var writtenBytes = 0
    private var lastFlushError: String?
    private var flushChain: Task<Void, Never>?
    private var loopTask: Task<Void, Never>?
    private var flushTimer: Task<Void, Never>?
    private var watchdog: Task<Void, Never>?
    private var logLines: [String] = []
    public private(set) var probeSucceeded = false

    public init(transport: any BandTransport, store: any RawStore, deviceName: String, appVersion: String,
                gattConnectMs: Int? = nil, config: SyncConfig = .standard, startedAt: Date = Date()) {
        self.transport = transport
        self.store = store
        self.config = config
        self.appVersion = appVersion
        self.id = Self.isoString(startedAt)
        self.connection = ConnectionInfo(startedAt: startedAt, deviceName: deviceName, gattConnectMs: gattConnectMs)
        let (events, eventSink) = AsyncStream.makeStream(of: SessionEvent.self, bufferingPolicy: .bufferingNewest(2000))
        self.events = events
        self.eventSink = eventSink
        let (inputs, inputSink) = AsyncStream.makeStream(of: Input.self)
        self.inputs = inputs
        self.inputSink = inputSink
    }

    // MARK: - Input from the transport (any thread, keeps order)

    /// Hands over one notification exactly as received. Call in arrival order.
    public nonisolated func receive(_ characteristic: Characteristic, _ bytes: [UInt8], at receivedAt: Date = Date()) {
        inputSink.yield(.notification(characteristic, bytes, receivedAt))
    }

    /// The connection is gone. The session is finished afterwards.
    public nonisolated func connectionLost() {
        inputSink.yield(.disconnected)
    }

    // MARK: - Steps

    /// Bonding and the one-time handshake. Notifications must already be enabled.
    public func prepare() async throws {
        guard !handshakeDone else { throw SyncError.handshakeAlreadyDone }
        startLoop()
        startFlushTimer()
        let started = clock.now
        try await bond()
        try await handshake()
        connection.prepareMs = Self.ms(clock.now - started)
        ready = true
        log("Bereit nach \(connection.prepareMs ?? 0) ms")
        await persist()
        changed()
    }

    /// Probe never acknowledges; full stores every block before acknowledging it.
    /// Any number of downloads can run one after another on the same connection.
    public func startDownload(_ mode: DownloadMode, trigger: SyncTrigger = .manual) async throws {
        guard ready, connected else { throw SyncError.notReady }
        guard download == nil else { throw SyncError.downloadRunning }
        nextDownloadID += 1
        download = DownloadState(id: nextDownloadID, mode: mode, trigger: trigger, startedAt: Date(), t0: clock.now)
        log("\(mode == .probe ? "Probe" : "Voll")-Download startet (Anlass: \(trigger.rawValue))")
        armWatchdog()
        do {
            try await send(.sendHistoricalData, withResponse: true)
        } catch {
            log("Download-Start fehlgeschlagen: \(error)")
            await finishDownload(.error)
            throw error
        }
        changed()
    }

    /// Stops a running download without acknowledging anything further.
    public func abortDownload() async {
        guard download != nil else { return }
        log("Abbruch angefordert")
        await finishDownload(.aborted, sendAbort: true)
    }

    public var isReady: Bool { ready && connected }
    public var isDownloading: Bool { download != nil }

    public func report() -> SessionReport {
        SessionReport(
            id: id,
            appVersion: appVersion,
            connection: connection,
            downloads: downloads,
            downloadsTotal: downloadsTotal,
            recordsTotal: recordsTotal,
            current: download?.summary(at: Date()),
            storage: StorageCounts(written: written, writtenBytes: writtenBytes, pending: pending.count,
                                   droppedOutsideDownload: droppedOutsideDownload),
            reassembler: Dictionary(uniqueKeysWithValues: reassemblers.map { ($0.key.rawValue, $0.value.stats) }),
            log: Array(logLines.suffix(300))
        )
    }

    /// Writes everything received so far. Calls are serialised; a failed batch stays
    /// queued, so a later flush only succeeds once it is written as well.
    public func flush() async throws {
        let previous = flushChain
        let task = Task<Void, any Error> {
            await previous?.value
            try await self.writePending()
        }
        flushChain = Task { _ = await task.result }
        try await task.value
    }

    // MARK: - Connection steps

    /// One confirmed write of GET_BATTERY_LEVEL triggers just-works bonding.
    private func bond() async throws {
        log("Koppeln: bestätigter Schreibzugriff GET_BATTERY_LEVEL")
        let slot = openSlot(.getBatteryLevel)
        let started = clock.now
        do {
            try await send(.getBatteryLevel, withResponse: true)
        } catch {
            closeSlot(.getBatteryLevel, id: slot)
            throw error
        }
        connection.bondWriteMs = Self.ms(clock.now - started)
        connection.bonded = true
        log("Schreibzugriff bestätigt nach \(connection.bondWriteMs ?? 0) ms")
        let frame = await awaitSlot(.getBatteryLevel, id: slot)
        connection.firstBatteryResponse = frame?.payload.hex
        log(frame != nil ? "Erste Antwort auf Kanal cmd erhalten" : "Keine Antwort auf GET_BATTERY_LEVEL")
    }

    /// Runs exactly once per connection; repeating it breaks the download.
    private func handshake() async throws {
        guard !handshakeDone else { return }
        handshakeDone = true
        let now = UInt32(Date().timeIntervalSince1970)
        let steps: [(Command, [UInt8])] = [
            (.getHelloHarvard, [0x00]),
            (.getAdvertisingNameHarvard, [0x00]),
            (.setClock, Command.setClockPayload(unix: now)),
            (.sendR10R11Realtime, [0x00]),
            (.getDataRange, [0x00]),
            (.getBatteryLevel, [0x00]),
        ]
        var responses: [CommandResponse] = []
        for (command, payload) in steps {
            let frame = try await request(command, payload: payload)
            responses.append(CommandResponse(command: command.name, response: frame?.payload.hex))
            if command == .getBatteryLevel { connection.batteryPercent = frame.flatMap(Battery.percent(from:)) }
        }
        connection.responses = responses
        let answered = responses.filter { $0.response != nil }.count
        log("Handshake fertig, \(answered) von \(responses.count) Antworten")
        log("Akku: \(connection.batteryPercent.map { "\($0)" } ?? "–") %")
        try await Task.sleep(for: config.settleBeforeDownload)
    }

    // MARK: - Incoming data

    private func startLoop() {
        guard loopTask == nil else { return }
        let inputs = self.inputs
        loopTask = Task {
            for await input in inputs { await self.handle(input) }
        }
    }

    private func handle(_ input: Input) async {
        switch input {
        case let .notification(characteristic, bytes, receivedAt):
            await onNotification(characteristic, bytes, receivedAt)
        case .disconnected:
            await onDisconnect()
        }
    }

    private func onNotification(_ characteristic: Characteristic, _ bytes: [UInt8], _ receivedAt: Date) async {
        guard download != nil || awaitsAnswer(on: characteristic) || admitOutsideDownload() else { return }
        // Store first, then parse: a HISTORY_END is thus always queued before it is handled.
        pending.append(RawNotification(sessionID: id, characteristic: characteristic, receivedAt: receivedAt,
                                       block: download?.block, bytes: bytes))
        if download == nil, ready { noteActivity() }
        download?.notifications += 1
        download?.bytes += bytes.count
        download?.currentBlock?.bytes += bytes.count
        var reassembler = reassemblers[characteristic] ?? Reassembler()
        let frames = reassembler.push(bytes)
        reassemblers[characteristic] = reassembler
        for frame in frames { await onFrame(characteristic, frame) }
    }

    /// A command waits for its answer: only while bonding and in the handshake, each with a
    /// timeout, so this cannot be used to bypass the limit for long.
    private func awaitsAnswer(on characteristic: Characteristic) -> Bool {
        characteristic == .cmd && !slots.isEmpty
    }

    /// Counts a packet outside a download; false once the limit of the current window is
    /// reached. The first dropped packet of a window is logged.
    private func admitOutsideDownload() -> Bool {
        let now = clock.now
        if let start = outsideWindowStart, now - start < config.outsideDownloadWindow {
            outsideInWindow += 1
        } else {
            outsideWindowStart = now
            outsideInWindow = 1
        }
        guard outsideInWindow > Self.outsideDownloadPerMinute else { return true }
        droppedOutsideDownload += 1
        if outsideInWindow == Self.outsideDownloadPerMinute + 1 {
            log("Mehr als \(Self.outsideDownloadPerMinute) Pakete pro Minute außerhalb eines Downloads, der Rest der Minute wird verworfen")
        }
        return false
    }

    private func onFrame(_ characteristic: Characteristic, _ frame: Frame) async {
        if frame.packetType == .commandResponse { resolveSlot(frame) }
        guard download != nil else { return }
        download?.framesByType[String(frame.type), default: 0] += 1
        guard characteristic == .data else { return }
        if download?.firstDataAt == nil { download?.firstDataAt = Date() }
        armWatchdog()

        if let header = HistoricalHeader(frame) {
            download?.historicalRecords += 1
            download?.currentBlock?.records += 1
            if download?.firstRecordUnix == nil { download?.firstRecordUnix = header.unix }
            download?.lastRecordUnix = header.unix
            if download?.recordVersion == nil { download?.recordVersion = header.version }
            if download?.historicalRecords == 1 {
                log("Erster Datensatz: \(Self.isoString(Date(timeIntervalSince1970: TimeInterval(header.unix)))), Puls \(header.heartRate), Version \(header.version)")
            }
            return
        }

        switch frame.metaType {
        case .historyStart?:
            if let block = download?.block {
                // Read the time first: elapsed() reads `download`, which the assignment modifies.
                let startAt = elapsed()
                download?.currentBlock = BlockTiming(block: block, startAt: startAt)
                log("Block \(block): Start")
            }
        case .historyEnd?:
            guard let block = download?.block else { return }
            var timing = download?.currentBlock ?? BlockTiming(block: block)
            timing.endAt = elapsed()
            download?.currentBlock = nil
            await onHistoryEnd(frame, timing)
        case .historyComplete?:
            await finishDownload(.completed)
        default:
            break
        }
    }

    private func onHistoryEnd(_ frame: Frame, _ blockTiming: BlockTiming) async {
        guard let downloadID = download?.id, let mode = download?.mode else { return }
        var timing = blockTiming
        let end: HistoryEnd
        do {
            end = try HistoryEnd(frame)
        } catch {
            download?.blockTimings.append(timing)
            log("Blockende nicht lesbar: \(error)")
            await finishDownload(.error, sendAbort: true)
            return
        }
        download?.blocksCompleted += 1
        download?.historyEnds.append(HistoryEndInfo(unix: end.unix, trim: end.trim))
        log("Block \(timing.block): Ende (Trim \(end.trim)), \(download?.historicalRecords ?? 0) Datensätze bisher")

        if mode == .probe {
            timing.doneAt = timing.endAt
            download?.blockTimings.append(timing)
            probeSucceeded = true
            await finishDownload(.probeCompleted, sendAbort: true)
            return
        }

        // Full mode: commit everything received so far, only then let the band free the block.
        let flushStart = elapsed()
        do {
            try await flush()
        } catch {
            guard download?.id == downloadID else { return }
            download?.blockTimings.append(timing)
            log("Speichern fehlgeschlagen, keine Quittung: \(error)")
            await finishDownload(.storageError, sendAbort: true)
            return
        }
        guard download?.id == downloadID else { return }
        let ackStart = elapsed()
        timing.flushMs = ackStart - flushStart
        do {
            let payload = try Command.historyAckPayload(end.ackData)
            try await send(.historicalDataResult, payload: payload, withResponse: true)
        } catch {
            guard download?.id == downloadID else { return }
            download?.blockTimings.append(timing)
            log("Quittung fehlgeschlagen: \(error)")
            await finishDownload(.error, sendAbort: true)
            return
        }
        guard download?.id == downloadID else { return }
        let done = elapsed()
        timing.doneAt = done
        timing.ackMs = done - ackStart
        download?.blockTimings.append(timing)
        download?.acksSent += 1
        download?.block += 1
        changed()
    }

    private func onDisconnect() async {
        guard connected else { return }
        connected = false
        ready = false
        log("Verbindung getrennt")
        let waiting = slots.values.compactMap { slot -> CheckedContinuation<Frame?, Never>? in
            if case let .waiting(_, continuation) = slot { return continuation }
            return nil
        }
        slots.removeAll()
        for continuation in waiting { continuation.resume(returning: nil) }
        for key in Array(reassemblers.keys) { reassemblers[key]?.reset() }
        if download != nil { await finishDownload(.disconnected) }
        flushTimer?.cancel()
        flushTimer = nil
        await flushQuietly()
        await persist()
        changed()
        inputSink.finish()
        eventSink.finish()
    }

    // MARK: - Download end

    private func finishDownload(_ reason: EndReason, sendAbort: Bool = false) async {
        guard var finished = download else { return }
        download = nil
        watchdog?.cancel()
        watchdog = nil
        let endedAt = Date()
        finished.endedAt = endedAt
        finished.endReason = reason
        if sendAbort && connected {
            do {
                try await send(.abortHistoricalTransmits)
            } catch {
                log("Abbruch-Befehl fehlgeschlagen: \(error)")
            }
        }
        await flushQuietly()
        if finished.mode == .probe && finished.historicalRecords > 0 { probeSucceeded = true }
        let summary = finished.summary(at: endedAt)
        downloads.append(summary)
        if downloads.count > Self.keptDownloads { downloads.removeFirst(downloads.count - Self.keptDownloads) }
        downloadsTotal += 1
        // Probes acknowledge nothing, their records come again: count full downloads only.
        if summary.mode == .full { recordsTotal += summary.historicalRecords }
        log("Download beendet: \(reason.rawValue), \(summary.blocksCompleted) Blöcke, \(summary.historicalRecords) Datensätze, \(summary.bytes) Bytes in \(summary.durationMs) ms")
        if let clock = summary.clock, clock != .ok {
            log("WARNUNG: Zeitstempel unplausibel (\(clock.rawValue)). Das Armband hat womöglich die Uhrzeit verloren.")
        }
        await persist()
        changed()
        eventSink.yield(.downloadFinished(reason))
    }

    private func noteActivity() {
        let now = clock.now
        if let last = lastActivityAt, now - last < config.activityInterval { return }
        lastActivityAt = now
        eventSink.yield(.bandActivity)
    }

    private func armWatchdog() {
        guard let current = download else { return }
        watchdog?.cancel()
        let timeout = current.mode == .probe ? config.probeIdleTimeout : config.fullIdleTimeout
        let downloadID = current.id
        watchdog = Task {
            try? await Task.sleep(for: timeout)
            guard !Task.isCancelled else { return }
            await self.idleExpired(downloadID, timeout)
        }
    }

    private func idleExpired(_ downloadID: Int, _ timeout: Duration) async {
        guard download?.id == downloadID else { return }
        log("Seit \(timeout.components.seconds) s keine Daten")
        await finishDownload(.idle, sendAbort: true)
    }

    // MARK: - Storage

    private func writePending() async throws {
        let batch = pending
        pending = []
        guard !batch.isEmpty else { return }
        do {
            try await store.append(batch)
        } catch {
            pending = batch + pending
            throw error
        }
        written += batch.count
        writtenBytes += batch.reduce(0) { $0 + $1.bytes.count }
    }

    private func flushQuietly() async {
        do {
            try await flush()
            lastFlushError = nil
        } catch {
            let message = "\(error)"
            if message != lastFlushError { log("Speichern fehlgeschlagen: \(message)") }
            lastFlushError = message
        }
    }

    private func startFlushTimer() {
        guard flushTimer == nil else { return }
        let interval = config.flushInterval
        flushTimer = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                if Task.isCancelled { break }
                await self.flushQuietly()
            }
        }
    }

    private func persist() async {
        do {
            try await store.saveSession(report())
        } catch {
            log("Sitzung nicht gespeichert: \(error)")
        }
    }

    // MARK: - Commands and responses

    private func send(_ command: Command, payload: [UInt8] = [0x00], withResponse: Bool = false) async throws {
        seq &+= 1
        try await transport.write(command.frame(seq: seq, payload: payload), withResponse: withResponse)
    }

    /// Sends a command and waits for its response frame, or nil after the timeout.
    private func request(_ command: Command, payload: [UInt8]) async throws -> Frame? {
        let slot = openSlot(command)
        do {
            try await send(command, payload: payload)
        } catch {
            closeSlot(command, id: slot)
            throw error
        }
        return await awaitSlot(command, id: slot)
    }

    private func openSlot(_ command: Command) -> Int {
        nextSlotID += 1
        slots[command.rawValue] = .waiting(id: nextSlotID, continuation: nil)
        return nextSlotID
    }

    private func closeSlot(_ command: Command, id: Int) {
        if case let .waiting(slotID, _)? = slots[command.rawValue], slotID == id {
            slots[command.rawValue] = nil
        }
    }

    private func awaitSlot(_ command: Command, id: Int) async -> Frame? {
        let key = command.rawValue
        switch slots[key] {
        case let .arrived(frame)?:
            slots[key] = nil
            return frame
        case let .waiting(slotID, nil)? where slotID == id:
            break
        default:
            return nil
        }
        let timeout = config.responseTimeout
        let timer = Task {
            try? await Task.sleep(for: timeout)
            guard !Task.isCancelled else { return }
            self.expireSlot(key, id: id)
        }
        let frame = await withCheckedContinuation { continuation in
            slots[key] = .waiting(id: id, continuation: continuation)
        }
        timer.cancel()
        return frame
    }

    private func expireSlot(_ key: UInt8, id: Int) {
        guard case let .waiting(slotID, continuation)? = slots[key], slotID == id else { return }
        slots[key] = nil
        continuation?.resume(returning: nil)
    }

    private func resolveSlot(_ frame: Frame) {
        let key = frame.cmd
        switch slots[key] {
        case let .waiting(_, continuation?)?:
            slots[key] = nil
            continuation.resume(returning: frame)
        case let .waiting(slotID, nil)?:
            _ = slotID
            slots[key] = .arrived(frame)
        default:
            break
        }
    }

    // MARK: - Helpers

    private func elapsed() -> Double {
        guard let t0 = download?.t0 else { return 0 }
        return Self.msDouble(clock.now - t0)
    }

    private func log(_ message: String) {
        let line = "\(Self.timeString(Date()))  \(message)"
        logLines.append(line)
        if logLines.count > 2000 { logLines.removeFirst(logLines.count - 1000) }
        eventSink.yield(.log(line))
    }

    private func changed() {
        eventSink.yield(.changed)
    }

    static func msDouble(_ duration: Duration) -> Double {
        let parts = duration.components
        return Double(parts.seconds) * 1000 + Double(parts.attoseconds) / 1e15
    }

    static func ms(_ duration: Duration) -> Int { Int(msDouble(duration).rounded()) }

    static func isoString(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }

    static func timeString(_ date: Date) -> String {
        let parts = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        return String(format: "%02d:%02d:%02d", parts.hour ?? 0, parts.minute ?? 0, parts.second ?? 0)
    }
}
