import SwiftUI

@main
struct IPadCameraApp: App {
    @StateObject private var camera = CameraStreamer()
    @Environment(\.scenePhase) private var scenePhase
    var body: some Scene {
        WindowGroup {
            VStack(spacing: 24) {
                Image(systemName: "video.fill").font(.system(size: 64)).foregroundStyle(.blue)
                Text("iPad USB Camera").font(.largeTitle.bold())
                Text(camera.status).multilineTextAlignment(.center)
                Text("\(camera.framesSent) frames sent").monospacedDigit()
                Button(camera.running ? "Stop camera" : "Start camera") {
                    if camera.running { camera.stop() } else { camera.start() }
                }.buttonStyle(.borderedProminent).controlSize(.large)
                Text("Connect this iPad to your Mac by USB.\nKeep this app open and the iPad unlocked.\nVideo stays on the USB connection.")
                    .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Text("Uses the front camera. Hold the iPad in landscape with its top edge on the left.")
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }.padding(32)
            .onChange(of: scenePhase) { phase in
                if phase != .active { camera.stop() }
            }
        }
    }
}
