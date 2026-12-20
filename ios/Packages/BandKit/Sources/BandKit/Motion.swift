import Foundation

/// Position of the band in one second: acceleration including gravity in g, as the band
/// sends it in historical records of version 24 (frame offsets 40, 44 and 48, float32 LE,
/// see docs/protokoll.md). Which axis points where is not confirmed yet.
public struct MotionSample: Equatable, Sendable {
    public let unix: UInt32
    public let x: Double
    public let y: Double
    public let z: Double

    public init(unix: UInt32, x: Double, y: Double, z: Double) {
        self.unix = unix
        self.x = x
        self.y = y
        self.z = z
    }

    public var date: Date { Date(timeIntervalSince1970: TimeInterval(unix)) }
}
