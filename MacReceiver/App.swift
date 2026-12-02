import SwiftUI
import AppKit
import ReceiverCore
import FrameRelay

final class ReceiverAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        // SwiftPM builds are wrapped in an app bundle after linking. Set the
        // running Dock icon explicitly as well as declaring it in Info.plist.
        guard let url = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
              let icon = NSImage(contentsOf: url) else { return }
        NSApplication.shared.applicationIconImage = icon
    }
}

@main
struct ReceiverApp: App {
    @NSApplicationDelegateAdaptor(ReceiverAppDelegate.self) private var appDelegate
    @StateObject private var receiver: Receiver
    @StateObject private var relay: MJPEGRelay
    init() {
        let relay = MJPEGRelay()
        _relay = StateObject(wrappedValue: relay)
        _receiver = StateObject(wrappedValue: Receiver(onJPEG: { relay.publish($0) }))
        relay.start()
    }

    var body: some Scene {
        WindowGroup("iPad USB Camera") {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("iPad USB Camera").font(.title2.bold())
                    Spacer()
                    Text("USB · Local only").foregroundStyle(.secondary)
                }
                ZStack {
                    Color.black
                    if let image = receiver.image {
                        Image(nsImage: image).resizable().scaledToFit()
                    } else {
                        VStack(spacing: 10) {
                            Image(systemName: "ipad.landscape").font(.system(size: 48))
                            Text("Waiting for your iPad camera")
                        }.foregroundStyle(.white.opacity(0.7))
                    }
                }.frame(minHeight: 360).clipShape(RoundedRectangle(cornerRadius: 12))
                Text(receiver.status).font(.callout).textSelection(.enabled)
                HStack {
                    Button("Connect / Reconnect") { receiver.connect() }.keyboardShortcut("r")
                    Button("Disconnect") { receiver.disconnect() }
                    Spacer()
                    Text("\(receiver.framesPerSecond) fps · \(receiver.frameCount) frames").monospacedDigit().foregroundStyle(.secondary)
                }
                Text("\(relay.status) · Select OBS Virtual Camera in Teams")
                    .font(.caption).foregroundStyle(.secondary)
            }.padding(20).frame(minWidth: 680, minHeight: 500)
                .onAppear { receiver.connect() }
                .onDisappear { receiver.disconnect() }
        }
    }
}
