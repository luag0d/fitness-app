import Testing
@testable import BandKit

@Suite("Befehle und Metadata")
struct ProtocolTests {
    @Test("Befehle bauen einen gültigen Frame")
    func commandFrame() throws {
        let frame = try Frame(parsing: Command.getBatteryLevel.frame(seq: 7))
        #expect(frame.packetType == .command)
        #expect(frame.cmd == 26)
        #expect(frame.payload == [0])
    }

    @Test("Die Whitelist enthält genau die freigegebenen Befehle")
    func whitelistIsExact() {
        #expect(Set(Command.allCases.map(\.rawValue)) == [10, 20, 22, 23, 26, 34, 35, 63, 76])
    }

    @Test("Gefährliche Befehle lassen sich nicht ausdrücken")
    func forbiddenCommandsDoNotExist() {
        // 25 Force Trim, 29 Reboot, 32 Power Cycle, 36 Firmware, 45 BLE-DFU, 96 High-Freq-Sync,
        // 142 Firmware (neu): dürfen nie gesendet werden.
        for raw: UInt8 in [0, 7, 25, 29, 32, 36, 45, 96, 142, 255] {
            #expect(Command(rawValue: raw) == nil)
        }
    }

    @Test("setClockPayload schreibt Unix-Zeit als u32 LE plus fünf Nullbytes")
    func setClockPayload() {
        #expect(Command.setClockPayload(unix: 0x6789_ABCD) == [0xCD, 0xAB, 0x89, 0x67, 0, 0, 0, 0, 0])
    }

    @Test("historyAckPayload stellt 0x01 vor die 8 Quittungsbytes")
    func historyAckPayload() throws {
        let ack: [UInt8] = [1, 2, 3, 4, 5, 6, 7, 8]
        #expect(try Command.historyAckPayload(ack) == [1, 1, 2, 3, 4, 5, 6, 7, 8])
        #expect(throws: ProtocolError.ackDataLength(4)) { try Command.historyAckPayload(Array(ack[0..<4])) }
    }

    @Test("HistoryEnd liest Zeit, Trim und die Quittungsbytes ab Offset 17")
    func historyEnd() throws {
        // payload: unix u32 | subsec u16 | unk u32 | trim u32 | weiteres u32 | Rest
        var payload = Bytes.le(1_765_000_000)
        payload += [123, 0]
        payload += Bytes.le(0xDEAD_BEEF)
        payload += Bytes.le(73_184)
        payload += Bytes.le(0x0102_0304)
        payload += [UInt8](repeating: 0, count: 24 - payload.count)
        let frame = try Frame(parsing: Frame.build(type: PacketType.metadata.rawValue, seq: 1, cmd: MetaType.historyEnd.rawValue, payload: payload))
        #expect(frame.metaType == .historyEnd)
        let end = try HistoryEnd(frame)
        #expect(end.unix == 1_765_000_000)
        #expect(end.trim == 73_184)
        #expect(end.ackData == Array(payload[10..<18]))
    }

    @Test("HistoryEnd lehnt andere Frames ab")
    func historyEndRejectsOtherFrames() throws {
        let start = try Frame(parsing: Frame.build(type: PacketType.metadata.rawValue, seq: 1, cmd: MetaType.historyStart.rawValue, payload: [UInt8](repeating: 0, count: 20)))
        #expect(throws: ProtocolError.notHistoryEnd) { try HistoryEnd(start) }
        let short = try Frame(parsing: Frame.build(type: PacketType.metadata.rawValue, seq: 1, cmd: MetaType.historyEnd.rawValue, payload: [0, 0]))
        #expect(throws: ProtocolError.frameTooShort) { try HistoryEnd(short) }
    }

    @Test("HistoricalHeader liest Zeit an Offset 11 und Puls an Offset 21")
    func historicalHeader() throws {
        var payload = [UInt8](repeating: 0, count: 93)
        payload.replaceSubrange(4..<8, with: Bytes.le(1_765_000_123))
        payload[14] = 58
        let frame = try Frame(parsing: Frame.build(type: PacketType.historicalData.rawValue, seq: 24, cmd: 0, payload: payload))
        #expect(HistoricalHeader(frame) == HistoricalHeader(unix: 1_765_000_123, heartRate: 58, version: 24))
    }

    @Test("Battery rechnet u16 / 10")
    func battery() throws {
        let frame = try Frame(parsing: Frame.build(type: PacketType.commandResponse.rawValue, seq: 1, cmd: 26, payload: [0x0A, 0x01, 0xF5, 0x00]))
        #expect(Battery.percent(from: frame) == 24.5)
        let implausible = try Frame(parsing: Frame.build(type: PacketType.commandResponse.rawValue, seq: 1, cmd: 26, payload: [0x0A, 0x01, 0xFF, 0xFF]))
        #expect(Battery.percent(from: implausible) == nil)
    }

    @Test("ClockPlausibility erkennt verlorene und künftige Uhrzeit")
    func clockPlausibility() {
        let now: Int64 = 1_765_000_000
        #expect(ClockPlausibility.judge(unix: now - 3600, now: now) == .ok)
        #expect(ClockPlausibility.judge(unix: 1_000_000, now: now) == .tooOld)
        #expect(ClockPlausibility.judge(unix: now + 86_400, now: now) == .inFuture)
    }
}

@Suite("Armband erkennen")
struct BandAdvertisementTests {
    @Test("Erkannt am Dienst, unabhängig von der Schreibweise")
    func byService() {
        #expect(BandAdvertisement.matches(name: nil, serviceUUIDs: [BandUUID.service.uppercased()]))
        #expect(BandAdvertisement.matches(name: "Irgendwas", serviceUUIDs: ["180F", BandUUID.service]))
    }

    @Test("Erkannt am Namen mit Seriennummer, wenn der Dienst fehlt")
    func byName() {
        // Invented serial numbers.
        #expect(BandAdvertisement.matches(name: "WHOOP 4C1234567", serviceUUIDs: []))
        #expect(BandAdvertisement.matches(name: "whoop 4c1234567", serviceUUIDs: []))
    }

    @Test("Fremde Geräte werden ignoriert, auch wenn ihr Name mit WHOOP beginnt")
    func others() {
        #expect(!BandAdvertisement.matches(name: "Kopfhörer", serviceUUIDs: ["180D"]))
        #expect(!BandAdvertisement.matches(name: nil, serviceUUIDs: []))
        for name in ["WHOOP", "whoop", "WHOOP ", "WHOOPX 4C1234567", "WHOOP 4C12345678", "WHOOP 4C123456",
                     "WHOOP 4C12345-7", "WHOOP 4C12345Ä7", "WHOOP  4C123456"] {
            #expect(!BandAdvertisement.matches(name: name, serviceUUIDs: []), "\(name)")
        }
    }
}
