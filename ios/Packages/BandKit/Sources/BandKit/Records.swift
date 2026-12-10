import Foundation

/// One historical record (packet type 47) with the fields checked on the own band:
/// time, heart rate and the RR intervals. The complete frame stays available, so tools
/// can look at fields that are not confirmed yet (see docs/protokoll.md).
public struct HistoricalRecord: Equatable, Sendable {
    public let unix: UInt32
    public let heartRate: UInt8
    /// Record format (seq of the frame), 24 on the own band.
    public let version: UInt8
    /// Beat-to-beat intervals in milliseconds, as sent by the band (not cleaned).
    public let rrIntervals: [UInt16]
    /// The complete frame, start byte to CRC32.
    public let bytes: [UInt8]

    /// The record format whose fields are checked on the own band (docs/protokoll.md).
    /// Other versions may place the fields elsewhere.
    public static let confirmedVersion: UInt8 = 24

    static let rrCountOffset = 22
    static let rrOffset = 23

    public init?(_ frame: Frame) {
        guard let header = HistoricalHeader(frame) else { return nil }
        let bytes = frame.bytes
        let end = bytes.count - 4 // CRC32
        var intervals: [UInt16] = []
        if Self.rrCountOffset < end {
            let count = Int(bytes[Self.rrCountOffset])
            for index in 0..<count {
                let offset = Self.rrOffset + 2 * index
                guard offset + 2 <= end else { break }
                intervals.append(Bytes.u16LE(bytes, at: offset))
            }
        }
        unix = header.unix
        heartRate = header.heartRate
        version = header.version
        rrIntervals = intervals
        self.bytes = bytes
    }

    public var date: Date { Date(timeIntervalSince1970: TimeInterval(unix)) }
}

/// Reads historical records from stored notifications in the order they were stored.
/// Each session (connection) gets its own reassembler; only the data characteristic
/// carries records.
///
/// `resumeAfter` is the last notification ID after which no frame was half finished.
/// A later run that starts right after it reads every record again that it might have
/// missed; records read twice must therefore be handled idempotently.
public struct RecordReader: Sendable {
    public private(set) var resumeAfter: Int64
    /// Frames, dropped bytes and CRC errors over all sessions read so far.
    public private(set) var stats = ReassemblerStats()

    private var sessionID: String?
    private var reassembler = Reassembler()

    public init(resumeAfter: Int64 = 0) {
        self.resumeAfter = resumeAfter
    }

    public mutating func push(_ stored: StoredNotification) -> [HistoricalRecord] {
        let notification = stored.notification
        if notification.sessionID != sessionID {
            finishSession()
            sessionID = notification.sessionID
        }
        var records: [HistoricalRecord] = []
        if notification.characteristic == .data {
            records = reassembler.push(notification.bytes).compactMap(HistoricalRecord.init)
        }
        if reassembler.isIdle { resumeAfter = stored.id }
        return records
    }

    /// Adds the counters of the current session; a half frame at its end is dropped.
    public mutating func finish() -> ReassemblerStats {
        finishSession()
        return stats
    }

    private mutating func finishSession() {
        reassembler.reset()
        stats.frames += reassembler.stats.frames
        stats.droppedBytes += reassembler.stats.droppedBytes
        stats.crcErrors += reassembler.stats.crcErrors
        reassembler = Reassembler()
    }
}
