import Foundation
import Testing
@testable import BandKit

private func temporaryDatabase() -> String {
    FileManager.default.temporaryDirectory.appendingPathComponent("bandkit-\(UUID().uuidString).sqlite").path
}

private func sample(_ index: Int, block: Int? = 1) -> RawNotification {
    RawNotification(
        sessionID: "2026-12-09T10:00:00.000Z",
        characteristic: index % 2 == 0 ? .data : .cmd,
        receivedAt: Date(timeIntervalSince1970: 1_765_000_000 + Double(index) / 1000),
        block: block,
        bytes: (0..<(index % 7 + 1)).map { UInt8(truncatingIfNeeded: $0 * 31 + index) }
    )
}

private func fileSize(_ path: String) throws -> Int {
    (try FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber)?.intValue ?? 0
}

@Suite("SQLite-Speicher")
struct SQLiteStoreTests {
    @Test("Gespeicherte Pakete kommen unverändert und in Reihenfolge zurück")
    func roundTrip() async throws {
        let store = try SQLiteStore(path: temporaryDatabase())
        let batch = (0..<10).map { sample($0) } + [sample(10, block: nil)]
        try await store.append(batch)
        #expect(try await store.notificationCount() == 11)
        let rows = try await store.notifications(after: 0, limit: 100)
        #expect(rows.map(\.notification) == batch)
        #expect(rows.map(\.id) == Array(1...11))
    }

    @Test("WAL ist an, Commits leeren auch den Cache des Speichers")
    func durableSettings() async throws {
        let store = try SQLiteStore(path: temporaryDatabase())
        #expect(try await store.setting("journal_mode") == "wal")
        #expect(try await store.setting("synchronous") == "2")
        #expect(try await store.setting("fullfsync") == "1")
        #expect(try await store.setting("checkpoint_fullfsync") == "1")
    }

    @Test("Lesen in Stücken setzt nach der letzten ID fort")
    func pagedRead() async throws {
        let store = try SQLiteStore(path: temporaryDatabase())
        try await store.append((0..<25).map { sample($0) })
        let first = try await store.notifications(after: 0, limit: 10)
        let second = try await store.notifications(after: first.last!.id, limit: 10)
        let third = try await store.notifications(after: second.last!.id, limit: 10)
        #expect(first.count == 10 && second.count == 10 && third.count == 5)
    }

    @Test("Daten überstehen das Schließen und erneute Öffnen")
    func survivesReopen() async throws {
        let path = temporaryDatabase()
        do {
            let store = try SQLiteStore(path: path)
            try await store.append([sample(1), sample(2)])
        }
        let reopened = try SQLiteStore(path: path)
        #expect(try await reopened.notificationCount() == 2)
    }

    @Test("Die Größe der Datenbank wächst mit den Paketen und zählt Seiten im WAL mit")
    func databaseBytes() async throws {
        let path = temporaryDatabase()
        let store = try SQLiteStore(path: path)
        let empty = try await store.databaseBytes()
        #expect(empty > 0)
        try await store.append((0..<2_000).map { sample($0) })
        let filled = try await store.databaseBytes()
        #expect(filled > empty)
        // Far below the auto-checkpoint of 1000 WAL pages: the new pages are only in the
        // WAL, so the main file is still smaller, but page_count counts them anyway.
        #expect(try fileSize(path) < filled)
    }

    @Test("Sitzungsberichte werden ersetzt statt verdoppelt")
    func sessionReports() async throws {
        let store = try SQLiteStore(path: temporaryDatabase())
        let (session, _, _) = makeSession(blocks: [])
        var report = await session.report()
        try await store.saveSession(report)
        report.log = ["zweite Fassung"]
        try await store.saveSession(report)
        let reports = try await store.sessions()
        #expect(reports.count == 1)
        #expect(reports.first?.log == ["zweite Fassung"])
    }

    @Test("Ein voller Sync gegen SQLite speichert alles, was das Armband geschickt hat")
    func syncAgainstSQLite() async throws {
        let store = try SQLiteStore(path: temporaryDatabase())
        let fakeStore = FakeStore()
        let band = FakeBand(blocks: [records(from: 1_765_000_000, count: 40), records(from: 1_765_000_040, count: 40)], store: fakeStore)
        let session = SyncSession(transport: band, store: store, deviceName: "Testband", appVersion: "0.0.0", config: fastConfig)
        band.session = session
        try await session.prepare()
        try await session.startDownload(.full)
        #expect(await waitForFinish(session) == .completed)
        #expect(try await store.notificationCount() == band.emitted)
        #expect(try await store.sessions().count == 1)
    }
}
