import Testing
@testable import BandKit

private func bigFrame(seq: UInt8, size: Int = 1920) -> [UInt8] {
    let payload = (0..<(size - 11)).map { UInt8(truncatingIfNeeded: $0 * 7 + Int(seq)) }
    return Frame.build(type: PacketType.historicalData.rawValue, seq: seq, cmd: 0, payload: payload)
}

private func fragments(_ bytes: [UInt8], size: Int = 244) -> [[UInt8]] {
    stride(from: 0, to: bytes.count, by: size).map { Array(bytes[$0..<min($0 + size, bytes.count)]) }
}

@Suite("Reassembler")
struct ReassemblerTests {
    @Test("setzt Fragmente zu 244 Byte wieder zu Frames zusammen")
    func reassemblesFragments() {
        var reassembler = Reassembler()
        let a = bigFrame(seq: 1)
        let b = bigFrame(seq: 2)
        var frames: [Frame] = []
        for part in fragments(a) + fragments(b) { frames += reassembler.push(part) }
        #expect(frames.map(\.bytes) == [a, b])
        #expect(reassembler.stats.droppedBytes == 0)
        #expect(reassembler.stats.frames == 2)
    }

    @Test("liest mehrere kleine Frames aus einer Notification")
    func severalFramesInOneNotification() {
        var reassembler = Reassembler()
        let a = Frame.build(type: PacketType.commandResponse.rawValue, seq: 1, cmd: 26, payload: [0x0A, 0x01, 0xF5, 0x00])
        let b = Frame.build(type: PacketType.event.rawValue, seq: 2, cmd: 9, payload: [1, 2, 3])
        let frames = reassembler.push(a + b)
        #expect(frames.count == 2)
        #expect(frames.last?.packetType == .event)
    }

    @Test("verwirft Müll vor dem Startbyte und findet wieder Anschluss")
    func skipsGarbage() {
        var reassembler = Reassembler()
        #expect(reassembler.push([1, 2, 3]).isEmpty)
        let frames = reassembler.push(Frame.build(type: PacketType.commandResponse.rawValue, seq: 1, cmd: 26, payload: [0]))
        #expect(frames.count == 1)
        #expect(reassembler.stats.droppedBytes == 3)
    }

    @Test("zählt Frames mit falscher CRC32 und arbeitet weiter")
    func countsCrcErrors() {
        var reassembler = Reassembler()
        var broken = Frame.build(type: PacketType.commandResponse.rawValue, seq: 1, cmd: 26, payload: [0, 0, 0, 0])
        broken[8] ^= 0xFF
        var frames = reassembler.push(broken)
        frames += reassembler.push(Frame.build(type: PacketType.commandResponse.rawValue, seq: 2, cmd: 26, payload: [0]))
        #expect(reassembler.stats.crcErrors == 1)
        #expect(frames.map(\.seq) == [2])
    }

    @Test("ein falscher Kopf mit zufällig gültiger CRC8 verschluckt keine echten Frames")
    func strayHeaderDoesNotSwallowFrames() {
        // Kopf, der 200 Bytes ankündigt und dessen CRC8 stimmt, ohne dass ein Frame folgt.
        let length: [UInt8] = [196, 0]
        let fakeHeader: [UInt8] = [0xAA] + length + [Checksum.crc8(length)]
        let a = Frame.build(type: PacketType.metadata.rawValue, seq: 1, cmd: MetaType.historyEnd.rawValue, payload: Array(repeating: 1, count: 24))
        let b = Frame.build(type: PacketType.commandResponse.rawValue, seq: 2, cmd: 26, payload: [0])
        let padding = [UInt8](repeating: 0, count: 200 - fakeHeader.count - a.count - b.count)
        var reassembler = Reassembler()
        let frames = reassembler.push(fakeHeader + a + b + padding)
        #expect(frames.map(\.bytes) == [a, b])
        #expect(reassembler.stats.crcErrors == 1)
    }

    @Test("reset verwirft einen angefangenen Frame")
    func resetDropsPartialFrame() {
        var reassembler = Reassembler()
        let frame = bigFrame(seq: 3)
        #expect(reassembler.push(frame[0..<100]).isEmpty)
        reassembler.reset()
        #expect(reassembler.stats.droppedBytes == 100)
        #expect(reassembler.push(frame).count == 1)
    }
}
