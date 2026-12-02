import SwiftUI
import SystemExtensions

final class CameraInstallation: NSObject, ObservableObject, OSSystemExtensionRequestDelegate {
    @Published var status = "Install the camera, then select iPad USB Camera in Teams."
    private let identifier = "com.robotdad.ipad-usb-camera.extension"

    func install() {
        status = "Requesting camera activation…"
        let request = OSSystemExtensionRequest.activationRequest(forExtensionWithIdentifier: identifier, queue: .main)
        request.delegate = self
        OSSystemExtensionManager.shared.submitRequest(request)
    }
    func remove() {
        let request = OSSystemExtensionRequest.deactivationRequest(forExtensionWithIdentifier: identifier, queue: .main)
        request.delegate = self
        OSSystemExtensionManager.shared.submitRequest(request)
    }
    func requestNeedsUserApproval(_ request: OSSystemExtensionRequest) {
        status = "Approve iPad USB Camera in System Settings → General → Login Items & Extensions → Camera Extensions."
    }
    func request(_ request: OSSystemExtensionRequest, didFinishWithResult result: OSSystemExtensionRequest.Result) {
        status = result == .completed ? "Camera request completed. Reopen Teams if the camera list has not refreshed." : "Restart the Mac to finish this camera request."
    }
    func request(_ request: OSSystemExtensionRequest, didFailWithError error: Error) {
        status = "Camera activation failed: \(error.localizedDescription)"
    }
    func request(_ request: OSSystemExtensionRequest, actionForReplacingExtension existing: OSSystemExtensionProperties,
                 withExtension ext: OSSystemExtensionProperties) -> OSSystemExtensionRequest.ReplacementAction { .replace }
}

@main
struct CameraHostApp: App {
    @StateObject private var installation = CameraInstallation()
    var body: some Scene {
        WindowGroup("iPad USB Camera Setup") {
            VStack(alignment: .leading, spacing: 18) {
                Text("iPad USB Camera").font(.title.bold())
                Text("Use your iPad’s USB video in Teams and other camera apps.")
                HStack {
                    Button("Install Camera") { installation.install() }.buttonStyle(.borderedProminent)
                    Button("Remove Camera") { installation.remove() }
                }
                Text(installation.status).textSelection(.enabled)
                Divider()
                Text("1. Start the camera on the iPad and keep its app open.\n2. Keep the USB bridge running.\n3. Disconnect the separate Mac preview.\n4. In Teams, choose iPad USB Camera.")
                Text("The camera connects while a video app uses it. If the USB source stops, the camera outputs black instead of retaining an old image.")
                    .font(.callout).foregroundStyle(.secondary)
            }.padding(24).frame(width: 520)
        }
    }
}
