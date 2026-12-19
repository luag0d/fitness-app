// Whitelist of commands this app may send. Only these cases exist, so reboot,
// firmware update, ship mode or force trim cannot even be expressed.
// Keep in sync with docs/protokoll.md.

public enum Command: UInt8, CaseIterable, Sendable {
    case setClock = 10
    case abortHistoricalTransmits = 20
    case sendHistoricalData = 22
    /// Acknowledges a block. The band frees it for good afterwards.
    case historicalDataResult = 23
    case getBatteryLevel = 26
    case getDataRange = 34
    case getHelloHarvard = 35
    case sendR10R11Realtime = 63
    case getAdvertisingNameHarvard = 76

    /// Name as in docs/protokoll.md, for logs and the report.
    public var name: String {
        switch self {
        case .setClock: "SET_CLOCK"
        case .abortHistoricalTransmits: "ABORT_HISTORICAL_TRANSMITS"
        case .sendHistoricalData: "SEND_HISTORICAL_DATA"
        case .historicalDataResult: "HISTORICAL_DATA_RESULT"
        case .getBatteryLevel: "GET_BATTERY_LEVEL"
        case .getDataRange: "GET_DATA_RANGE"
        case .getHelloHarvard: "GET_HELLO_HARVARD"
        case .sendR10R11Realtime: "SEND_R10_R11_REALTIME"
        case .getAdvertisingNameHarvard: "GET_ADVERTISING_NAME_HARVARD"
        }
    }

    /// Complete command frame.
    public func frame(seq: UInt8, payload: [UInt8] = [0x00]) -> [UInt8] {
        Frame.build(type: PacketType.command.rawValue, seq: seq, cmd: rawValue, payload: payload)
    }

    /// SET_CLOCK payload: unix seconds as u32 LE, followed by 5 zero bytes (9 bytes).
    /// The 8-byte form with 4 zero bytes never got an answer and never set the own band's
    /// clock (docs/protokoll.md, "Uhrzeit des Armbands").
    public static func setClockPayload(unix: UInt32) -> [UInt8] {
        Bytes.le(unix) + [0, 0, 0, 0, 0]
    }

    /// HISTORICAL_DATA_RESULT payload: 0x01 followed by the 8 ack bytes of the HISTORY_END frame.
    public static func historyAckPayload(_ ackData: [UInt8]) throws -> [UInt8] {
        guard ackData.count == 8 else { throw ProtocolError.ackDataLength(ackData.count) }
        return [0x01] + ackData
    }
}

public enum ProtocolError: Error, Equatable, Sendable {
    case ackDataLength(Int)
    case notHistoryEnd
    case frameTooShort
}
