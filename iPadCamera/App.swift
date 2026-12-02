import SwiftUI

@main
struct IPadCameraApp: App {
    @StateObject private var camera = CameraStreamer()
    @StateObject private var pip = CameraPiP()
    var body: some Scene {
        WindowGroup {
            ScrollView {
                VStack(spacing: 16) {
                    Text("iPad USB Camera").font(.title.bold())
                    CameraPreview(session: camera.session, pip: pip)
                        .aspectRatio(16 / 9, contentMode: .fit).frame(maxWidth: 640)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    Text(camera.status).multilineTextAlignment(.center)
                    Text("720p · 30 fps target · \(camera.framesSent) frames sent").monospacedDigit()
                    HStack {
                        Button(camera.running ? "Stop camera" : "Start camera") {
                            if camera.running { pip.stop(); camera.stop() } else { camera.start() }
                        }.buttonStyle(.borderedProminent)
                        Button("Float camera for Sidecar") { pip.start() }
                            .buttonStyle(.bordered).disabled(!camera.running || !pip.possible)
                    }.controlSize(.large)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Floating tile content").font(.headline)
                        Picker("Floating tile content", selection: $pip.tileContent) {
                            ForEach(CameraTileContent.allCases) { content in
                                Text(content.title).tag(content)
                            }
                        }.pickerStyle(.segmented)
                        Text("Status shows camera activity without a self-view. Keep the floating tile visible.")
                            .font(.caption).foregroundStyle(.secondary)
                        Text("Floating tile shape").font(.headline)
                        Picker("Floating tile shape", selection: $pip.tileShape) {
                            ForEach(CameraTileShape.allCases) { shape in
                                Text(shape.title).tag(shape)
                            }
                        }.pickerStyle(.segmented)
                        Text("Square keeps the tile compact in both directions. Strip is thinner but wider. Pinch inward after changing shape; iPadOS can retain the previous size.")
                            .font(.caption).foregroundStyle(.secondary)
                    }.frame(maxWidth: 480)
                    Text("Pinch the floating tile outward to enlarge it, or inward to return to iPadOS’s smallest size. Drag it to a corner and keep it on-screen.")
                        .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                    Text(pip.message).font(.callout).multilineTextAlignment(.center)
                    if camera.running && !camera.multitaskingSupported {
                        Text("This device is not reporting camera multitasking support. Keep the camera app visible.")
                            .foregroundStyle(.orange).font(.callout)
                    }
                    Text("Start the camera, tap Float camera for Sidecar, then switch to Sidecar. Keep the floating tile visible; hiding it or locking the iPad can pause capture.")
                        .font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }.padding(24).frame(maxWidth: .infinity)
            }
            .onAppear { pip.observeCamera(camera) }
            .onChange(of: camera.running) { running in pip.setCameraRunning(running) }
        }
    }
}
