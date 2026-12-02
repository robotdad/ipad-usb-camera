import CoreImage
import CoreMedia
import CoreVideo
import Foundation

/// Fixed output matches the verified iPad capture format.
public final class PixelFrames {
    public static let width = 1280
    public static let height = 720
    public static let frameRate: Int32 = 30
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let colorSpace = CGColorSpaceCreateDeviceRGB()
    private let pool: CVPixelBufferPool
    public let format: CMVideoFormatDescription

    public init() throws {
        var pool: CVPixelBufferPool?
        let attributes: [String: Any] = [
            kCVPixelBufferWidthKey as String: Self.width,
            kCVPixelBufferHeightKey as String: Self.height,
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:]
        ]
        guard CVPixelBufferPoolCreate(nil, nil, attributes as CFDictionary, &pool) == kCVReturnSuccess,
              let pool else { throw PixelFrameError.allocation }
        self.pool = pool
        var format: CMVideoFormatDescription?
        guard CMVideoFormatDescriptionCreate(allocator: nil, codecType: kCVPixelFormatType_32BGRA,
            width: Int32(Self.width), height: Int32(Self.height), extensions: nil,
            formatDescriptionOut: &format) == noErr, let format else { throw PixelFrameError.allocation }
        self.format = format
    }

    private func allocate() throws -> CVPixelBuffer {
        var pixel: CVPixelBuffer?
        let limits = [kCVPixelBufferPoolAllocationThresholdKey as String: 8] as CFDictionary
        guard CVPixelBufferPoolCreatePixelBufferWithAuxAttributes(nil, pool, limits, &pixel) == kCVReturnSuccess,
              let pixel else { throw PixelFrameError.allocation }
        return pixel
    }

    public func decode(jpeg: Data) throws -> CVPixelBuffer {
        guard let image = CIImage(data: jpeg), image.extent.width == CGFloat(Self.width),
              image.extent.height == CGFloat(Self.height) else { throw PixelFrameError.invalidImage }
        let pixel = try allocate()
        context.render(image, to: pixel, bounds: image.extent, colorSpace: colorSpace)
        return pixel
    }

    public func black() throws -> CVPixelBuffer {
        let pixel = try allocate()
        let image = CIImage(color: .black).cropped(to: CGRect(x: 0, y: 0, width: Self.width, height: Self.height))
        context.render(image, to: pixel, bounds: image.extent, colorSpace: colorSpace)
        return pixel
    }

    public func sample(pixel: CVPixelBuffer, time: CMTime) throws -> CMSampleBuffer {
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: Self.frameRate),
            presentationTimeStamp: time, decodeTimeStamp: .invalid)
        var sample: CMSampleBuffer?
        guard CMSampleBufferCreateForImageBuffer(allocator: nil, imageBuffer: pixel, dataReady: true,
            makeDataReadyCallback: nil, refcon: nil, formatDescription: format, sampleTiming: &timing,
            sampleBufferOut: &sample) == noErr, let sample else { throw PixelFrameError.allocation }
        return sample
    }
}

public enum PixelFrameError: Error { case allocation, invalidImage }
