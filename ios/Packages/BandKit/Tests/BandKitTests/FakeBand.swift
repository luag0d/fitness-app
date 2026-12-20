import Foundation
@testable import BandKit

/// In-memory store. Can fail a number of appends to simulate storage problems.
actor FakeStore: RawStore {
    private(set) var stored: [RawNotification] = []
    private(set) var sessions: [SessionReport] = []
    private var failuresLeft = 0
    private var failAlways = false
    private(set) var failedAppends = 0

    struct Failure: Error, CustomStringConvertible {
        var description: String { "Speicher voll (simuliert)" }
    }

    func fail(times: Int) { failuresLeft = times }
    func failAlways(_ enabled: Bool) { failAlways = enabled }
    var count: Int { stored.count }

    func append(_ batch: [RawNotification]) async throws {
        if failAlways {
            failedAppends += 1
            throw Failure()
        }
        if failuresLeft > 0 {
            failuresLeft -= 1
            failedAppends += 1
            throw Failure()
        }
        stored += batch
    }

    func saveSession(_ report: SessionReport) async throws {
        sessions.append(report)
    }
}

/// Simulated band: answers the handshake except SET_CLOCK, so the path without an answer
/// stays tested (the real band answers the 9-byte form since 19.12.2026), sends blocks on SEND_HISTORICAL_DATA and the next block after each acknowledgement.
/// On every acknowledgement it checks that everything sent so far is stored.
final class FakeBand: BandTransport, @unchecked Sendable {
    enum Behaviour {
        case normal
        /// Sends nothing after SEND_HISTORICAL_DATA.
        case silent
        /// Drops the connection in the middle of the first data block.
        case disconnectDuringBlock
        /// Pauses in the middle of each block, long enough for a periodic flush.
        case pauseMidBlock
    }

    private let lock = NSLock()
    private let store: FakeStore
    private var _session: SyncSession?
    private var _sent: [Command] = []
    private var _clockPayloads: [[UInt8]] = []
    private var _violations: [String] = []
    private var _emitted = 0
    private var blockIndex = 0
    private var failingCommands: Set<Command> = []

    /// Each block is a list of record times; an empty list is a block with firmware logs only.
    let blocks: [[UInt32]]
    let behaviour: Behaviour

    init(blocks: [[UInt32]], store: FakeStore, behaviour: Behaviour = .normal) {
        self.blocks = blocks
        self.store = store
        self.behaviour = behaviour
    }

    var session: SyncSession? {
        get { lock.withLock { _session } }
        set { lock.withLock { _session = newValue } }
    }
    var sent: [Command] { lock.withLock { _sent } }
    /// Payloads of all SET_CLOCK commands, in order.
    var clockPayloads: [[UInt8]] { lock.withLock { _clockPayloads } }
    var violations: [String] { lock.withLock { _violations } }
    var emitted: Int { lock.withLock { _emitted } }

    func failWrites(of command: Command, _ fail: Bool = true) {
        lock.withLock {
            if fail { failingCommands.insert(command) } else { failingCommands.remove(command) }
        }
    }

    struct WriteFailed: Error {}

    func write(_ bytes: [UInt8], withResponse: Bool) async throws {
        let frame = try Frame(parsing: bytes)
        guard let command = Command(rawValue: frame.cmd) else { throw WriteFailed() }
        let fails = lock.withLock { failingCommands.contains(command) }
        if fails { throw WriteFailed() }
        lock.withLock {
            _sent.append(command)
            if command == .setClock { _clockPayloads.append(frame.payload) }
        }

        switch command {
        case .setClock, .abortHistoricalTransmits:
            break
        case .sendHistoricalData:
            switch behaviour {
            case .normal, .pauseMidBlock: await emitBlockOrComplete()
            case .silent: break
            case .disconnectDuringBlock:
                emit(.data, meta(.historyStart))
                emit(.data, record(unix: 1_765_000_000))
                session?.connectionLost()
            }
        case .historicalDataResult:
            let stored = await store.count
            let sentSoFar = emitted
            if stored < sentSoFar {
                lock.withLock { _violations.append("Quittung bei \(stored) von \(sentSoFar) gespeicherten Paketen") }
            }
            lock.withLock { blockIndex += 1 }
            await emitBlockOrComplete()
        default:
            // Response: seq, status ok, then 0x03e5 = 99.7 % for the battery.
            emit(.cmd, Frame.build(type: PacketType.commandResponse.rawValue, seq: frame.seq,
                                   cmd: command.rawValue, payload: [frame.seq, 0x01, 0xE5, 0x03]))
        }
    }

    private func emitBlockOrComplete() async {
        let index = lock.withLock { blockIndex }
        guard index < blocks.count else {
            emit(.data, meta(.historyComplete))
            return
        }
        emit(.data, meta(.historyStart))
        if blocks[index].isEmpty {
            emit(.data, Frame.build(type: PacketType.consoleLog.rawValue, seq: 0, cmd: 0, payload: Array("log".utf8)))
        }
        let records = blocks[index]
        let half = records.count / 2
        for unix in records[..<half] { emit(.data, record(unix: unix)) }
        if behaviour == .pauseMidBlock { try? await Task.sleep(for: .milliseconds(80)) }
        for unix in records[half...] { emit(.data, record(unix: unix)) }
        emit(.data, historyEnd(trim: UInt32(9000 + index), unix: blocks[index].last ?? 1_765_000_000))
    }

    private func emit(_ characteristic: Characteristic, _ bytes: [UInt8]) {
        lock.withLock { _emitted += 1 }
        session?.receive(characteristic, bytes)
    }

    private func meta(_ type: MetaType) -> [UInt8] {
        Frame.build(type: PacketType.metadata.rawValue, seq: 0, cmd: type.rawValue, payload: [UInt8](repeating: 0, count: 20))
    }

    private func record(unix: UInt32) -> [UInt8] {
        var payload = [UInt8](repeating: 0, count: 93)
        payload.replaceSubrange(4..<8, with: Bytes.le(unix))
        payload[14] = 60
        return Frame.build(type: PacketType.historicalData.rawValue, seq: 24, cmd: 0, payload: payload)
    }

    private func historyEnd(trim: UInt32, unix: UInt32) -> [UInt8] {
        var payload = Bytes.le(unix) + [0, 0] + Bytes.le(0) + Bytes.le(trim) + Bytes.le(0x0102_0304)
        payload += [UInt8](repeating: 0, count: 24 - payload.count)
        return Frame.build(type: PacketType.metadata.rawValue, seq: 0, cmd: MetaType.historyEnd.rawValue, payload: payload)
    }
}

let fastConfig = SyncConfig(
    responseTimeout: .milliseconds(50),
    settleBeforeDownload: .zero,
    probeIdleTimeout: .milliseconds(300),
    fullIdleTimeout: .milliseconds(300),
    flushInterval: .milliseconds(10)
)

func records(from start: UInt32, count: Int) -> [UInt32] {
    (0..<UInt32(count)).map { start + $0 }
}

/// Waits for the end of the running download, nil after the timeout.
func waitForFinish(_ session: SyncSession, timeout: Duration = .seconds(5)) async -> EndReason? {
    await withTaskGroup(of: EndReason?.self) { group in
        group.addTask {
            for await event in session.events {
                if case let .downloadFinished(reason) = event { return reason }
            }
            return nil
        }
        group.addTask {
            try? await Task.sleep(for: timeout)
            return nil
        }
        let first = await group.next() ?? nil
        group.cancelAll()
        return first
    }
}

func makeSession(blocks: [[UInt32]], behaviour: FakeBand.Behaviour = .normal,
                 config: SyncConfig = fastConfig) -> (SyncSession, FakeBand, FakeStore) {
    let store = FakeStore()
    let band = FakeBand(blocks: blocks, store: store, behaviour: behaviour)
    let session = SyncSession(transport: band, store: store, deviceName: "Testband", appVersion: "0.0.0", config: config)
    band.session = session
    return (session, band, store)
}
