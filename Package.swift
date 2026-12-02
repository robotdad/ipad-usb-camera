// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "iPadUSBCamera",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "iPadCameraReceiver", targets: ["MacReceiver"])],
    targets: [
        .target(name: "FrameProtocol", path: "Shared"),
        .target(name: "CameraFrames", path: "CameraFrames"),
        .target(name: "FrameRelay", path: "FrameRelay"),
        .target(name: "ReceiverCore", dependencies: ["FrameProtocol"], path: "ReceiverCore"),
        .executableTarget(name: "MacReceiver", dependencies: ["ReceiverCore", "FrameRelay"], path: "MacReceiver"),
        .executableTarget(name: "CameraChecks", dependencies: ["FrameProtocol", "ReceiverCore", "CameraFrames", "FrameRelay"], path: "Checks")
    ]
)
