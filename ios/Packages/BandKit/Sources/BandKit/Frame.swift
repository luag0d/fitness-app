// Frame layout of the band protocol (see docs/protokoll.md):
//
//   AA | len u16 LE | crc8(len bytes) | type | seq | cmd | payload … | crc32 LE
//
// `len` counts the inner part (type, seq, cmd, payload) plus the 4 CRC32 bytes.
// The full frame is therefore 4 + len bytes long.

public enum PacketType: UInt8, Sendable {
    case command = 35
    case commandResponse = 36
    case realtimeData = 40
    case realtimeRawData = 43
    case historicalData = 47
    case event = 48
    case metadata = 49
    case consoleLog = 50
}

public enum FrameError: Error, Equatable, Sendable {
    case invalidHeader
    case lengthMismatch(actual: Int, expected: Int)
    case crc32Mismatch
}

public enum Checksum {
    /// CRC-8, polynomial 0x07, init 0x00, no reflection, no final xor.
    public static func crc8(_ bytes: some Sequence<UInt8>) -> UInt8 {
        var crc: UInt8 = 0
        for byte in bytes { crc = crc8Table[Int(crc ^ byte)] }
        return crc
    }

    /// CRC-32 as used by zlib (reflected, polynomial 0xEDB88320).
    public static func crc32(_ bytes: some Sequence<UInt8>) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in bytes { crc = crc32Table[Int((crc ^ UInt32(byte)) & 0xFF)] ^ (crc >> 8) }
        return crc ^ 0xFFFF_FFFF
    }

    private static let crc8Table: [UInt8] = (0..<256).map { index in
        var c = UInt8(index)
        for _ in 0..<8 { c = (c & 0x80) != 0 ? (c << 1) ^ 0x07 : c << 1 }
        return c
    }

    private static let crc32Table: [UInt32] = (0..<256).map { index in
        var c = UInt32(index)
        for _ in 0..<8 { c = (c & 1) != 0 ? 0xEDB8_8320 ^ (c >> 1) : c >> 1 }
        return c
    }
}

/// A complete, checked frame. The original bytes are kept unchanged.
public struct Frame: Equatable, Sendable {
    public static let startByte: UInt8 = 0xAA
    public static let headerSize = 4

    /// The complete frame, start byte to CRC32.
    public let bytes: [UInt8]

    public var type: UInt8 { bytes[4] }
    public var seq: UInt8 { bytes[5] }
    public var cmd: UInt8 { bytes[6] }
    public var packetType: PacketType? { PacketType(rawValue: type) }
    /// Payload between cmd and CRC32, re-indexed from 0.
    public var payload: [UInt8] { Array(bytes[7..<(bytes.count - 4)]) }

    /// Validates header, length and CRC32. Throws for malformed input.
    public init(parsing bytes: [UInt8]) throws {
        guard let size = Frame.announcedSize(bytes) else { throw FrameError.invalidHeader }
        guard bytes.count == size else {
            throw FrameError.lengthMismatch(actual: bytes.count, expected: size)
        }
        let expected = Bytes.u32LE(bytes, at: size - 4)
        guard Checksum.crc32(bytes[4..<(size - 4)]) == expected else { throw FrameError.crc32Mismatch }
        self.bytes = bytes
    }

    /// Builds the bytes of a complete frame.
    public static func build(type: UInt8, seq: UInt8, cmd: UInt8, payload: [UInt8] = []) -> [UInt8] {
        let length = 3 + payload.count + 4
        precondition(length <= 0xFFFF, "Frame zu lang")
        var frame: [UInt8] = [startByte, UInt8(length & 0xFF), UInt8(length >> 8)]
        frame.append(Checksum.crc8(frame[1...2]))
        let inner = [type, seq, cmd] + payload
        frame += inner
        frame += Bytes.le(Checksum.crc32(inner))
        return frame
    }

    /// Total frame size announced by a header, or nil if the header is unusable.
    public static func announcedSize(_ bytes: some Collection<UInt8>) -> Int? {
        let header = Array(bytes.prefix(headerSize))
        guard header.count == headerSize, header[0] == startByte else { return nil }
        guard Checksum.crc8(header[1...2]) == header[3] else { return nil }
        let length = Int(header[1]) | (Int(header[2]) << 8)
        guard length >= 7 else { return nil }
        return headerSize + length
    }
}
