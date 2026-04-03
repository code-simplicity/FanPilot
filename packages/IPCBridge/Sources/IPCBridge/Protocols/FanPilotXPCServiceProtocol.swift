import Foundation

@objc public protocol FanPilotXPCServiceProtocol {
    func fetchCapabilities(_ reply: @escaping (Data?, NSString?) -> Void)
    func fetchSnapshot(_ reply: @escaping (Data?, NSString?) -> Void)
    func fetchBridgeHealth(_ reply: @escaping (Data?, NSString?) -> Void)
    func fetchControlAuditTrail(_ reply: @escaping (Data?, NSString?) -> Void)
    func fetchConfig(_ reply: @escaping (Data?, NSString?) -> Void)
    func updateConfig(_ payload: Data, reply: @escaping (NSString?) -> Void)
    func setControlMode(_ mode: NSString, reply: @escaping (NSString?) -> Void)
    func setManualCommand(_ payload: Data, reply: @escaping (NSString?) -> Void)
    func restoreSystemControl(_ reply: @escaping (NSString?) -> Void)
}

public enum FanPilotXPCInterface {
    public static func make() -> NSXPCInterface {
        NSXPCInterface(with: FanPilotXPCServiceProtocol.self)
    }
}
