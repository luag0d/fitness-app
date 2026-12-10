public struct ReassemblerStats: Codable, Equatable, Sendable {
    public var frames = 0
    public var droppedBytes = 0
    public var crcErrors = 0

    public init() {}
}

/// Turns the notifications of one characteristic into frames. Large frames may
/// arrive in fragments; only the first one starts with 0xAA, and the length
/// header tells how many bytes belong to the frame.
public struct Reassembler: Sendable {
    /// Upper bound for a single frame. Anything far above means we locked onto garbage.
    public static let maxFrameSize = 8192

    public private(set) var stats = ReassemblerStats()
    private var buffer: [UInt8] = []

    public init() {}

    /// True when no partial frame is waiting for more bytes.
    public var isIdle: Bool { buffer.isEmpty }

    /// Adds a notification and returns every frame completed by it.
    public mutating func push(_ chunk: some Sequence<UInt8>) -> [Frame] {
        buffer.append(contentsOf: chunk)
        var frames: [Frame] = []
        while !buffer.isEmpty {
            if buffer[0] != Frame.startByte {
                skipToNextStart(from: 0)
                continue
            }
            if buffer.count < Frame.headerSize { break }
            guard let size = Frame.announcedSize(buffer), size <= Self.maxFrameSize else {
                skipToNextStart(from: 1)
                continue
            }
            if buffer.count < size { break }
            if let frame = try? Frame(parsing: Array(buffer[0..<size])) {
                buffer.removeFirst(size)
                stats.frames += 1
                frames.append(frame)
            } else {
                // A stray 0xAA can pass the CRC8 by chance and announce a wrong length.
                // Drop only the start byte and resync, so real frames in that span survive.
                stats.crcErrors += 1
                skipToNextStart(from: 1)
            }
        }
        return frames
    }

    /// Drops a partial frame, e.g. after a disconnect.
    public mutating func reset() {
        stats.droppedBytes += buffer.count
        buffer.removeAll()
    }

    /// Drops bytes until the next start byte at or after `from`.
    private mutating func skipToNextStart(from: Int) {
        let next = buffer[from...].firstIndex(of: Frame.startByte) ?? buffer.count
        stats.droppedBytes += next
        buffer.removeFirst(next)
    }
}
