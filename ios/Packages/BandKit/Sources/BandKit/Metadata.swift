// Parsing of metadata, historical records and responses. Offsets are positions
// in the complete frame (start byte = offset 0), as in docs/protokoll.md.

public enum MetaType: UInt8, Sendable {
    case historyStart = 1
    case historyEnd = 2
    case historyComplete = 3
}

extension Frame {
    /// Metadata type, or nil for other frames and unknown metadata.
    public var metaType: MetaType? {
        packetType == .metadata ? MetaType(rawValue: cmd) : nil
    }
}

/// End of a block: its time, the trim value and the 8 bytes to acknowledge it with.
public struct HistoryEnd: Equatable, Sendable {
    public let unix: UInt32
    public let trim: UInt32
    public let ackData: [UInt8]

    private static let unixOffset = 7
    private static let ackOffset = 17 // trim is the first u32 of the ack data
    private static let ackLength = 8

    public init(_ frame: Frame) throws {
        guard frame.metaType == .historyEnd else { throw ProtocolError.notHistoryEnd }
        let bytes = frame.bytes
        // The ack data must lie completely before the trailing CRC32.
        guard bytes.count >= Self.ackOffset + Self.ackLength + 4 else { throw ProtocolError.frameTooShort }
        unix = Bytes.u32LE(bytes, at: Self.unixOffset)
        trim = Bytes.u32LE(bytes, at: Self.ackOffset)
        ackData = Array(bytes[Self.ackOffset..<(Self.ackOffset + Self.ackLength)])
    }
}

/// Timestamp and heart rate of a historical record. `version` is the record format (seq).
public struct HistoricalHeader: Equatable, Sendable {
    public let unix: UInt32
    public let heartRate: UInt8
    public let version: UInt8

    private static let unixOffset = 11
    private static let heartRateOffset = 21

    public init?(_ frame: Frame) {
        guard frame.packetType == .historicalData,
              frame.bytes.count >= Self.heartRateOffset + 1 + 4 else { return nil }
        unix = Bytes.u32LE(frame.bytes, at: Self.unixOffset)
        heartRate = frame.bytes[Self.heartRateOffset]
        version = frame.seq
    }

    public init(unix: UInt32, heartRate: UInt8, version: UInt8) {
        self.unix = unix
        self.heartRate = heartRate
        self.version = version
    }
}

public enum Battery {
    /// Percentage from a GET_BATTERY_LEVEL response (u16 at payload offset 2, divided by 10).
    public static func percent(from frame: Frame) -> Double? {
        guard frame.packetType == .commandResponse else { return nil }
        let payload = frame.payload
        guard payload.count >= 4 else { return nil }
        let raw = Bytes.u16LE(payload, at: 2)
        return raw <= 1000 ? Double(raw) / 10 : nil
    }
}

/// Whether band timestamps look like a running clock. A band that lost its
/// clock stops logging biometrics (see docs/protokoll.md).
public enum ClockPlausibility: String, Codable, Sendable {
    case ok
    case tooOld = "zu-alt"
    case inFuture = "in-zukunft"

    /// 2021-01-01 00:00 UTC, before this band model was launched.
    static let earliestPlausible: Int64 = 1_609_459_200

    public static func judge(unix: Int64, now: Int64) -> ClockPlausibility {
        if unix < earliestPlausible { return .tooOld }
        if unix > now + 300 { return .inFuture }
        return .ok
    }
}
