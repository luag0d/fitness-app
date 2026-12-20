import Foundation
import Testing
@testable import BandKit

@Suite("Sync-Ablauf mit simuliertem Armband")
struct SyncSessionTests {
    @Test("Voll-Download speichert jeden Block vor der Quittung")
    func fullDownloadStoresBeforeAck() async throws {
        let (session, band, store) = makeSession(blocks: [[], records(from: 1_765_000_000, count: 50), records(from: 1_765_000_050, count: 50)])
        try await session.prepare()
        try await session.startDownload(.full)
        #expect(await waitForFinish(session) == .completed)

        #expect(band.violations.isEmpty)
        #expect(band.sent.filter { $0 == .historicalDataResult }.count == 3)
        let report = await session.report()
        let download = try #require(report.downloads.last)
        #expect(download.blocksCompleted == 3)
        #expect(download.acksSent == 3)
        #expect(download.historicalRecords == 100)
        #expect(download.recordVersion == 24)
        #expect(download.timing?.blocks == 3)
        #expect(await store.count == band.emitted)
    }

    @Test("SET_CLOCK ohne Antwort hält den Handshake nicht auf")
    func handshakeWithoutClockResponse() async throws {
        let (session, _, _) = makeSession(blocks: [])
        try await session.prepare()
        let report = await session.report()
        #expect(report.connection.bonded)
        #expect(report.connection.batteryPercent == 99.7)
        #expect(report.connection.responses.count == 6)
        #expect(report.connection.responses.first { $0.command == "SET_CLOCK" }?.response == nil)
        #expect(report.connection.responses.filter { $0.response != nil }.count == 5)
        #expect(await session.isReady)
    }

    @Test("Jede Verbindung stellt die Uhr mit der aktuellen Zeit in 9 Bytes")
    func handshakeSetsClock() async throws {
        for _ in 0..<2 {
            let (session, band, _) = makeSession(blocks: [])
            let before = UInt32(Date().timeIntervalSince1970)
            try await session.prepare()
            let after = UInt32(Date().timeIntervalSince1970)
            let payload = try #require(band.clockPayloads.first)
            #expect(band.clockPayloads.count == 1)
            #expect(payload.count == 9)
            #expect(Array(payload[4...]) == [0, 0, 0, 0, 0])
            let unix = Bytes.u32LE(payload, at: 0)
            #expect(unix >= before && unix <= after)
        }
    }

    @Test("Der Handshake läuft genau einmal pro Verbindung")
    func handshakeOnce() async throws {
        let (session, band, _) = makeSession(blocks: [])
        try await session.prepare()
        await #expect(throws: SyncError.handshakeAlreadyDone) { try await session.prepare() }
        #expect(band.sent.filter { $0 == .getHelloHarvard }.count == 1)
    }

    @Test("Probe quittiert nichts und bricht danach ab")
    func probeNeverAcknowledges() async throws {
        let (session, band, _) = makeSession(blocks: [records(from: 1_765_000_000, count: 10)])
        try await session.prepare()
        try await session.startDownload(.probe)
        #expect(await waitForFinish(session) == .probeCompleted)
        #expect(!band.sent.contains(.historicalDataResult))
        #expect(band.sent.last == .abortHistoricalTransmits)
        #expect(await session.probeSucceeded)
    }

    @Test("Scheitert das Speichern, geht keine Quittung raus")
    func storageFailureBlocksAck() async throws {
        let (session, band, store) = makeSession(blocks: [records(from: 1_765_000_000, count: 20)])
        try await session.prepare()
        await store.failAlways(true)
        try await session.startDownload(.full)
        #expect(await waitForFinish(session) == .storageError)
        #expect(!band.sent.contains(.historicalDataResult))
        #expect(band.sent.contains(.abortHistoricalTransmits))
    }

    @Test("Ein gescheiterter Zwischenspeicher verliert keine Pakete")
    func failedPeriodicFlushLosesNothing() async throws {
        let (session, band, store) = makeSession(
            blocks: [records(from: 1_765_000_000, count: 30), records(from: 1_765_000_030, count: 30)],
            behaviour: .pauseMidBlock
        )
        try await session.prepare()
        await store.fail(times: 1)
        try await session.startDownload(.full)
        #expect(await waitForFinish(session) == .completed)
        #expect(await store.failedAppends == 1)
        #expect(band.violations.isEmpty)
        #expect(await store.count == band.emitted)
    }

    @Test("Ein Verbindungsabbruch beendet den Download und speichert, was da ist")
    func disconnectEndsDownload() async throws {
        let (session, band, store) = makeSession(blocks: [records(from: 1_765_000_000, count: 5)], behaviour: .disconnectDuringBlock)
        try await session.prepare()
        try await session.startDownload(.full)
        #expect(await waitForFinish(session) == .disconnected)
        #expect(!band.sent.contains(.historicalDataResult))
        #expect(await !session.isReady)
        #expect(await store.count == band.emitted)
    }

    @Test("Ohne Daten beendet der Leerlauf-Wächter den Download")
    func idleTimeout() async throws {
        let (session, band, _) = makeSession(blocks: [records(from: 1_765_000_000, count: 5)], behaviour: .silent)
        try await session.prepare()
        try await session.startDownload(.full)
        #expect(await waitForFinish(session) == .idle)
        #expect(band.sent.last == .abortHistoricalTransmits)
    }

    @Test("Ein fehlgeschlagener Start blockiert keinen neuen Versuch")
    func failedStartDoesNotBlock() async throws {
        let (session, band, _) = makeSession(blocks: [records(from: 1_765_000_000, count: 5)])
        try await session.prepare()
        band.failWrites(of: .sendHistoricalData)
        await #expect(throws: FakeBand.WriteFailed.self) { try await session.startDownload(.full) }
        #expect(await waitForFinish(session) == .error)
        #expect(await !session.isDownloading)
        band.failWrites(of: .sendHistoricalData, false)
        try await session.startDownload(.full)
        #expect(await waitForFinish(session) == .completed)
    }

    @Test("Abbrechen schickt den Abbruch und quittiert nichts mehr")
    func abort() async throws {
        let (session, band, _) = makeSession(blocks: [records(from: 1_765_000_000, count: 5)], behaviour: .silent)
        try await session.prepare()
        try await session.startDownload(.full)
        await session.abortDownload()
        let report = await session.report()
        #expect(report.downloads.last?.endReason == .aborted)
        #expect(band.sent.last == .abortHistoricalTransmits)
    }

    @Test("Mehrere Downloads auf einer Verbindung ohne zweiten Handshake, mit Anlass im Bericht")
    func severalDownloadsOneHandshake() async throws {
        let (session, band, _) = makeSession(blocks: [records(from: 1_765_000_000, count: 10)])
        try await session.prepare()
        try await session.startDownload(.full, trigger: .connected)
        #expect(await waitForFinish(session) == .completed)
        try await session.startDownload(.full, trigger: .bandActivity)
        #expect(await waitForFinish(session) == .completed)

        #expect(band.sent.filter { $0 == .getHelloHarvard }.count == 1)
        let report = await session.report()
        #expect(report.downloads.map(\.trigger) == [.connected, .bandActivity])
        #expect(report.downloadsTotal == 2)
        #expect(report.recordsTotal == 10)
    }

    @Test("Der Bericht behält nur die letzten Downloads, zählt aber alle")
    func reportKeepsRecentDownloads() async throws {
        let (session, _, _) = makeSession(blocks: [])
        try await session.prepare()
        for _ in 0...SyncSession.keptDownloads {
            try await session.startDownload(.full, trigger: .backgroundRefresh)
            #expect(await waitForFinish(session) == .completed)
        }
        let report = await session.report()
        #expect(report.downloads.count == SyncSession.keptDownloads)
        #expect(report.downloadsTotal == SyncSession.keptDownloads + 1)
    }

    @Test("Pakete außerhalb eines Downloads melden Aktivität, höchstens einmal pro Intervall")
    func bandActivityOutsideDownload() async throws {
        let (session, _, store) = makeSession(blocks: [])
        try await session.prepare()
        let counter = Task { await countActivity(session) }
        let event = Frame.build(type: PacketType.event.rawValue, seq: 0, cmd: 0, payload: [0x01])
        session.receive(.event, event)
        session.receive(.event, event)
        try await Task.sleep(for: .milliseconds(100))
        counter.cancel()
        #expect(await counter.value == 1)
        try await session.flush()
        #expect(await store.count >= 2)
    }

    @Test("Außerhalb eines Downloads höchstens 120 Pakete je Fenster, im nächsten Fenster wieder")
    func limitOutsideDownload() async throws {
        var config = fastConfig
        config.outsideDownloadWindow = .milliseconds(400)
        let (session, _, store) = makeSession(blocks: [], config: config)
        try await session.prepare()
        try await Task.sleep(for: .milliseconds(500))
        try await session.flush()
        let before = await store.count
        let event = Frame.build(type: PacketType.event.rawValue, seq: 0, cmd: 0, payload: [0x01])
        for _ in 0..<130 { session.receive(.event, event) }
        try await Task.sleep(for: .milliseconds(100))
        try await session.flush()
        let limit = SyncSession.outsideDownloadPerMinute
        #expect(await store.count - before == limit)
        let report = await session.report()
        #expect(report.storage.droppedOutsideDownload == 130 - limit)
        #expect(report.log.filter { $0.contains("verworfen") }.count == 1)
        try await Task.sleep(for: .milliseconds(500))
        for _ in 0..<5 { session.receive(.event, event) }
        try await Task.sleep(for: .milliseconds(100))
        try await session.flush()
        #expect(await store.count - before == limit + 5)
    }

    @Test("Antworten im Handshake zählen nicht mit, auch nach vielen Paketen davor")
    func handshakeAnswersBypassLimit() async throws {
        let (session, _, _) = makeSession(blocks: [])
        let stream = Frame.build(type: PacketType.event.rawValue, seq: 0, cmd: 0, payload: [0x01])
        for _ in 0..<200 { session.receive(.data, stream) }
        try await session.prepare()
        let report = await session.report()
        #expect(report.storage.droppedOutsideDownload == 200 - SyncSession.outsideDownloadPerMinute)
        // As without the stream: every command but SET_CLOCK has its answer.
        #expect(report.connection.responses.count == 6)
        #expect(report.connection.responses.filter { $0.response != nil }.count == 5)
    }

    @Test("Während eines Downloads gilt die Grenze nicht")
    func noLimitDuringDownload() async throws {
        let (session, _, store) = makeSession(blocks: [records(from: 1_765_000_000, count: 5)], behaviour: .silent)
        try await session.prepare()
        try await session.startDownload(.full)
        try await Task.sleep(for: .milliseconds(100))
        try await session.flush()
        let before = await store.count
        let event = Frame.build(type: PacketType.event.rawValue, seq: 0, cmd: 0, payload: [0x01])
        for _ in 0..<300 { session.receive(.event, event) }
        try await Task.sleep(for: .milliseconds(200))
        try await session.flush()
        #expect(await store.count == before + 300)
        #expect(await session.report().storage.droppedOutsideDownload == 0)
        await session.abortDownload()
    }

    @Test("Während eines Downloads gibt es keine Aktivitätsmeldung")
    func noBandActivityDuringDownload() async throws {
        let (session, _, _) = makeSession(blocks: [records(from: 1_765_000_000, count: 5)], behaviour: .silent)
        try await session.prepare()
        try await session.startDownload(.full)
        let counter = Task { await countActivity(session) }
        session.receive(.event, Frame.build(type: PacketType.event.rawValue, seq: 0, cmd: 0, payload: [0x01]))
        try await Task.sleep(for: .milliseconds(100))
        counter.cancel()
        #expect(await counter.value == 0)
        await session.abortDownload()
    }

    @Test("Der Bericht lässt sich als JSON kodieren und wieder lesen")
    func reportRoundTrip() async throws {
        let (session, _, store) = makeSession(blocks: [records(from: 1_765_000_000, count: 10)])
        try await session.prepare()
        try await session.startDownload(.full)
        #expect(await waitForFinish(session) == .completed)
        let report = await session.report()
        let data = try SessionReport.encoder(pretty: true).encode(report)
        let decoded = try SessionReport.decoder().decode(SessionReport.self, from: data)
        #expect(decoded.downloads.count == report.downloads.count)
        #expect(decoded.connection.responses == report.connection.responses)
        #expect(await !store.sessions.isEmpty)
    }
}

/// Counts `bandActivity` events until the task is cancelled.
func countActivity(_ session: SyncSession) async -> Int {
    var count = 0
    for await event in session.events {
        if case .bandActivity = event { count += 1 }
    }
    return count
}
