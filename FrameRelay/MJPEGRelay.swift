import AppKit
import Combine
import Foundation
import Network

/// Local-only OBS input. One pending frame per client; stale camera frames become black.
public final class MJPEGRelay: ObservableObject {
    @Published public private(set) var status = "Starting OBS bridge…"
    @Published public private(set) var boundPort: UInt16?
    private let queue = DispatchQueue(label: "camera.obs.relay")
    private let port: UInt16
    private var listener: NWListener?
    private var timer: DispatchSourceTimer?
    private var clients: [UUID: Client] = [:]
    private var totalFrames = 0
    private var latest: Data?
    private var lastFrame = Date.distantPast
    private let black: Data
    private final class Client {
        let connection: NWConnection
        var request = Data()
        var streaming = false
        var busy = false
        var sentAt = Date()
        init(_ connection: NWConnection) { self.connection = connection }
    }
    public init(port: UInt16 = 28766) {
        self.port = port
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1280, pixelsHigh: 720,
            bitsPerSample: 8, samplesPerPixel: 3, hasAlpha: false, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        memset(image.bitmapData!, 0, image.bytesPerRow * image.pixelsHigh)
        black = image.representation(using: .jpeg, properties: [:])!
    }
    public func publish(_ jpeg: Data) {
        queue.async { self.latest = jpeg; self.lastFrame = Date(); self.totalFrames += 1 }
    }
    public func start() {
        queue.async { [self] in
            guard self.listener == nil else { return }
            do {
                let parameters = NWParameters.tcp
                parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: self.port)!)
                let listener = try NWListener(using: parameters)
                self.listener = listener
                listener.stateUpdateHandler = { [weak self] state in
                    guard let self else { return }
                    switch state {
                    case .ready:
                        let port = listener.port?.rawValue
                        DispatchQueue.main.async { self.boundPort = port; self.status = "OBS bridge ready" }
                    case .failed(let error):
                        DispatchQueue.main.async { self.status = "OBS bridge unavailable: \(error.localizedDescription)" }
                    default: break
                    }
                }
                listener.newConnectionHandler = { [weak self] connection in self?.accept(connection) }
                listener.start(queue: self.queue)
                let timer = DispatchSource.makeTimerSource(queue: self.queue)
                timer.schedule(deadline: .now(), repeating: 1.0 / 30)
                timer.setEventHandler { [weak self] in self?.broadcast() }
                self.timer = timer
                timer.resume()
            } catch {
                DispatchQueue.main.async { self.status = "OBS bridge failed: \(error.localizedDescription)" }
            }
        }
    }
    public func stop() {
        queue.async {
            self.timer?.cancel(); self.timer = nil
            self.listener?.cancel(); self.listener = nil
            self.clients.values.forEach { $0.connection.cancel() }
            self.clients.removeAll()
            self.latest = nil
            DispatchQueue.main.async { self.boundPort = nil; self.status = "OBS bridge stopped" }
        }
    }
    private func accept(_ connection: NWConnection) {
        guard clients.count < 8 else { connection.cancel(); return }
        let id = UUID()
        let client = Client(connection)
        clients[id] = client
        connection.stateUpdateHandler = { [weak self] state in
            if case .failed = state { self?.remove(id) }
        }
        connection.start(queue: queue)
        receiveRequest(id)
        queue.asyncAfter(deadline: .now() + 5) { [weak self] in
            guard let self, let client = self.clients[id], !client.streaming else { return }
            self.remove(id)
        }
    }
    private func remove(_ id: UUID) {
        clients.removeValue(forKey: id)?.connection.cancel()
    }
    private func receiveRequest(_ id: UUID) {
        guard let client = clients[id] else { return }
        client.connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] data, _, complete, error in
            guard let self, self.clients[id] === client else { return }
            if let data { client.request.append(data) }
            guard client.request.count <= 16384 else { self.remove(id); return }
            if client.request.range(of: Data("\r\n\r\n".utf8)) != nil {
                let line = String(decoding: client.request, as: UTF8.self).components(separatedBy: "\r\n")[0]
                if line == "GET /stream.mjpeg HTTP/1.1" || line == "GET /stream.mjpeg HTTP/1.0" {
                    let header = "HTTP/1.1 200 OK\r\nContent-Type: multipart/x-mixed-replace; boundary=ipad-frame\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"
                    client.connection.send(content: Data(header.utf8), completion: .contentProcessed { error in
                        guard self.clients[id] === client else { return }
                        if error != nil { self.remove(id) } else { client.streaming = true }
                    })
                    self.watchDisconnect(id)
                } else if line == "GET /health HTTP/1.1" || line == "GET /health HTTP/1.0" {
                    let state: [String: Any] = ["cameraFresh": Date().timeIntervalSince(self.lastFrame) < 1,
                        "cameraFrames": self.totalFrames, "clients": self.clients.values.filter { $0.streaming }.count]
                    let json = try! JSONSerialization.data(withJSONObject: state)
                    self.respond(id, status: "200 OK", type: "application/json", body: String(decoding: json, as: UTF8.self))
                } else if line == "GET / HTTP/1.1" || line == "GET / HTTP/1.0" {
                    let html = "<!doctype html><html><head><meta name='color-scheme' content='dark'><style>html,body{margin:0;width:100%;height:100%;background:black;overflow:hidden}img{width:100%;height:100%;object-fit:contain}</style></head><body><img id='camera' src='/stream.mjpeg'><script>const image=document.getElementById('camera');image.onerror=()=>setTimeout(()=>{image.src='/stream.mjpeg'},1000);</script></body></html>"
                    self.respond(id, status: "200 OK", type: "text/html", body: html)
                } else { self.respond(id, status: "404 Not Found", type: "text/plain", body: "Not found") }
                return
            }
            if complete || error != nil { self.remove(id); return }
            self.receiveRequest(id)
        }
    }
    private func respond(_ id: UUID, status: String, type: String, body: String) {
        guard let client = clients[id] else { return }
        let response = "HTTP/1.1 \(status)\r\nContent-Type: \(type)\r\nContent-Length: \(body.utf8.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n\(body)"
        client.connection.send(content: Data(response.utf8), completion: .contentProcessed { [weak self] _ in self?.remove(id) })
    }
    private func watchDisconnect(_ id: UUID) {
        guard let client = clients[id] else { return }
        client.connection.receive(minimumIncompleteLength: 1, maximumLength: 1) { [weak self] _, _, complete, error in
            guard let self, self.clients[id] === client else { return }
            if complete || error != nil { self.remove(id) } else { self.watchDisconnect(id) }
        }
    }
    private func broadcast() {
        let jpeg = Date().timeIntervalSince(lastFrame) < 1 ? (latest ?? black) : black
        var packet = Data("--ipad-frame\r\nContent-Type: image/jpeg\r\nContent-Length: \(jpeg.count)\r\n\r\n".utf8)
        packet.append(jpeg); packet.append(Data("\r\n".utf8))
        for (id, client) in Array(clients) where client.streaming {
            if client.busy {
                if Date().timeIntervalSince(client.sentAt) > 5 { remove(id) }
                continue
            }
            client.busy = true; client.sentAt = Date()
            client.connection.send(content: packet, completion: .contentProcessed { [weak self] error in
                guard let self, self.clients[id] === client else { return }
                if error != nil { self.remove(id) } else { client.busy = false }
            })
        }
    }
}
