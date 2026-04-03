import Foundation
#if canImport(CoreKit)
import CoreKit
#endif

public final class FanPilotServiceClient: FanPilotServiceGateway, @unchecked Sendable {
    private let connection: NSXPCConnection

    public init(machServiceName: String = IPCDefaults.machServiceName) {
        self.connection = NSXPCConnection(machServiceName: machServiceName, options: .privileged)
        self.connection.remoteObjectInterface = FanPilotXPCInterface.make()
        self.connection.resume()
    }

    deinit {
        connection.invalidate()
    }

    public func fetchCapabilities() async throws -> CapabilityState {
        let data = try await request { service, reply in
            service.fetchCapabilities(reply)
        }
        return try WireCoder.decode(CapabilityState.self, from: data)
    }

    public func fetchSnapshot() async throws -> ThermalSnapshot {
        let data = try await request { service, reply in
            service.fetchSnapshot(reply)
        }
        return try WireCoder.decode(ThermalSnapshot.self, from: data)
    }

    public func fetchBridgeHealth() async throws -> BridgeHealthSnapshot {
        let data = try await request { service, reply in
            service.fetchBridgeHealth(reply)
        }
        return try WireCoder.decode(BridgeHealthSnapshot.self, from: data)
    }

    public func fetchControlAuditTrail() async throws -> [ControlAuditEntry] {
        let data = try await request { service, reply in
            service.fetchControlAuditTrail(reply)
        }
        return try WireCoder.decode([ControlAuditEntry].self, from: data)
    }

    public func fetchConfig() async throws -> AppConfig {
        let data = try await request { service, reply in
            service.fetchConfig(reply)
        }
        return try WireCoder.decode(AppConfig.self, from: data)
    }

    public func updateConfig(_ config: AppConfig) async throws {
        let data = try WireCoder.encode(config)
        try await command { service, reply in
            service.updateConfig(data, reply: reply)
        }
    }

    public func setControlMode(_ mode: ControlMode) async throws {
        try await command { service, reply in
            service.setControlMode(mode.rawValue as NSString, reply: reply)
        }
    }

    public func setManualCommand(_ target: ManualFanTarget) async throws {
        let data = try WireCoder.encode(target)
        try await command { service, reply in
            service.setManualCommand(data, reply: reply)
        }
    }

    public func restoreSystemControl() async throws {
        try await command { service, reply in
            service.restoreSystemControl(reply)
        }
    }

    private func proxy(
        onError: @escaping @Sendable (Error) -> Void
    ) throws -> FanPilotXPCServiceProtocol {
        guard let proxy = connection.remoteObjectProxyWithErrorHandler({ error in
            onError(error)
        }) as? FanPilotXPCServiceProtocol else {
            throw BridgeError.remoteFailure("无法建立 XPC 连接。")
        }

        return proxy
    }

    private func request(
        _ body: @escaping (FanPilotXPCServiceProtocol, @escaping (Data?, NSString?) -> Void) -> Void
    ) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            let continuationBox = ContinuationBox(continuation)

            do {
                let service = try proxy { error in
                    continuationBox.resume(
                        with: .failure(BridgeError.remoteFailure(error.localizedDescription))
                    )
                }

                body(service) { data, error in
                    if let error {
                        continuationBox.resume(
                            with: .failure(BridgeError.remoteFailure(error as String))
                        )
                    } else if let data {
                        continuationBox.resume(with: .success(data))
                    } else {
                        continuationBox.resume(with: .failure(BridgeError.invalidPayload))
                    }
                }
            } catch {
                continuationBox.resume(with: .failure(error))
            }
        }
    }

    private func command(
        _ body: @escaping (FanPilotXPCServiceProtocol, @escaping (NSString?) -> Void) -> Void
    ) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            let continuationBox = ContinuationBox(continuation)

            do {
                let service = try proxy { error in
                    continuationBox.resume(
                        with: .failure(BridgeError.remoteFailure(error.localizedDescription))
                    )
                }

                body(service) { error in
                    if let error {
                        continuationBox.resume(
                            with: .failure(BridgeError.remoteFailure(error as String))
                        )
                    } else {
                        continuationBox.resume(with: .success(()))
                    }
                }
            } catch {
                continuationBox.resume(with: .failure(error))
            }
        }
    }
}

private final class ContinuationBox<Success: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Success, Error>?

    init(_ continuation: CheckedContinuation<Success, Error>) {
        self.continuation = continuation
    }

    func resume(with result: Result<Success, Error>) {
        lock.lock()
        let continuation = self.continuation
        self.continuation = nil
        lock.unlock()

        guard let continuation else { return }

        switch result {
        case let .success(value):
            continuation.resume(returning: value)
        case let .failure(error):
            continuation.resume(throwing: error)
        }
    }
}
