import CoreMediaIO
import CoreVideo
import Foundation
import IOKit.audio
import Network
import os

final class CameraProvider: NSObject, CMIOExtensionProviderSource {
    private(set) var provider: CMIOExtensionProvider!
    private var camera: CameraDevice!
    init(queue: DispatchQueue) {
        super.init()
        provider = CMIOExtensionProvider(source: self, clientQueue: queue)
        camera = CameraDevice(queue: queue)
        do { try provider.addDevice(camera.device) }
        catch { fatalError("Cannot add camera: \(error)") }
    }
    var availableProperties: Set<CMIOExtensionProperty> { [.providerManufacturer] }
    func providerProperties(forProperties properties: Set<CMIOExtensionProperty>) throws -> CMIOExtensionProviderProperties {
        let result = CMIOExtensionProviderProperties(dictionary: [:])
        if properties.contains(.providerManufacturer) { result.manufacturer = "iPad USB Camera" }
        return result
    }
    func setProviderProperties(_ properties: CMIOExtensionProviderProperties) throws {}
    func connect(to client: CMIOExtensionClient) throws {}
    func disconnect(from client: CMIOExtensionClient) {}
}

final class CameraDevice: NSObject, CMIOExtensionDeviceSource {
    private(set) var device: CMIOExtensionDevice!
    private var source: CameraStream!
    private let queue: DispatchQueue
    private let pixels: PixelFrames
    private var clients = 0
    private var timer: DispatchSourceTimer?
    private var connection: NWConnection?
    private var decoder = FrameDecoder()
    private var latest: CVPixelBuffer?
    private var lastReceived = Date.distantPast
    private var generation = UUID()
    private let logger = Logger(subsystem: "com.robotdad.ipad-usb-camera.extension", category: "stream")

    init(queue: DispatchQueue) {
        self.queue = queue
        do { pixels = try PixelFrames() }
        catch { fatalError("Cannot configure pixel buffers: \(error)") }
        super.init()
        device = CMIOExtensionDevice(localizedName: "iPad USB Camera",
            deviceID: UUID(uuidString: "18A3131B-0176-4D39-B859-D7F2878E73F3")!, legacyDeviceID: nil, source: self)
        source = CameraStream(device: self, format: pixels.format)
        do { try device.addStream(source.stream) }
        catch { fatalError("Cannot add camera stream: \(error)") }
    }
    var availableProperties: Set<CMIOExtensionProperty> { [.deviceTransportType, .deviceModel] }
    func deviceProperties(forProperties properties: Set<CMIOExtensionProperty>) throws -> CMIOExtensionDeviceProperties {
        let result = CMIOExtensionDeviceProperties(dictionary: [:])
        if properties.contains(.deviceTransportType) { result.transportType = kIOAudioDeviceTransportTypeVirtual }
        if properties.contains(.deviceModel) { result.model = "iPad USB Camera 720p" }
        return result
    }
    func setDeviceProperties(_ properties: CMIOExtensionDeviceProperties) throws {}

    func start() {
        // All mutable state, including CMIO callbacks, is serialized on the provider queue.
        clients += 1
        guard clients == 1 else { return }
        let timer = DispatchSource.makeTimerSource(queue: queue)
        self.timer = timer
        timer.schedule(deadline: .now(), repeating: 1.0 / Double(PixelFrames.frameRate))
        timer.setEventHandler { [weak self] in self?.publish() }
        timer.resume()
        connect()
    }
    func stop() {
        clients = max(0, clients - 1)
        guard clients == 0 else { return }
        timer?.cancel(); timer = nil
        generation = UUID()
        connection?.cancel(); connection = nil
        latest = nil
    }
    private func connect() {
        guard clients > 0 else { return }
        generation = UUID()
        let identity = generation
        decoder = FrameDecoder()
        let connection = NWConnection(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: CameraWire.port)!, using: .tcp)
        self.connection = connection
        connection.stateUpdateHandler = { [weak self] state in
            guard let self, self.generation == identity else { return }
            switch state {
            case .ready: self.receive(connection, identity: identity)
            case .failed, .waiting: self.retry(identity: identity)
            default: break
            }
        }
        connection.start(queue: queue)
    }
    private func retry(identity: UUID) {
        guard generation == identity else { return }
        generation = UUID()
        let retryID = generation
        connection?.cancel(); connection = nil
        latest = nil
        queue.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, self.generation == retryID, self.clients > 0 else { return }
            self.connect()
        }
    }
    private func receive(_ connection: NWConnection, identity: UUID) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, complete, error in
            guard let self, self.generation == identity else { return }
            if let data {
                do {
                    for jpeg in try self.decoder.append(data) {
                        self.latest = try self.pixels.decode(jpeg: jpeg)
                        self.lastReceived = Date()
                    }
                } catch {
                    self.logger.error("Invalid camera frame: \(String(describing: error), privacy: .public)")
                    self.retry(identity: identity)
                    return
                }
            }
            if complete || error != nil { self.retry(identity: identity); return }
            self.receive(connection, identity: identity)
        }
    }
    private func publish() {
        do {
            let pixel: CVPixelBuffer
            if let latest, Date().timeIntervalSince(lastReceived) < 1 { pixel = latest }
            else { pixel = try pixels.black() }
            let time = CMClockGetTime(CMClockGetHostTimeClock())
            let sample = try pixels.sample(pixel: pixel, time: time)
            source.stream.send(sample, discontinuity: [], hostTimeInNanoseconds: UInt64(time.seconds * 1_000_000_000))
        } catch {
            logger.error("Dropped output frame: \(String(describing: error), privacy: .public)")
        }
    }
}

final class CameraStream: NSObject, CMIOExtensionStreamSource {
    private(set) var stream: CMIOExtensionStream!
    private unowned let camera: CameraDevice
    private let format: CMIOExtensionStreamFormat
    init(device: CameraDevice, format: CMVideoFormatDescription) {
        camera = device
        let duration = CMTime(value: 1, timescale: PixelFrames.frameRate)
        self.format = CMIOExtensionStreamFormat(formatDescription: format, maxFrameDuration: duration,
            minFrameDuration: duration, validFrameDurations: nil)
        super.init()
        stream = CMIOExtensionStream(localizedName: "iPad USB Camera Video",
            streamID: UUID(uuidString: "F67CA9DA-560C-4186-8F76-966CC12DE21B")!,
            direction: .source, clockType: .hostTime, source: self)
    }
    var formats: [CMIOExtensionStreamFormat] { [format] }
    var availableProperties: Set<CMIOExtensionProperty> { [.streamActiveFormatIndex, .streamFrameDuration] }
    func streamProperties(forProperties properties: Set<CMIOExtensionProperty>) throws -> CMIOExtensionStreamProperties {
        let result = CMIOExtensionStreamProperties(dictionary: [:])
        if properties.contains(.streamActiveFormatIndex) { result.activeFormatIndex = 0 }
        if properties.contains(.streamFrameDuration) { result.frameDuration = CMTime(value: 1, timescale: PixelFrames.frameRate) }
        return result
    }
    func setStreamProperties(_ properties: CMIOExtensionStreamProperties) throws {
        if let index = properties.activeFormatIndex, index != 0 { throw PixelFrameError.invalidImage }
    }
    func authorizedToStartStream(for client: CMIOExtensionClient) -> Bool { true }
    func startStream() throws { camera.start() }
    func stopStream() throws { camera.stop() }
}
