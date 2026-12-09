import Testing
@testable import BandKit

private let ascii = Array("123456789".utf8)

@Suite("Frame und Prüfsummen")
struct FrameTests {
    @Test("crc8 liefert den Prüfwert von CRC-8 (Poly 0x07)")
    func crc8CheckValue() {
        #expect(Checksum.crc8(ascii) == 0xF4)
    }

    @Test("crc8 passt zum Kopf eines echten Mitschnitts (Länge 0x0784)")
    func crc8RealHeader() {
        #expect(Checksum.crc8([0x84, 0x07]) == 0xF7)
    }

    @Test("crc32 liefert den zlib-Prüfwert")
    func crc32CheckValue() {
        #expect(Checksum.crc32(ascii) == 0xCBF4_3926)
    }

    @Test("build baut GET_BATTERY_LEVEL korrekt auf")
    func buildBatteryCommand() {
        let frame = Frame.build(type: PacketType.command.rawValue, seq: 1, cmd: 26, payload: [0x00])
        // len = 3 (type, seq, cmd) + 1 payload + 4 crc32 = 8
        #expect(frame.count == 12)
        #expect(frame[0] == 0xAA)
        #expect(Bytes.u16LE(frame, at: 1) == 8)
        #expect(frame[3] == Checksum.crc8([8, 0]))
        #expect(Array(frame[4..<8]) == [35, 1, 26, 0])
        #expect(Bytes.u32LE(frame, at: 8) == Checksum.crc32([35, 1, 26, 0]))
    }

    @Test("parsing liest einen gebauten Frame zurück")
    func roundTrip() throws {
        let bytes = Frame.build(type: PacketType.command.rawValue, seq: 200, cmd: 10, payload: [1, 2, 3, 4, 0, 0, 0, 0])
        let frame = try Frame(parsing: bytes)
        #expect(frame.type == 35)
        #expect(frame.packetType == .command)
        #expect(frame.seq == 200)
        #expect(frame.cmd == 10)
        #expect(frame.payload == [1, 2, 3, 4, 0, 0, 0, 0])
        #expect(frame.bytes == bytes)
    }

    @Test("parsing erkennt beschädigte Frames")
    func rejectsDamagedFrames() {
        let frame = Frame.build(type: PacketType.command.rawValue, seq: 1, cmd: 26, payload: [0x00])
        var broken = frame
        broken[7] ^= 0xFF
        #expect(throws: FrameError.crc32Mismatch) { try Frame(parsing: broken) }
        var badHeader = frame
        badHeader[3] ^= 0xFF
        #expect(throws: FrameError.invalidHeader) { try Frame(parsing: badHeader) }
        #expect(throws: FrameError.lengthMismatch(actual: 10, expected: 12)) {
            try Frame(parsing: Array(frame[0..<10]))
        }
    }

    @Test("announcedSize verwirft Daten ohne Startbyte")
    func announcedSize() {
        let crc = Checksum.crc8([8, 0])
        #expect(Frame.announcedSize([0x00, 0x08, 0x00, crc]) == nil)
        #expect(Frame.announcedSize([0xAA, 0x08, 0x00, crc]) == 12)
        #expect(Frame.announcedSize([0xAA, 0x08]) == nil)
    }

    @Test("hex und init(hex:) sind umkehrbar")
    func hexRoundTrip() {
        let bytes: [UInt8] = [0, 1, 0xAB, 0xFF]
        #expect(bytes.hex == "0001abff")
        #expect([UInt8](hex: "0001abff") == bytes)
        #expect([UInt8](hex: "00 01 ab ff") == bytes)
        #expect([UInt8](hex: "abc") == nil)
        #expect([UInt8](hex: "zz") == nil)
    }
}
