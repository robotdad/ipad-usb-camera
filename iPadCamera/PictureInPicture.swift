import AVFoundation
import AVKit
import Combine
import SwiftUI
import UIKit

final class CameraPreviewView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    func attach(_ session: AVCaptureSession) {
        preview.session = session
        preview.videoGravity = .resizeAspectFill
        orient()
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        orient()
    }
    func orient() {
        if let connection = preview.connection {
            if connection.isVideoOrientationSupported { connection.videoOrientation = .landscapeRight }
            if connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = true
            }
        }
    }
}

enum CameraTileShape: String, CaseIterable, Identifiable {
    case square, wide, strip
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var preferredSize: CGSize {
        switch self {
        case .strip: return CGSize(width: 300, height: 50)
        case .square: return CGSize(width: 180, height: 180)
        case .wide: return CGSize(width: 240, height: 135)
        }
    }
}

enum CameraTileContent: String, CaseIterable, Identifiable {
    case status, camera
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

final class CameraStatusView: UIView {
    private let icon = UIImageView()
    private let title = UILabel()
    private let detail = UILabel()
    private let count = UILabel()
    var stripLayout = false {
        didSet { setNeedsLayout() }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(red: 0.09, green: 0.10, blue: 0.12, alpha: 1)
        icon.contentMode = .scaleAspectFit
        icon.preferredSymbolConfiguration = .init(pointSize: 25, weight: .medium)
        title.font = .systemFont(ofSize: 15, weight: .semibold)
        detail.font = .systemFont(ofSize: 10)
        count.font = .monospacedDigitSystemFont(ofSize: 10, weight: .regular)
        for label in [title, detail, count] {
            label.textColor = .white
            label.textAlignment = .center
            label.numberOfLines = 2
            label.adjustsFontSizeToFitWidth = true
            label.minimumScaleFactor = 0.8
        }
        detail.textColor = .lightGray
        count.textColor = .lightGray
        clipsToBounds = true
        for view in [icon, title, detail, count] { addSubview(view) }
        update(running: false, interrupted: false, sessionRunning: false,
               status: "Start the camera", frames: 0)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        let compact = stripLayout || bounds.height < 110
        let width = max(0, bounds.width - 20)
        detail.isHidden = compact
        if compact {
            // Two short lines fit even if AVKit clamps the requested strip.
            icon.frame = CGRect(x: 10, y: (bounds.height - 20) / 2, width: 22, height: 20)
            let textX: CGFloat = 40
            let textWidth = max(0, bounds.width - textX - 10)
            title.textAlignment = .left
            count.textAlignment = .left
            title.font = .systemFont(ofSize: 13, weight: .semibold)
            count.font = .monospacedDigitSystemFont(ofSize: 9, weight: .regular)
            title.frame = CGRect(x: textX, y: (bounds.height - 32) / 2, width: textWidth, height: 18)
            count.frame = CGRect(x: textX, y: (bounds.height - 32) / 2 + 18, width: textWidth, height: 14)
        } else {
            let top = max(4, (bounds.height - 105) / 2)
            icon.frame = CGRect(x: (bounds.width - 30) / 2, y: top, width: 30, height: 27)
            title.textAlignment = .center
            count.textAlignment = .center
            title.font = .systemFont(ofSize: 15, weight: .semibold)
            count.font = .monospacedDigitSystemFont(ofSize: 10, weight: .regular)
            title.frame = CGRect(x: 10, y: top + 33, width: width, height: 18)
            detail.frame = CGRect(x: 10, y: top + 57, width: width, height: 28)
            count.frame = CGRect(x: 10, y: top + 91, width: width, height: 14)
        }
    }

    func update(running: Bool, interrupted: Bool, sessionRunning: Bool, status: String, frames: Int) {
        let capturing = running && sessionRunning && !interrupted
        title.text = interrupted ? "Camera paused" : capturing ? "Camera active" : running ? "Starting camera" : "Camera stopped"
        icon.image = UIImage(systemName: capturing ? "video.fill" : "video.slash.fill")
        icon.tintColor = capturing ? .systemGreen : interrupted ? .systemOrange : .lightGray
        detail.text = status
        count.text = "\(frames) frames sent · USB"
    }
}

final class CameraPiP: NSObject, ObservableObject, AVPictureInPictureControllerDelegate {
    @Published var tileShape: CameraTileShape {
        didSet {
            UserDefaults.standard.set(tileShape.rawValue, forKey: "floatingCameraTileShape")
            applyPreferredTileSize()
        }
    }
    @Published var tileContent: CameraTileContent {
        didSet {
            UserDefaults.standard.set(tileContent.rawValue, forKey: "floatingCameraTileContent")
            applyTileContent()
        }
    }
    private var preferredTileSize: CGSize { tileShape.preferredSize }
    @Published var possible = false
    @Published var active = false
    @Published var message = "Use the floating camera tile while using Sidecar."
    private var controller: AVPictureInPictureController?
    private var observation: NSKeyValueObservation?
    private var pipPreview: CameraPreviewView?
    private let statusView = CameraStatusView()
    private var captureSession: AVCaptureSession?
    private var telemetry: AnyCancellable?
    private var callViewController: AVPictureInPictureVideoCallViewController?

    override init() {
        tileContent = UserDefaults.standard.string(forKey: "floatingCameraTileContent")
            .flatMap(CameraTileContent.init(rawValue:)) ?? .status
        tileShape = UserDefaults.standard.string(forKey: "floatingCameraTileShape")
            .flatMap(CameraTileShape.init(rawValue:)) ?? .square
        super.init()
    }

    func observeCamera(_ camera: CameraStreamer) {
        guard telemetry == nil else { return }
        telemetry = Publishers.CombineLatest3(camera.$running, camera.$status, camera.$framesSent)
            .receive(on: DispatchQueue.main)
            .sink { [weak self, weak camera] running, status, frames in
                guard let self, let camera else { return }
                self.statusView.update(running: running, interrupted: camera.session.isInterrupted,
                    sessionRunning: camera.session.isRunning, status: status, frames: frames)
            }
    }

    private func applyTileContent() {
        guard let callViewController, let pipPreview else { return }
        pipPreview.removeFromSuperview()
        statusView.removeFromSuperview()
        let content: UIView
        if tileContent == .status {
            // This experiment uses no video layer in the floating content.
            // Capture and the full-screen inline preview remain independent.
            pipPreview.preview.session = nil
            content = statusView
        } else {
            if let captureSession { pipPreview.attach(captureSession) }
            content = pipPreview
        }
        content.translatesAutoresizingMaskIntoConstraints = false
        callViewController.view.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: callViewController.view.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: callViewController.view.trailingAnchor),
            content.topAnchor.constraint(equalTo: callViewController.view.topAnchor),
            content.bottomAnchor.constraint(equalTo: callViewController.view.bottomAnchor)
        ])
    }

    private func applyPreferredTileSize() {
        statusView.stripLayout = tileShape == .strip
        // AVKit treats this as a preference. iPadOS controls the final window
        // size and the user can resize it with a pinch gesture.
        callViewController?.preferredContentSize = preferredTileSize
    }

    func attach(source: UIView, session: AVCaptureSession) {
        guard AVPictureInPictureController.isPictureInPictureSupported(), controller == nil else { return }
        let call = AVPictureInPictureVideoCallViewController()
        call.preferredContentSize = preferredTileSize
        call.view.frame = CGRect(origin: .zero, size: preferredTileSize)
        captureSession = session
        pipPreview = CameraPreviewView()
        callViewController = call
        applyPreferredTileSize()
        applyTileContent()
        let content = AVPictureInPictureController.ContentSource(activeVideoCallSourceView: source, contentViewController: call)
        let pip = AVPictureInPictureController(contentSource: content)
        controller = pip
        pip.delegate = self
        pip.canStartPictureInPictureAutomaticallyFromInline = true
        observation = pip.observe(\.isPictureInPicturePossible, options: [.initial, .new]) { [weak self] pip, _ in
            DispatchQueue.main.async { self?.possible = pip.isPictureInPicturePossible }
        }
    }
    func setCameraRunning(_ running: Bool) {
        controller?.canStartPictureInPictureAutomaticallyFromInline = running
        if running {
            pipPreview?.orient()
            do {
                try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
                try AVAudioSession.sharedInstance().setActive(true)
            } catch { message = "Could not prepare floating camera: \(error.localizedDescription)" }
        } else {
            controller?.stopPictureInPicture()
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
    func start() {
        guard let controller, controller.isPictureInPicturePossible else {
            message = "Start the camera first, then try the floating camera button again."
            return
        }
        do {
            // Background media capability is for PiP; no microphone or silent audio is used.
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
        } catch { message = "Could not prepare floating camera: \(error.localizedDescription)"; return }
        controller.startPictureInPicture()
    }
    func stop() { controller?.stopPictureInPicture() }
    func pictureInPictureControllerWillStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        pipPreview?.orient()
        applyPreferredTileSize()
    }
    func pictureInPictureControllerDidStartPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        active = true
        message = "Floating camera active. Pinch inward to shrink it and move it to a corner. Keep the tile on-screen."
    }
    func pictureInPictureControllerDidStopPictureInPicture(_ pictureInPictureController: AVPictureInPictureController) {
        active = false
        message = "Floating camera stopped. Keep this app visible to continue capture."
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController, failedToStartPictureInPictureWithError error: Error) {
        message = "Floating camera could not start: \(error.localizedDescription)"
    }
    func pictureInPictureController(_ pictureInPictureController: AVPictureInPictureController,
        restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) {
        completionHandler(true)
    }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    let pip: CameraPiP
    func makeUIView(context: Context) -> CameraPreviewView {
        let view = CameraPreviewView()
        view.backgroundColor = .black
        view.attach(session)
        DispatchQueue.main.async { pip.attach(source: view, session: session) }
        return view
    }
    func updateUIView(_ uiView: CameraPreviewView, context: Context) { uiView.orient() }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: CameraPreviewView, context: Context) -> CGSize? {
        // UIView has no intrinsic preview size; reserve visible space even
        // inside a vertically scrolling SwiftUI view.
        let width = min(proposal.width ?? 640, 640)
        return CGSize(width: width, height: width * 9 / 16)
    }
}
