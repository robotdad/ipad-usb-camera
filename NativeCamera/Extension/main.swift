import CoreMediaIO
import Foundation

let serviceQueue = DispatchQueue(label: "ipad.camera.extension")
let cameraProvider = CameraProvider(queue: serviceQueue)
CMIOExtensionProvider.startService(provider: cameraProvider.provider)
CFRunLoopRun()
