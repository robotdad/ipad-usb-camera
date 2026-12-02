import AVFoundation
import Combine
import CoreImage
import ImageIO
import Network
import UIKit

final class CameraStreamer: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    @Published var status = "Ready. Tap Start camera."
    @Published var running = false
    @Published var framesSent = 0
    let session = AVCaptureSession()
    @Published var multitaskingSupported = false
    private var observers: [NSObjectProtocol] = []
    private let captureQueue = DispatchQueue(label: "camera.capture")
    private let streamQueue = DispatchQueue(label: "camera.stream")
    private let context = CIContext(options: [.cacheIntermediates: false])
    private let colorSpace = CGColorSpaceCreateDeviceRGB()
    private var configured = false
    private var active = false // captureQueue only
    private var lastFrameTime = CMTime.invalid
    private var listener: NWListener? // streamQueue owns all networking state
    private var client: NWConnection?
    private var sending = false
    private var sent = 0
    private var streamID = UUID()

    override init() {
        super.init()
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: .AVCaptureSessionWasInterrupted, object: session, queue: .main) { [weak self] note in
            let reason = (note.userInfo?[AVCaptureSessionInterruptionReasonKey] as? NSNumber)?.intValue ?? 0
            self?.status = "Camera paused by iPadOS (\(reason)). Keep the floating camera tile visible, or return to this app."
        })
        observers.append(center.addObserver(forName: .AVCaptureSessionInterruptionEnded, object: session, queue: .main) { [weak self] _ in
            self?.status = "Camera resumed. USB streaming continues."
        })
    }
    deinit { observers.forEach { NotificationCenter.default.removeObserver($0) } }

    func start() {
        AVCaptureDevice.requestAccess(for: .video) { [weak self] allowed in
            guard let self else { return }
            guard allowed else {
                self.message("Camera access is off. Enable it for this app in Settings.", running: false)
                return
            }
            self.captureQueue.async { self.beginCapture() }
        }
    }

    private func beginCapture() {
        guard !active else { return }
        do {
            if !configured { try configure() }
            active = true
            lastFrameTime = .invalid
            session.startRunning()
            DispatchQueue.main.async { UIApplication.shared.isIdleTimerDisabled = true; self.framesSent = 0 }
            message("Camera ready. Waiting for the Mac USB connection…", running: true)
            streamQueue.async { self.startListener() }
        } catch {
            message("Could not start camera: \(error.localizedDescription)", running: false)
        }
    }

    private func configure() throws {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front) else {
            throw NSError(domain: "Camera", code: 1, userInfo: [NSLocalizedDescriptionKey: "Front camera not found."])
        }
        let input = try AVCaptureDeviceInput(device: device)
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.sessionPreset = .hd1280x720
        guard session.canAddInput(input) else { throw setupError("Cannot add camera input.") }
        session.addInput(input)
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
        output.setSampleBufferDelegate(self, queue: captureQueue)
        guard session.canAddOutput(output) else {
            session.removeInput(input)
            throw setupError("Cannot add video output.")
        }
        session.addOutput(output)
        if let connection = output.connection(with: .video) {
            if connection.isVideoOrientationSupported { connection.videoOrientation = .landscapeRight }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = true
            }
        }
        if session.isMultitaskingCameraAccessSupported {
            session.isMultitaskingCameraAccessEnabled = true
        }
        let multitasking = session.isMultitaskingCameraAccessSupported
        DispatchQueue.main.async { self.multitaskingSupported = multitasking }
        try device.lockForConfiguration()
        if device.activeFormat.videoSupportedFrameRateRanges.contains(where: { $0.minFrameRate <= 30 && $0.maxFrameRate >= 30 }) {
            device.activeVideoMinFrameDuration = CMTime(value: 1, timescale: 30)
            device.activeVideoMaxFrameDuration = CMTime(value: 1, timescale: 30)
        }
        device.unlockForConfiguration()
        configured = true
    }

    private func setupError(_ text: String) -> NSError {
        NSError(domain: "Camera", code: 2, userInfo: [NSLocalizedDescriptionKey: text])
    }

    private func startListener() {
        guard listener == nil else { return }
        do {
            let parameters = NWParameters.tcp
            // usbmux connects to the device's loopback port. No Wi-Fi listener is exposed.
            parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: CameraWire.port)!)
            let listener = try NWListener(using: parameters)
            self.listener = listener
            let identity = UUID()
            streamID = identity
            listener.stateUpdateHandler = { [weak self] state in
                guard let self, self.streamID == identity else { return }
                if case .failed(let error) = state {
                    self.stopWithError("USB listener failed: \(error.localizedDescription)")
                }
            }
            listener.newConnectionHandler = { [weak self] connection in
                guard let self, self.streamID == identity else { connection.cancel(); return }
                guard self.client == nil else { connection.cancel(); return }
                self.client = connection
                self.sending = false
                self.sent = 0
                connection.stateUpdateHandler = { [weak self, weak connection] state in
                    guard let self, let connection, self.client === connection else { return }
                    switch state {
                    case .ready:
                        self.message("Mac connected. Streaming over USB.", running: true)
                        self.watchForDisconnect(connection)
                    case .failed, .cancelled:
                        self.removeClient(connection)
                    default: break
                    }
                }
                connection.start(queue: self.streamQueue)
            }
            listener.start(queue: streamQueue)
        } catch { stopWithError("Cannot open USB stream: \(error.localizedDescription)") }
    }

    private func watchForDisconnect(_ connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1) { [weak self, weak connection] _, _, complete, error in
            guard let self, let connection, self.client === connection else { return }
            if complete || error != nil { self.removeClient(connection) }
            else { self.watchForDisconnect(connection) }
        }
    }

    private func removeClient(_ connection: NWConnection) {
        guard client === connection else { return }
        client = nil
        sending = false
        connection.cancel()
        message("Mac disconnected. Waiting for a new USB connection…", running: true)
    }

    private func stopWithError(_ text: String) {
        shutDown(message: text)
    }

    func stop() {
        shutDown(message: "Stopped. Tap Start camera to resume.")
    }

    private func shutDown(message: String) {
        captureQueue.async {
            self.active = false
            if self.session.isRunning { self.session.stopRunning() }
            self.streamQueue.async {
                self.streamID = UUID()
                let connection = self.client
                self.client = nil
                connection?.cancel()
                self.listener?.cancel()
                self.listener = nil
                self.sending = false
                // Publish the final state after pending networking callbacks have drained.
                DispatchQueue.main.async {
                    UIApplication.shared.isIdleTimerDisabled = false
                    self.status = message
                    self.running = false
                }
            }
        }
    }

    private func message(_ text: String, running: Bool) {
        DispatchQueue.main.async { self.status = text; self.running = running }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard active else { return }
        let time = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        guard !lastFrameTime.isValid || CMTimeGetSeconds(time - lastFrameTime) >= (1.0 / 30.0 - 0.003) else { return }
        lastFrameTime = time
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        // Reserve the send slot before encoding, so a slow Mac cannot accumulate frames.
        let destination: NWConnection? = streamQueue.sync {
            guard let client, case .ready = client.state, !sending else { return nil }
            sending = true
            return client
        }
        guard let destination else { return }
        let image = CIImage(cvPixelBuffer: pixelBuffer)
        let options: [CIImageRepresentationOption: Any] = [
            CIImageRepresentationOption(rawValue: kCGImageDestinationLossyCompressionQuality as String): 0.65
        ]
        guard let jpeg = context.jpegRepresentation(of: image, colorSpace: colorSpace, options: options),
              let packet = try? CameraWire.packet(jpeg: jpeg) else {
            streamQueue.async { if self.client === destination { self.sending = false } }
            return
        }
        streamQueue.async {
            guard self.client === destination else { return }
            destination.send(content: packet, completion: .contentProcessed { error in
                guard self.client === destination else { return }
                self.sending = false
                if error != nil { self.removeClient(destination); return }
                self.sent += 1
                let count = self.sent
                if count == 1 || count % 30 == 0 {
                    DispatchQueue.main.async { self.framesSent = count }
                }
            })
        }
    }
}
