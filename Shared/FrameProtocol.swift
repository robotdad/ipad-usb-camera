import Foundation

/// Wire format: four magic bytes (IPJC), four big-endian length bytes, then one JPEG.
public enum CameraWire {
    public static let port: UInt16 = 28765
    public static let maxFrameBytes = 4 * 1024 * 1024
    public static let magic = Data([0x49, 0x50, 0x4a, 0x43])

    public static func packet(jpeg: Data) throws -> Data {
        guard !jpeg.isEmpty, jpeg.count <= maxFrameBytes else { throw FrameError.invalidLength }
        let length = UInt32(jpeg.count)
        var result = magic
        result.append(contentsOf: [UInt8((length >> 24) & 255), UInt8((length >> 16) & 255),
                                  UInt8((length >> 8) & 255), UInt8(length & 255)])
        result.append(jpeg)
        return result
    }
}

public enum FrameError: Error, Equatable {
    case invalidMagic
    case invalidLength
}

/// TCP can split a header or combine multiple frames in any receive operation.
public struct FrameDecoder {
    private var buffer = Data()
    public init() {}

    public mutating func append(_ chunk: Data) throws -> [Data] {
        buffer.append(chunk)
        var frames: [Data] = []
        while buffer.count >= 8 {
            guard buffer.prefix(4) == CameraWire.magic else { throw FrameError.invalidMagic }
            let length = buffer.dropFirst(4).prefix(4).reduce(0) { ($0 << 8) | Int($1) }
            guard length > 0, length <= CameraWire.maxFrameBytes else { throw FrameError.invalidLength }
            guard buffer.count >= 8 + length else { break }
            frames.append(Data(buffer.dropFirst(8).prefix(length)))
            buffer = Data(buffer.dropFirst(8 + length))
        }
        return frames
    }
}
