import Foundation
import Testing
@testable import BandKit
#if canImport(SQLite3)
import SQLite3
#else
import CSQLite
#endif

@Suite("Abgeleitete Pulswerte")
struct DeriveTests {
    static func databasePath() -> String {
        FileManager.default.temporaryDirectory.appendingPathComponent("derive-\(UUID().uuidString).sqlite").path
    }

    /// Records as the band sends them: frames cut into notifications of 50 bytes.
    static func notifications(unix: [UInt32], heartRate: (UInt32) -> UInt8, session: String = "s1",
                              version: UInt8 = 24) -> [RawNotification] {
        let stream = unix.flatMap { RecordsTests.recordFrame(unix: $0, heartRate: heartRate($0), version: version) }
        return stride(from: 0, to: stream.count, by: 50).map { start in
            RawNotification(sessionID: session, characteristic: .data,
                            receivedAt: Date(timeIntervalSince1970: 1_796_900_000), block: 1,
                            bytes: Array(stream[start..<min(start + 50, stream.count)]))
        }
    }

    func deriveAll(_ store: SQLiteStore, limit: Int) async throws -> Int {
        var steps = 0
        while true {
            steps += 1
            if try await store.deriveHeartRates(limit: limit).finished { return steps }
            #expect(steps < 1000)
        }
    }

    @Test("Puls je Sekunde aus Fragmenten, in kleinen Schritten, ohne Puls 0")
    func derive() async throws {
        let store = try SQLiteStore(path: Self.databasePath())
        let times = (UInt32(1000)..<1100).map { $0 }
        try await store.append(Self.notifications(unix: times) { $0 == 1050 ? 0 : UInt8(50 + $0 % 10) })
        let steps = try await deriveAll(store, limit: 7)
        #expect(steps > 1)
        let samples = try await store.heartSamples(from: 0, to: 2000)
        #expect(samples.count == 99)
        #expect(samples.first == HeartSample(unix: 1000, heartRate: 50))
        #expect(!samples.contains { $0.unix == 1050 })
        #expect(samples.map(\.unix) == samples.map(\.unix).sorted())
    }

    @Test("Doppelte Sekunden und ein zweiter Lauf ergeben keine doppelten Werte")
    func idempotent() async throws {
        let store = try SQLiteStore(path: Self.databasePath())
        let times = (UInt32(500)..<530).map { $0 }
        try await store.append(Self.notifications(unix: times, heartRate: { _ in 60 }, session: "a"))
        try await store.append(Self.notifications(unix: times, heartRate: { _ in 61 }, session: "b"))
        _ = try await deriveAll(store, limit: 5)
        _ = try await deriveAll(store, limit: 5)
        let samples = try await store.heartSamples(from: 0, to: 1000)
        #expect(samples.count == 30)
        #expect(samples.allSatisfy { $0.heartRate == 61 })
    }

    @Test("Datensätze in einer anderen Formatversion werden nicht abgeleitet")
    func otherVersion() async throws {
        let store = try SQLiteStore(path: Self.databasePath())
        try await store.append(Self.notifications(unix: [10, 11], heartRate: { _ in 60 }))
        try await store.append(Self.notifications(unix: [12, 13, 14], heartRate: { _ in 200 }, version: 12))
        let progress = try await store.deriveHeartRates(limit: 100)
        #expect(progress.otherVersions == 3)
        #expect(try await store.heartSamples(from: 0, to: 100).map(\.unix) == [10, 11])
    }

    @Test("Neue Pakete nach einem Lauf werden beim nächsten Lauf ergänzt")
    func incremental() async throws {
        let store = try SQLiteStore(path: Self.databasePath())
        try await store.append(Self.notifications(unix: (UInt32(0)..<20).map { $0 + 100 }, heartRate: { _ in 55 }))
        _ = try await deriveAll(store, limit: 100)
        try await store.append(Self.notifications(unix: (UInt32(0)..<20).map { $0 + 200 }, heartRate: { _ in 56 }))
        _ = try await deriveAll(store, limit: 100)
        #expect(try await store.heartSamples(from: 0, to: 1000).count == 40)
    }

    @Test("Zurücksetzen und neu ableiten ergibt dasselbe")
    func rebuild() async throws {
        let store = try SQLiteStore(path: Self.databasePath())
        try await store.append(Self.notifications(unix: (UInt32(0)..<40).map { $0 + 10 }, heartRate: { UInt8(40 + $0 % 7) }))
        _ = try await deriveAll(store, limit: 9)
        let before = try await store.heartSamples(from: 0, to: 1000)
        try await store.resetDerived()
        #expect(try await store.heartSamples(from: 0, to: 1000).isEmpty)
        _ = try await deriveAll(store, limit: 9)
        #expect(try await store.heartSamples(from: 0, to: 1000) == before)
    }

    @Test("Nach einem Neustart setzt das Ableiten am gesicherten Punkt fort, ohne Lücke")
    func resumeAfterRestart() async throws {
        let path = Self.databasePath()
        let times = (UInt32(0)..<60).map { $0 + 3000 }
        do {
            let store = try SQLiteStore(path: path)
            try await store.append(Self.notifications(unix: times, heartRate: { _ in 58 }))
            // Stop in the middle, with a half frame in the reader.
            for _ in 0..<5 { _ = try await store.deriveHeartRates(limit: 7) }
        }
        let reopened = try SQLiteStore(path: path)
        _ = try await deriveAll(reopened, limit: 7)
        #expect(try await reopened.heartSamples(from: 0, to: 10_000).count == 60)
    }

    @Test("Eine Datenbank mit Schema 1 bekommt die neuen Tabellen")
    func upgradeFromSchema1() async throws {
        let path = Self.databasePath()
        var handle: OpaquePointer?
        #expect(sqlite3_open(path, &handle) == SQLITE_OK)
        let old = """
            CREATE TABLE notifications (id INTEGER PRIMARY KEY AUTOINCREMENT, session_id TEXT NOT NULL,
                characteristic TEXT NOT NULL, received_at INTEGER NOT NULL, block INTEGER, bytes BLOB NOT NULL);
            CREATE TABLE sessions (id TEXT PRIMARY KEY, report TEXT NOT NULL, updated_at INTEGER NOT NULL);
            PRAGMA user_version = 1;
            """
        #expect(sqlite3_exec(handle, old, nil, nil, nil) == SQLITE_OK)
        sqlite3_close(handle)

        let store = try SQLiteStore(path: path)
        try await store.append(Self.notifications(unix: [7, 8], heartRate: { _ in 52 }))
        _ = try await deriveAll(store, limit: 50)
        #expect(try await store.heartSamples(from: 0, to: 100).count == 2)
    }
}
