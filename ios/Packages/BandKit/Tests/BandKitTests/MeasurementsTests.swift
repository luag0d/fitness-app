import Foundation
import Testing
@testable import BandKit

// Ein Block nur mit Firmware-Logs, danach zwei Datenblöcke mit je 50 Datensätzen.
private let timings = [
    BlockTiming(block: 1, startAt: 0, endAt: 400, doneAt: 500, flushMs: 20, ackMs: 80, records: 0, bytes: 4000),
    BlockTiming(block: 2, startAt: 550, endAt: 1150, doneAt: 1250, flushMs: 30, ackMs: 70, records: 50, bytes: 5700),
    BlockTiming(block: 3, startAt: 1300, endAt: 1900, doneAt: 2050, flushMs: 30, ackMs: 70, records: 50, bytes: 5700),
]

private func baseDownload() -> DownloadState {
    var state = DownloadState(id: 1, mode: .full, startedAt: Date(timeIntervalSince1970: 1000))
    state.endedAt = Date(timeIntervalSince1970: 1002.1)
    state.endReason = .completed
    state.blocksCompleted = 3
    state.acksSent = 3
    state.framesByType = ["47": 100, "50": 40]
    state.notifications = 200
    state.bytes = 15_400
    state.historicalRecords = 100
    state.firstRecordUnix = 1_765_000_000
    state.lastRecordUnix = 1_765_000_099
    state.firstDataAt = Date(timeIntervalSince1970: 1000.1)
    state.historyEnds = [HistoryEndInfo(unix: 1_765_000_100, trim: 3)]
    state.blockTimings = timings
    return state
}

@Suite("Messwerte und Hochrechnung")
struct MeasurementsTests {
    @Test("summarize teilt die Zeit auf Übertragung, Speichern, Quittung und Lücken auf")
    func timingShares() throws {
        let t = try #require(Measurements.summarize(timings))
        #expect(t.blocks == 3)
        #expect(t.transferMs == 400 + 600 + 600)
        #expect(t.flushMs == 80)
        #expect(t.ackMs == 220)
        #expect(t.gapMs == 50 + 50)
        #expect(t.avgAckMs == 73)
        // Datenblöcke: Block 2 bis Start von Block 3 (750 ms), Block 3 bis Quittung (750 ms)
        #expect(t.dataBlocks == DataBlocks(ms: 1500, records: 100, bytes: 11_400))
        #expect(t.recent.count == 3)
    }

    @Test("summarize kommt ohne Blöcke aus")
    func noBlocks() {
        #expect(Measurements.summarize([]) == nil)
    }

    @Test("projectDay rechnet aus der Datensatzrate und lässt reine Log-Blöcke weg")
    func projection() throws {
        let p = try #require(Measurements.projectDay(Measurements.summarize(timings), records: 100, spanSeconds: 99))
        // 100 Datensätze in 1,5 s = 66,7/s; bei 1 Hz also 86400 / 66,7 = 1296 s pro Tag
        #expect(p.recordsPerSecond == 66.7)
        #expect(p.bytesPerRecord == 114)
        #expect(p.recordsPerRecordedSecond == 1)
        #expect(p.syncSecondsPerDay == 1296)
        #expect(p.bytesPerDay == 9_849_600)
    }

    @Test("Ladepausen in der Zeitspanne verfälschen die Hochrechnung nicht")
    func projectionIgnoresGaps() throws {
        // 24 h Datensätze in 26 h Spanne: Das Armband lag 2 h am Ladegerät.
        let p = try #require(Measurements.projectDay(Measurements.summarize(timings), records: 86_400, spanSeconds: 93_600))
        #expect(p.syncSecondsPerDay == 1296)
        #expect(p.recordsPerRecordedSecond == 0.92)
    }

    @Test("projectDay ohne Datensätze liefert nil")
    func projectionWithoutRecords() {
        #expect(Measurements.projectDay(Measurements.summarize([timings[0]]), records: 0, spanSeconds: nil) == nil)
    }

    @Test("Zusammenfassung enthält Durchsatz, Zeitanteile und Hochrechnung")
    func downloadSummary() {
        let state = baseDownload()
        let s = state.summary(at: state.endedAt!)
        #expect(s.durationMs == 2100)
        #expect(s.timeToFirstDataMs == 100)
        #expect(s.bytesPerSecond == 7333)
        #expect(s.recordedSpanSeconds == 99)
        #expect(s.timing?.blocks == 3)
        #expect(s.projection?.syncSecondsPerDay == 1296)
    }

    @Test("Zusammenfassung meldet unplausible Uhrzeit des Armbands")
    func implausibleClock() {
        var state = baseDownload()
        state.firstRecordUnix = 100
        state.lastRecordUnix = 200
        #expect(state.summary(at: Date(timeIntervalSince1970: 1_765_000_000)).clock == .tooOld)
    }

    @Test("Zusammenfassung kommt ohne Datensätze und ohne Zeiten aus")
    func emptySummary() {
        var state = baseDownload()
        state.historicalRecords = 0
        state.firstRecordUnix = nil
        state.lastRecordUnix = nil
        state.historyEnds = []
        state.blockTimings = []
        let s = state.summary(at: state.endedAt!)
        #expect(s.projection == nil)
        #expect(s.timing == nil)
        #expect(s.clock == nil)
    }
}
