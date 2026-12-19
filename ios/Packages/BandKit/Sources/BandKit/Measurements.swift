import Foundation

/// Timings of one block in ms relative to the start of the download.
public struct BlockTiming: Codable, Equatable, Sendable {
    public var block: Int
    /// HISTORY_START received.
    public var startAt: Double?
    /// HISTORY_END received.
    public var endAt: Double?
    /// Acknowledgement confirmed (or probe finished).
    public var doneAt: Double?
    public var flushMs: Double?
    public var ackMs: Double?
    public var records: Int
    public var bytes: Int

    public init(block: Int, startAt: Double? = nil, endAt: Double? = nil, doneAt: Double? = nil,
                flushMs: Double? = nil, ackMs: Double? = nil, records: Int = 0, bytes: Int = 0) {
        self.block = block
        self.startAt = startAt
        self.endAt = endAt
        self.doneAt = doneAt
        self.flushMs = flushMs
        self.ackMs = ackMs
        self.records = records
        self.bytes = bytes
    }
}

public struct DataBlocks: Codable, Equatable, Sendable {
    public var ms: Int
    public var records: Int
    public var bytes: Int
}

public struct RecentBlock: Codable, Equatable, Sendable {
    public var block: Int
    public var transferMs: Int?
    public var flushMs: Int?
    public var ackMs: Int?
    public var records: Int
    public var bytes: Int
}

/// Where the time of a download goes: transfer (HISTORY_START → HISTORY_END),
/// flush (storage commit), ack (confirmed write) and gap (ack done → next HISTORY_START).
public struct TimingSummary: Codable, Equatable, Sendable {
    public var blocks: Int
    public var transferMs: Int
    public var flushMs: Int
    public var ackMs: Int
    public var gapMs: Int
    public var avgTransferMs: Int?
    public var avgFlushMs: Int?
    public var avgAckMs: Int?
    public var avgGapMs: Int?
    /// Blocks containing records, the basis for the projection.
    public var dataBlocks: DataBlocks
    /// The last blocks raw, for closer analysis.
    public var recent: [RecentBlock]
}

/// Projected sync of one recorded day.
public struct Projection: Codable, Equatable, Sendable {
    public var recordsPerSecond: Double
    public var bytesPerRecord: Int
    /// Measured records per recorded second (about 1 at 1 Hz), nil for short spans. Info only:
    /// charging breaks inside the span would push it below 1.
    public var recordsPerRecordedSecond: Double?
    public var syncSecondsPerDay: Int
    public var bytesPerDay: Int
}

public enum Measurements {
    /// The band stores one record per second (confirmed on the device).
    public static let recordsPerDay = 86_400

    public static func summarize(_ timings: [BlockTiming]) -> TimingSummary? {
        guard !timings.isEmpty else { return nil }
        var transfer: [Double] = []
        var gaps: [Double] = []
        var dataMs = 0.0
        var dataRecords = 0
        var dataBytes = 0
        for (index, timing) in timings.enumerated() {
            if let start = timing.startAt, let end = timing.endAt { transfer.append(end - start) }
            let next = index + 1 < timings.count ? timings[index + 1] : nil
            if let nextStart = next?.startAt, let done = timing.doneAt { gaps.append(nextStart - done) }
            if timing.records > 0, let start = timing.startAt {
                // A block's cycle runs until the next block starts, so gaps are included.
                if let cycleEnd = next?.startAt ?? timing.doneAt ?? timing.endAt {
                    dataMs += cycleEnd - start
                    dataRecords += timing.records
                    dataBytes += timing.bytes
                }
            }
        }
        let flush = timings.compactMap(\.flushMs)
        let ack = timings.compactMap(\.ackMs)
        return TimingSummary(
            blocks: timings.count,
            transferMs: round(transfer.reduce(0, +)),
            flushMs: round(flush.reduce(0, +)),
            ackMs: round(ack.reduce(0, +)),
            gapMs: round(gaps.reduce(0, +)),
            avgTransferMs: average(transfer),
            avgFlushMs: average(flush),
            avgAckMs: average(ack),
            avgGapMs: average(gaps),
            dataBlocks: DataBlocks(ms: round(dataMs), records: dataRecords, bytes: dataBytes),
            recent: timings.suffix(30).map { timing in
                RecentBlock(
                    block: timing.block,
                    transferMs: timing.startAt.flatMap { start in timing.endAt.map { round($0 - start) } },
                    flushMs: timing.flushMs.map(round),
                    ackMs: timing.ackMs.map(round),
                    records: timing.records,
                    bytes: timing.bytes
                )
            }
        )
    }

    /// Projects the sync of one recorded day from the record rate of data blocks.
    /// Blocks with only firmware logs are left out, they would distort the rate.
    public static func projectDay(_ timing: TimingSummary?, records: Int, spanSeconds: Int?) -> Projection? {
        guard let data = timing?.dataBlocks, data.records > 0, data.ms > 0 else { return nil }
        let recordsPerSecond = Double(data.records) / (Double(data.ms) / 1000)
        let bytesPerRecord = Double(data.bytes) / Double(data.records)
        let perRecordedSecond = spanSeconds.flatMap { $0 >= 60 ? Double(records) / Double($0 + 1) : nil }
        return Projection(
            recordsPerSecond: (recordsPerSecond * 10).rounded() / 10,
            bytesPerRecord: round(bytesPerRecord),
            recordsPerRecordedSecond: perRecordedSecond.map { ($0 * 100).rounded() / 100 },
            syncSecondsPerDay: round(Double(recordsPerDay) / recordsPerSecond),
            bytesPerDay: round(Double(recordsPerDay) * bytesPerRecord)
        )
    }

    private static func round(_ value: Double) -> Int { Int(value.rounded()) }

    private static func average(_ values: [Double]) -> Int? {
        values.isEmpty ? nil : round(values.reduce(0, +) / Double(values.count))
    }
}

public enum DownloadMode: String, Codable, Sendable {
    case probe
    case full
}

public enum EndReason: String, Codable, Sendable {
    case completed = "fertig"
    case probeCompleted = "probe-fertig"
    case aborted = "abgebrochen"
    case idle = "leerlauf"
    case storageError = "speicherfehler"
    case error = "fehler"
    case disconnected = "verbindung-getrennt"
}

public struct HistoryEndInfo: Codable, Equatable, Sendable {
    public var unix: UInt32
    public var trim: UInt32
}

/// Measurements of one download, as shown in the app and in the report.
public struct DownloadSummary: Codable, Equatable, Sendable {
    public var mode: DownloadMode
    /// Why the download started; nil in reports from before step 4.
    public var trigger: SyncTrigger?
    public var startedAt: Date
    public var endReason: EndReason?
    public var durationMs: Int
    public var timeToFirstDataMs: Int?
    public var blocksCompleted: Int
    public var acksSent: Int
    public var notifications: Int
    public var bytes: Int
    public var bytesPerSecond: Int?
    public var framesByType: [String: Int]
    public var historicalRecords: Int
    public var recordVersion: UInt8?
    public var firstRecord: Date?
    public var lastRecord: Date?
    public var recordedSpanSeconds: Int?
    public var historyEnds: [HistoryEndInfo]
    public var clock: ClockPlausibility?
    public var projection: Projection?
    public var timing: TimingSummary?
}

/// Running state of one download inside the sync session.
struct DownloadState: Sendable {
    let id: Int
    let mode: DownloadMode
    let trigger: SyncTrigger
    let startedAt: Date
    let t0: ContinuousClock.Instant
    var endedAt: Date?
    var endReason: EndReason?
    var block = 1
    var blocksCompleted = 0
    var acksSent = 0
    var framesByType: [String: Int] = [:]
    var notifications = 0
    var bytes = 0
    var historicalRecords = 0
    var firstRecordUnix: UInt32?
    var lastRecordUnix: UInt32?
    var recordVersion: UInt8?
    var firstDataAt: Date?
    var historyEnds: [HistoryEndInfo] = []
    var currentBlock: BlockTiming?
    var blockTimings: [BlockTiming] = []

    init(id: Int, mode: DownloadMode, trigger: SyncTrigger = .manual, startedAt: Date,
         t0: ContinuousClock.Instant = .now) {
        self.id = id
        self.mode = mode
        self.trigger = trigger
        self.startedAt = startedAt
        self.t0 = t0
    }

    func summary(at now: Date) -> DownloadSummary {
        let durationMs = Int(((endedAt ?? now).timeIntervalSince(startedAt) * 1000).rounded())
        var span: Int?
        if let first = firstRecordUnix, let last = lastRecordUnix { span = Int(last) - Int(first) }
        let timing = Measurements.summarize(blockTimings)
        let newest = lastRecordUnix ?? historyEnds.last?.unix
        let seconds = Double(durationMs) / 1000
        return DownloadSummary(
            mode: mode,
            trigger: trigger,
            startedAt: startedAt,
            endReason: endReason,
            durationMs: durationMs,
            timeToFirstDataMs: firstDataAt.map { Int(($0.timeIntervalSince(startedAt) * 1000).rounded()) },
            blocksCompleted: blocksCompleted,
            acksSent: acksSent,
            notifications: notifications,
            bytes: bytes,
            bytesPerSecond: seconds > 0 ? Int((Double(bytes) / seconds).rounded()) : nil,
            framesByType: framesByType,
            historicalRecords: historicalRecords,
            recordVersion: recordVersion,
            firstRecord: firstRecordUnix.map { Date(timeIntervalSince1970: TimeInterval($0)) },
            lastRecord: lastRecordUnix.map { Date(timeIntervalSince1970: TimeInterval($0)) },
            recordedSpanSeconds: span,
            historyEnds: Array(historyEnds.suffix(20)),
            clock: newest.map { ClockPlausibility.judge(unix: Int64($0), now: Int64(now.timeIntervalSince1970)) },
            projection: Measurements.projectDay(timing, records: historicalRecords, spanSeconds: span),
            timing: timing
        )
    }
}
