// Streaming gzip via the system zlib, so large exports never sit in memory as a whole.

import CZlib
import Foundation

public struct GzipError: Error, CustomStringConvertible, Sendable {
    public let message: String
    public var description: String { "gzip: \(message)" }
}

/// Writes gzip-compressed data to a file, chunk by chunk.
final class GzipFileWriter {
    private var stream = z_stream()
    private let handle: FileHandle
    private var output = [UInt8](repeating: 0, count: 64 * 1024)
    private var pending: [UInt8] = []
    private var finished = false
    private(set) var compressedBytes = 0

    /// Creates or truncates the file at `url`.
    init(url: URL, level: Int32 = Z_DEFAULT_COMPRESSION) throws {
        guard FileManager.default.createFile(atPath: url.path, contents: nil) else {
            throw GzipError(message: "Datei lässt sich nicht anlegen: \(url.lastPathComponent)")
        }
        handle = try FileHandle(forWritingTo: url)
        // windowBits 15 + 16: gzip header and trailer instead of a raw zlib stream.
        let status = deflateInit2_(&stream, level, Z_DEFLATED, 15 + 16, 8, Z_DEFAULT_STRATEGY,
                                   zlibVersion(), Int32(MemoryLayout<z_stream>.size))
        guard status == Z_OK else {
            try? handle.close()
            throw GzipError(message: "deflateInit2 \(status)")
        }
    }

    deinit {
        deflateEnd(&stream)
        try? handle.close()
    }

    func write(_ bytes: [UInt8]) throws {
        pending += bytes
        if pending.count >= 256 * 1024 {
            try compress(pending, flush: Z_NO_FLUSH)
            pending.removeAll(keepingCapacity: true)
        }
    }

    /// Writes the rest and the gzip trailer. The writer is unusable afterwards.
    func finish() throws {
        guard !finished else { return }
        finished = true
        try compress(pending, flush: Z_FINISH)
        pending = []
        try handle.synchronize()
        try handle.close()
    }

    private func compress(_ input: [UInt8], flush: Int32) throws {
        try input.withUnsafeBufferPointer { source in
            stream.next_in = UnsafeMutablePointer(mutating: source.baseAddress)
            stream.avail_in = uInt(source.count)
            while true {
                let (status, produced) = output.withUnsafeMutableBufferPointer { target -> (Int32, Int) in
                    stream.next_out = target.baseAddress
                    stream.avail_out = uInt(target.count)
                    let status = deflate(&stream, flush)
                    return (status, target.count - Int(stream.avail_out))
                }
                guard status == Z_OK || status == Z_STREAM_END || status == Z_BUF_ERROR else {
                    throw GzipError(message: "deflate \(status)")
                }
                if produced > 0 {
                    try handle.write(contentsOf: output[0..<produced])
                    compressedBytes += produced
                }
                if flush == Z_FINISH {
                    if status == Z_STREAM_END { break }
                } else if stream.avail_out != 0 {
                    break
                }
            }
            stream.next_in = nil
        }
    }
}

public enum Gzip {
    /// Decompresses a gzip file in chunks and hands each chunk to `body`.
    /// Throws if the file is damaged or ends before the gzip trailer.
    public static func forEachChunk(of url: URL, _ body: ([UInt8]) throws -> Void) throws {
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        var stream = z_stream()
        // windowBits 15 + 32: detect gzip or zlib header automatically.
        var status = inflateInit2_(&stream, 15 + 32, zlibVersion(), Int32(MemoryLayout<z_stream>.size))
        guard status == Z_OK else { throw GzipError(message: "inflateInit2 \(status)") }
        defer { inflateEnd(&stream) }

        var output = [UInt8](repeating: 0, count: 64 * 1024)
        var ended = false
        while !ended, let data = try handle.read(upToCount: 64 * 1024), !data.isEmpty {
            let input = [UInt8](data)
            try input.withUnsafeBufferPointer { source in
                stream.next_in = UnsafeMutablePointer(mutating: source.baseAddress)
                stream.avail_in = uInt(source.count)
                repeat {
                    let produced = output.withUnsafeMutableBufferPointer { target -> Int in
                        stream.next_out = target.baseAddress
                        stream.avail_out = uInt(target.count)
                        status = inflate(&stream, Z_NO_FLUSH)
                        return target.count - Int(stream.avail_out)
                    }
                    guard status == Z_OK || status == Z_STREAM_END || status == Z_BUF_ERROR else {
                        throw GzipError(message: "Datei beschädigt (inflate \(status))")
                    }
                    if produced > 0 { try body(Array(output[0..<produced])) }
                    if status == Z_STREAM_END { ended = true }
                } while !ended && (stream.avail_in > 0 || stream.avail_out == 0)
                stream.next_in = nil
            }
        }
        guard ended else { throw GzipError(message: "Datei endet vor dem gzip-Abschluss") }
    }
}
