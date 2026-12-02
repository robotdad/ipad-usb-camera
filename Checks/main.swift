import AppKit
import Foundation
import Network
import FrameProtocol
import ReceiverCore
import CameraFrames
import FrameRelay
import CoreMedia
import CoreVideo

struct CheckFailure: Error, CustomStringConvertible {
    let description: String
}
func check(_ condition: @autoclosure () -> Bool, _ message: String) throws {
    if !condition() { throw CheckFailure(description: message) }
}
func expectError(_ expected: FrameError, _ body: () throws -> Void) throws {
    do {
        try body()
    } catch let error as FrameError {
        try check(error == expected, "Expected \(expected), got \(error)")
        return
    }
    throw CheckFailure(description: "Expected \(expected), but no error was thrown")
}
func waitUntil(_ description: String, timeout: TimeInterval = 5, _ predicate: () -> Bool) throws {
    let deadline = Date().addingTimeInterval(timeout)
    while !predicate() && Date() < deadline {
        RunLoop.main.run(until: Date().addingTimeInterval(0.01))
    }
    try check(predicate(), "Timed out: \(description)")
}

func framingChecks() throws {
    let jpeg = Data([0xff, 0xd8, 1, 2, 3, 0xff, 0xd9])
    let packet = try CameraWire.packet(jpeg: jpeg)
    for split in 0...packet.count {
        var decoder = FrameDecoder()
        let first = try decoder.append(Data(packet.prefix(split)))
        let second = try decoder.append(Data(packet.dropFirst(split)))
        try check(first + second == [jpeg], "TCP split at \(split)")
    }
    let frames = [Data([1, 2]), Data([3]), Data([4, 5, 6])]
    let bytes = try frames.reduce(into: Data()) { $0.append(try CameraWire.packet(jpeg: $1)) }
    var decoder = FrameDecoder()
    let combined = try decoder.append(bytes)
    try check(combined == frames, "Coalesced frames")
    var fragmented = FrameDecoder()
    var decoded: [Data] = []
    for byte in bytes { decoded += try fragmented.append(Data([byte])) }
    try check(decoded == frames, "One-byte chunks")
    var badMagic = FrameDecoder()
    try expectError(.invalidMagic) { _ = try badMagic.append(Data(repeating: 0, count: 8)) }
    for length: UInt32 in [0, UInt32(CameraWire.maxFrameBytes + 1), UInt32.max] {
        var decoder = FrameDecoder()
        var header = CameraWire.magic
        header.append(contentsOf: [UInt8((length >> 24) & 255), UInt8((length >> 16) & 255), UInt8((length >> 8) & 255), UInt8(length & 255)])
        try expectError(.invalidLength) { _ = try decoder.append(header) }
    }
    try expectError(.invalidLength) { _ = try CameraWire.packet(jpeg: Data()) }
    try expectError(.invalidLength) { _ = try CameraWire.packet(jpeg: Data(repeating: 0, count: CameraWire.maxFrameBytes + 1)) }
    print("PASS: TCP fragmentation, coalescing, and invalid-header/length checks")
}

func receiverChecks() throws {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 32, pixelsHigh: 24,
                                  bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false,
                                  isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    memset(bitmap.bitmapData!, 180, bitmap.bytesPerRow * bitmap.pixelsHigh)
    let jpeg = bitmap.representation(using: .jpeg, properties: [:])!
    let packet = try CameraWire.packet(jpeg: jpeg)
    let parameters = NWParameters.tcp
    parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
    let server = try NWListener(using: parameters)
    var peers: [NWConnection] = [] // all callbacks run on main for this test
    var serverError: NWError?
    server.stateUpdateHandler = { if case .failed(let error) = $0 { serverError = error } }
    server.newConnectionHandler = { peer in
        peers.append(peer)
        peer.stateUpdateHandler = { state in
            guard case .ready = state else { return }
            peer.send(content: Data(packet.prefix(3)), completion: .contentProcessed { _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    var remainder = Data(packet.dropFirst(3))
                    remainder.append(packet)
                    peer.send(content: remainder, completion: .contentProcessed { _ in })
                }
            })
        }
        peer.start(queue: .main)
    }
    server.start(queue: .main)
    defer { peers.forEach { $0.cancel() }; server.cancel() }
    try waitUntil("test server ready") { server.state == .ready || serverError != nil }
    if let serverError { throw serverError }
    print("Test server port: \(server.port!.rawValue)")
    let receiver = Receiver(port: server.port!.rawValue)
    defer { receiver.disconnect() }
    receiver.connect()
    do {
        try waitUntil("two real JPEG frames decoded by the Mac receiver") { receiver.frameCount == 2 }
    } catch {
        print("Diagnostic: status=\(receiver.status), frames=\(receiver.frameCount), peers=\(peers.count), server=\(server.state)")
        throw error
    }
    try check(receiver.connected, "Receiver connected")
    try check(receiver.image?.isValid == true, "JPEG decoded into a valid preview image")
    peers.last?.cancel()
    try waitUntil("disconnect detected") { !receiver.connected }
    receiver.connect()
    try waitUntil("reconnect and new frames") { peers.count == 2 && receiver.frameCount == 2 && receiver.connected }
    receiver.disconnect()
    try waitUntil("manual disconnect") { !receiver.connected }
    print("PASS: Mac receiver decoded JPEGs over loopback, detected disconnect, and reconnected")
}

func cameraPixelChecks() throws {
    let pixels = try PixelFrames()
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: PixelFrames.width, pixelsHigh: PixelFrames.height,
                                  bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false,
                                  isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    memset(bitmap.bitmapData!, 180, bitmap.bytesPerRow * bitmap.pixelsHigh)
    let jpeg = bitmap.representation(using: .jpeg, properties: [:])!
    let frame = try pixels.decode(jpeg: jpeg)
    try check(CVPixelBufferGetWidth(frame) == 1280 && CVPixelBufferGetHeight(frame) == 720, "Camera pixel geometry")
    try check(CVPixelBufferGetPixelFormatType(frame) == kCVPixelFormatType_32BGRA, "Camera pixel format")
    CVPixelBufferLockBaseAddress(frame, .readOnly)
    let value = CVPixelBufferGetBaseAddress(frame)!.load(as: UInt8.self)
    CVPixelBufferUnlockBaseAddress(frame, .readOnly)
    try check(value > 100, "JPEG was rendered into the output buffer")
    let time = CMTime(value: 42, timescale: 15)
    let sample = try pixels.sample(pixel: frame, time: time)
    try check(CMSampleBufferGetPresentationTimeStamp(sample) == time, "Sample presentation time")
    try check(CMSampleBufferGetDuration(sample) == CMTime(value: 1, timescale: PixelFrames.frameRate), "Sample frame duration")
    try check(CMSampleBufferDataIsReady(sample), "Camera sample ready")
    let black = try pixels.black()
    CVPixelBufferLockBaseAddress(black, .readOnly)
    let blackValue = CVPixelBufferGetBaseAddress(black)!.load(as: UInt32.self)
    CVPixelBufferUnlockBaseAddress(black, .readOnly)
    try check(blackValue & 0x00ffffff == 0, "Disconnected camera outputs black")
    do {
        _ = try pixels.decode(jpeg: Data([1, 2, 3]))
        throw CheckFailure(description: "Invalid JPEG accepted")
    } catch PixelFrameError.invalidImage {}
    print("PASS: Virtual-camera JPEG decoding, BGRA buffers, sample timing, and disconnected black frame")
}

func relayChecks() throws {
    let relay = MJPEGRelay(port: 0)
    relay.start()
    defer { relay.stop() }
    try waitUntil("local OBS relay ready") { relay.boundPort != nil }
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1280, pixelsHigh: 720,
        bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    memset(bitmap.bitmapData!, 180, bitmap.bytesPerRow * bitmap.pixelsHigh)
    let jpeg = bitmap.representation(using: .jpeg, properties: [:])!
    relay.publish(jpeg)
    let connection = NWConnection(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: relay.boundPort!)!, using: .tcp)
    defer { connection.cancel() }
    var bytes = Data()
    var receivedGray = false
    var receivedBlack = false
    var validHeader = false
    var failure: Error?
    func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { data, _, complete, error in
            if let data { bytes.append(data) }
            if !validHeader, let end = bytes.range(of: Data("\r\n\r\n".utf8)) {
                let header = String(decoding: bytes[..<end.lowerBound], as: UTF8.self)
                validHeader = header.contains("multipart/x-mixed-replace; boundary=ipad-frame")
                bytes = Data(bytes[end.upperBound...])
            }
            while let start = bytes.range(of: Data([0xff, 0xd8])),
                  let end = bytes.range(of: Data([0xff, 0xd9]), in: start.upperBound..<bytes.endIndex) {
                let frame = Data(bytes[start.lowerBound..<end.upperBound])
                bytes = Data(bytes[end.upperBound...])
                if frame == jpeg { receivedGray = true }
                else if receivedGray, let image = NSBitmapImageRep(data: frame) {
                    let color = image.colorAt(x: 0, y: 0)?.usingColorSpace(.deviceRGB)
                    if let color, color.redComponent < 0.02 && color.greenComponent < 0.02 && color.blueComponent < 0.02 { receivedBlack = true }
                }
            }
            if let error { failure = error }
            else if !complete { receive() }
        }
    }
    connection.stateUpdateHandler = { state in
        if case .ready = state {
            connection.send(content: Data("GET /stream.mjpeg HTTP/1.1\r\nHost: localhost\r\n\r\n".utf8), completion: .contentProcessed { error in failure = error })
            receive()
        }
        if case .failed(let error) = state { failure = error }
    }
    connection.start(queue: .main)
    try waitUntil("OBS received the original JPEG over HTTP") { receivedGray || failure != nil }
    if let failure { throw failure }
    try check(validHeader, "OBS multipart HTTP response")
    try waitUntil("stale OBS source becomes black", timeout: 3) { receivedBlack || failure != nil }
    if let failure { throw failure }
    print("PASS: Local OBS relay streams camera JPEGs and replaces stale video with black")
}

func liveStreamCheck() throws {
    let receiver = Receiver()
    defer { receiver.disconnect() }
    receiver.connect()
    do {
        var lastAttempt = Date()
        try waitUntil("first iPad camera frame", timeout: 45) {
            if receiver.frameCount > 0 { return true }
            if !receiver.connected && Date().timeIntervalSince(lastAttempt) >= 2 {
                lastAttempt = Date()
                receiver.connect()
            }
            return false
        }
        let startCount = receiver.frameCount
        let started = Date()
        try waitUntil("sustained iPad video", timeout: 15) { receiver.frameCount >= startCount + 60 }
        try check(receiver.connected, "USB stream remains connected")
        guard let image = receiver.image, image.isValid else {
            throw CheckFailure(description: "No valid decoded camera image")
        }
        let elapsed = Date().timeIntervalSince(started)
        let fps = Double(receiver.frameCount - startCount) / elapsed
        print(String(format: "PASS: Physical iPad stream — %d decoded frames, %.1f fps, %.0f×%.0f pixels", receiver.frameCount, fps, image.size.width, image.size.height))
        print("Frames received through the USB bridge and decoded by the production Mac receiver. No camera images saved.")
    } catch {
        print("Stream status: \(receiver.status), frames: \(receiver.frameCount)")
        throw error
    }
}

do {
    if CommandLine.arguments.contains("--live") {
        try liveStreamCheck()
    } else {
        try framingChecks()
        try receiverChecks()
        try cameraPixelChecks()
        try relayChecks()
        print("All checks passed. These use synthetic images; physical iPad/USB verification is still required.")
    }
} catch {
    fputs("FAIL: \(error)\n", stderr)
    exit(1)
}
