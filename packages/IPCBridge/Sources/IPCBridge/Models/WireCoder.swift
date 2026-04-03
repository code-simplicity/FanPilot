import Foundation
#if canImport(CoreKit)
import CoreKit
#endif

public enum IPCDefaults {
    public static let machServiceName = "com.combat.FanPilot.daemon"
}

public enum BridgeError: Error, LocalizedError {
    case remoteFailure(String)
    case invalidPayload

    public var errorDescription: String? {
        switch self {
        case let .remoteFailure(message):
            message
        case .invalidPayload:
            "收到无法解码的 XPC 数据。"
        }
    }
}

public enum WireCoder {
    private static let encoder = JSONEncoder()
    private static let decoder = JSONDecoder()

    public static func encode<T: Encodable>(_ value: T) throws -> Data {
        try encoder.encode(value)
    }

    public static func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        try decoder.decode(type, from: data)
    }
}

public protocol FanPilotServiceGateway: Sendable {
    func fetchCapabilities() async throws -> CapabilityState
    func fetchSnapshot() async throws -> ThermalSnapshot
    func fetchBridgeHealth() async throws -> BridgeHealthSnapshot
    func fetchControlAuditTrail() async throws -> [ControlAuditEntry]
    func fetchConfig() async throws -> AppConfig
    func updateConfig(_ config: AppConfig) async throws
    func setControlMode(_ mode: ControlMode) async throws
    func setManualCommand(_ target: ManualFanTarget) async throws
    func restoreSystemControl() async throws
}
