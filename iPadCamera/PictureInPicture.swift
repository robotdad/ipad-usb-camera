import AVFoundation
import AVKit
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
    case square, wide
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var preferredSize: CGSize {
        switch self {
        case .square: return CGSize(width: 180, height: 180)
        case .wide: return CGSize(width: 240, height: 135)
        }
    }
}

final class CameraPiP: NSObject, ObservableObject, AVPictureInPictureControllerDelegate {
    @Published var tileShape: CameraTileShape {
        didSet {
            UserDefaults.standard.set(tileShape.rawValue, forKey: "floatingCameraTileShape")
            applyPreferredTileSize()
        }
    }
    private var preferredTileSize: CGSize { tileShape.preferredSize }
    @Published var possible = false
    @Published var active = false
    @Published var message = "Use the floating camera tile while using Sidecar."
    private var controller: AVPictureInPictureController?
    private var observation: NSKeyValueObservation?
    private var pipPreview: CameraPreviewView?
    private var callViewController: AVPictureInPictureVideoCallViewController?

    override init() {
        tileShape = UserDefaults.standard.string(forKey: "floatingCameraTileShape")
            .flatMap(CameraTileShape.init(rawValue:)) ?? .square
        super.init()
    }

    private func applyPreferredTileSize() {
        // AVKit treats this as a preference. iPadOS controls the final window
        // size and the user can resize it with a pinch gesture.
        callViewController?.preferredContentSize = preferredTileSize
    }

    func attach(source: UIView, session: AVCaptureSession) {
        guard AVPictureInPictureController.isPictureInPictureSupported(), controller == nil else { return }
        let call = AVPictureInPictureVideoCallViewController()
        call.preferredContentSize = preferredTileSize
        call.view.frame = CGRect(origin: .zero, size: preferredTileSize)
        let preview = CameraPreviewView()
        preview.attach(session)
        pipPreview = preview
        preview.translatesAutoresizingMaskIntoConstraints = false
        call.view.addSubview(preview)
        NSLayoutConstraint.activate([
            preview.leadingAnchor.constraint(equalTo: call.view.leadingAnchor),
            preview.trailingAnchor.constraint(equalTo: call.view.trailingAnchor),
            preview.topAnchor.constraint(equalTo: call.view.topAnchor),
            preview.bottomAnchor.constraint(equalTo: call.view.bottomAnchor)
        ])
        callViewController = call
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
