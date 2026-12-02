// Diagnostic only: enumerate attached USB devices without opening a camera stream.
// Print counts and errors only; never log identifiers or camera content.
import Foundation
import Darwin
// A loopback connection is a control for the network entitlement. It does not
// consume the iPad's single direct stream or request any JPEG frames.
let tcp = socket(AF_INET, SOCK_STREAM, 0)
var loopback = sockaddr_in()
loopback.sin_family = sa_family_t(AF_INET)
loopback.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
loopback.sin_port = UInt16(28766).bigEndian
loopback.sin_addr.s_addr = inet_addr("127.0.0.1")
let tcpResult = withUnsafePointer(to: &loopback) {
    $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
        connect(tcp, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
    }
}
let tcpError = tcpResult == 0 ? 0 : errno
close(tcp)
let descriptor = socket(AF_UNIX, SOCK_STREAM, 0)
var timeout = timeval(tv_sec: 3, tv_usec: 0)
setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO, &timeout, socklen_t(MemoryLayout<timeval>.size))
var address = sockaddr_un()
address.sun_family = sa_family_t(AF_UNIX)
let socketPath = "/var/run/usbmuxd"
withUnsafeMutableBytes(of: &address.sun_path) { target in
    target.copyBytes(from: Array(socketPath.utf8) + [0])
}
address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
let result = withUnsafePointer(to: &address) {
    $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(descriptor, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
}
let socketError = result == 0 ? 0 : errno
var report: [String: Any] = ["socket": socketPath, "connectSucceeded": result == 0, "containerHome": NSHomeDirectory().contains("/Library/Containers/"), "connectErrno": socketError, "loopbackConnectSucceeded": tcpResult == 0, "loopbackErrno": tcpError]
if result == 0 {
    let payload = try PropertyListSerialization.data(fromPropertyList: ["MessageType":"ListDevices", "ClientVersionString":"iPadUSBCameraSandboxProbe", "ProgName":"SandboxProbe", "kLibUSBMuxVersion":3], format:.xml, options:0)
    let header = [UInt32(payload.count + 16), 1, 8, 1]
    var packet = header.withUnsafeBytes { Data($0) }; packet.append(payload)
    let sent = packet.withUnsafeBytes { send(descriptor, $0.baseAddress, $0.count, 0) }
    var bytes = [UInt8](repeating:0,count:16)
    let received = recv(descriptor, &bytes, 16, MSG_WAITALL)
    if received == 16 {
        let length = Int(bytes[0]) | Int(bytes[1]) << 8 | Int(bytes[2]) << 16 | Int(bytes[3]) << 24
        if length >= 16 && length <= 1048576 {
            var body = [UInt8](repeating:0,count:length-16)
            if recv(descriptor, &body, body.count, MSG_WAITALL) == body.count,
               let plist = try? PropertyListSerialization.propertyList(from:Data(body), options:[],format:nil) as? [String:Any] {
                let devices = plist["DeviceList"] as? [[String:Any]] ?? []
                report["listDevicesReply"] = plist["DeviceList"] != nil
                report["usbDeviceCount"] = devices.filter { ($0["Properties"] as? [String:Any])?["ConnectionType"] as? String == "USB" }.count
            }
        }
    }
    report["requestSent"] = sent == packet.count
}
close(descriptor)
let json = try JSONSerialization.data(withJSONObject:report, options:[.prettyPrinted,.sortedKeys])
print(String(decoding:json,as:UTF8.self))
