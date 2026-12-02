import AppKit
import Combine
import Foundation
import Network
import FrameProtocol

public final class Receiver: ObservableObject {
    @Published public private(set) var image: NSImage?
    @Published public private(set) var status = "Ready — start the iPad app and the USB bridge."
    @Published public private(set) var connected = false
    @Published public private(set) var frameCount = 0
    @Published public private(set) var framesPerSecond = 0
    private let queue = DispatchQueue(label: "camera.receiver")
    private let port: UInt16
    private let onJPEG: ((Data) -> Void)?
    public init(port: UInt16 = CameraWire.port, onJPEG: ((Data) -> Void)? = nil) { self.port = port; self.onJPEG = onJPEG }
    private var wantsConnection = false
    private var connection: NWConnection?
    private var decoder = FrameDecoder()
    private var intervalStart = Date()
    private var intervalFrames = 0
    // Queue-owned identity prevents cancelled callbacks from touching a new connection.
    private var generation = UUID()

    public func connect() {
        queue.async { [self] in
            wantsConnection = true
            connection?.cancel()
            generation = UUID()
            let identity = generation
            decoder = FrameDecoder()
            intervalStart = Date()
            intervalFrames = 0
            DispatchQueue.main.async { self.frameCount = 0; self.framesPerSecond = 0; self.image = nil }
            let connection = NWConnection(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!, using: .tcp)
            self.connection = connection
            update("Connecting through USB bridge…", connected: false)
            connection.stateUpdateHandler = { [weak self] state in
                guard let self, self.generation == identity else { return }
                switch state {
                case .ready:
                    self.update("Connected — waiting for camera frames…", connected: true)
                    self.receive(connection, identity: identity)
                case .waiting(let error), .failed(let error):
                    self.fail("Connection unavailable: \(error.localizedDescription). Check the USB bridge and iPad app.")
                default: break
                }
            }
            connection.start(queue: queue)
        }
    }

    public func disconnect() {
        queue.async { [self] in
            wantsConnection = false
            generation = UUID()
            connection?.cancel()
            connection = nil
            update("Disconnected", connected: false)
        }
    }

    private func update(_ text: String, connected: Bool) {
        DispatchQueue.main.async { self.status = text; self.connected = connected }
    }

    private func fail(_ text: String) {
        generation = UUID()
        connection?.cancel()
        connection = nil
        update(text, connected: false)
        let retryID = generation
        queue.asyncAfter(deadline: .now() + 2) { [weak self] in
            guard let self, self.wantsConnection, self.generation == retryID else { return }
            self.connect()
        }
    }

    private func receive(_ connection: NWConnection, identity: UUID) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, complete, error in
            guard let self, self.generation == identity else { return }
            if let data, !data.isEmpty {
                do {
                    let frames = try self.decoder.append(data)
                    for frame in frames {
                        guard let image = NSImage(data: frame), image.isValid else {
                            self.fail("Received an invalid JPEG frame."); return
                        }
                        self.onJPEG?(frame)
                        self.intervalFrames += 1
                        let elapsed = Date().timeIntervalSince(self.intervalStart)
                        let rate: Int? = elapsed >= 1 ? Int((Double(self.intervalFrames) / elapsed).rounded()) : nil
                        if rate != nil { self.intervalFrames = 0; self.intervalStart = Date() }
                        DispatchQueue.main.async {
                            self.image = image
                            self.frameCount += 1
                            if let rate { self.framesPerSecond = rate }
                            self.status = "Streaming from iPad over USB"
                        }
                    }
                } catch {
                    self.fail("Invalid video stream: \(error). Reconnect to restart."); return
                }
            }
            if let error { self.fail("Stream stopped: \(error.localizedDescription)"); return }
            if complete { self.fail("iPad disconnected. Open the iPad app and reconnect."); return }
            self.receive(connection, identity: identity)
        }
    }
}
