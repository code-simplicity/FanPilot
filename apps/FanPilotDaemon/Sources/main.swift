import Dispatch
import Foundation
#if canImport(IPCBridge)
import IPCBridge
#endif
#if canImport(SupportKit)
import SupportKit
#endif

let logger = FanPilotLogger(category: "daemon-main")
let service = FanPilotDaemonService()
let listener = NSXPCListener(machServiceName: IPCDefaults.machServiceName)

final class XPCDelegate: NSObject, NSXPCListenerDelegate {
    private let service: FanPilotDaemonService

    init(service: FanPilotDaemonService) {
        self.service = service
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection newConnection: NSXPCConnection) -> Bool {
        newConnection.exportedInterface = FanPilotXPCInterface.make()
        newConnection.exportedObject = service
        newConnection.resume()
        return true
    }
}

let delegate = XPCDelegate(service: service)
listener.delegate = delegate

signal(SIGTERM, SIG_IGN)
signal(SIGINT, SIG_IGN)

let terminationQueue = DispatchQueue(label: "com.combat.FanPilot.daemon.signal")
let termSource = DispatchSource.makeSignalSource(signal: SIGTERM, queue: terminationQueue)
let intSource = DispatchSource.makeSignalSource(signal: SIGINT, queue: terminationQueue)

func handleTerminationSignal(_ signalNumber: Int32) {
    logger.info("FanPilot daemon 收到终止信号 \(signalNumber)，准备恢复系统自动控扇。")
    service.prepareForTermination()
    exit(0)
}

termSource.setEventHandler {
    handleTerminationSignal(SIGTERM)
}
intSource.setEventHandler {
    handleTerminationSignal(SIGINT)
}
termSource.resume()
intSource.resume()

logger.info("FanPilot daemon 已启动，等待 XPC 请求。")
listener.resume()
RunLoop.main.run()
