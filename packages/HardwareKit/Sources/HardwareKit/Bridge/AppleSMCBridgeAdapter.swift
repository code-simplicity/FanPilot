import Foundation
import IOKit
#if canImport(AppleSMCBridgeC)
import AppleSMCBridgeC
#endif
#if canImport(CoreKit)
import CoreKit
#endif
#if canImport(SupportKit)
import SupportKit
#endif

public enum AppleSMCBridgeError: LocalizedError {
    case unsupportedModel(String)
    case keyReadFailed(String, Int32)
    case keyWriteFailed(String, Int32)
    case invalidModeValue(String, UInt32)
    case permissionDenied(String, Int32)

    public var errorDescription: String? {
        let presentation = FanPilotPresentation()

        switch self {
        case let .unsupportedModel(modelIdentifier):
            return presentation.text("error.unsupported_model", replacements: ["model": modelIdentifier])
        case let .keyReadFailed(key, code):
            return presentation.text(
                "error.smc_key_read_failed",
                replacements: ["key": key, "detail": AppleSMCBridgeAdapter.describe(code: code)]
            )
        case let .keyWriteFailed(key, code):
            return presentation.text(
                "error.smc_key_write_failed",
                replacements: ["key": key, "detail": AppleSMCBridgeAdapter.describe(code: code)]
            )
        case let .invalidModeValue(key, value):
            return presentation.text(
                "error.invalid_mode_value",
                replacements: ["key": key, "value": String(value)]
            )
        case let .permissionDenied(key, code):
            return presentation.text(
                "error.permission_denied",
                replacements: ["key": key, "detail": AppleSMCBridgeAdapter.describe(code: code)]
            )
        }
    }
}

public final class AppleSMCBridgeAdapter: @unchecked Sendable, NativeFanBridge, NativeSensorBridge {
    private static let notPrivilegedCode = Int32(bitPattern: 0xe00002c1)
    private static let notFoundCode = Int32(bitPattern: UInt32(kIOReturnNotFound))

    private let profile: HardwareProfile
    private let updatedAtProvider: () -> Date
    private let lock = NSLock()
    private var lastErrorMessage: String?

    public init(
        profile: HardwareProfile = .current,
        updatedAtProvider: @escaping () -> Date = { .now }
    ) {
        self.profile = profile
        self.updatedAtProvider = updatedAtProvider
    }

    public func readFans() throws -> [NativeFanSnapshot] {
        try ensureSupported()

        return try profile.fanKeySets.map { fan in
            let currentRPM = try Int(readFloat(for: fan.currentRPMKey).rounded())
            let minimumRPM = try Int(readFloat(for: fan.minimumRPMKey).rounded())
            let maximumRPM = try Int(readFloat(for: fan.maximumRPMKey).rounded())
            let targetRPM = try Int(readFloat(for: fan.targetRPMKey).rounded())
            let modeValue = try readUInt8(for: fan.modeKey)
            let stateCode = Int(try readUInt8(for: fan.stateKey))

            guard let mode = NativeFanMode(rawValue: Int(modeValue)) else {
                throw AppleSMCBridgeError.invalidModeValue(fan.modeKey, UInt32(modeValue))
            }

            return NativeFanSnapshot(
                fanID: fan.id,
                currentRPM: currentRPM,
                minimumRPM: minimumRPM,
                maximumRPM: maximumRPM,
                targetRPM: targetRPM,
                mode: mode,
                stateCode: stateCode
            )
        }
    }

    public func setFanMode(_ mode: NativeFanMode, for fanID: String) throws {
        try ensureWritable()
        let fan = try fanKeys(for: fanID)
        let result = FPAppleSMCWriteUInt8(fan.modeKey, UInt8(mode.rawValue))
        try handleWriteResult(result, key: fan.modeKey)
    }

    public func setTargetRPM(_ rpm: Int, for fanID: String) throws {
        try ensureWritable()
        let fan = try fanKeys(for: fanID)
        let snapshot = try readFans()

        guard let current = snapshot.first(where: { $0.fanID == fanID }) else {
            throw AppleSMCBridgeError.keyReadFailed(fan.targetRPMKey, Self.notFoundCode)
        }

        let clamped = max(current.minimumRPM, min(current.maximumRPM, rpm))
        let result = FPAppleSMCWriteFloat(fan.targetRPMKey, Float(clamped))
        try handleWriteResult(result, key: fan.targetRPMKey)
    }

    public func restoreAutomaticControl() throws {
        try ensureSupported()

        var lastError: Error?
        for fan in profile.fanKeySets {
            do {
                try setFanMode(.automatic, for: fan.id)
            } catch {
                lastError = error
            }
        }

        if let lastError {
            throw lastError
        }
    }

    public func readTemperatures() throws -> [TemperatureReading] {
        try ensureSupported()
        let presentation = FanPilotPresentation()

        return try profile.temperatureKeyMaps.map { mapping in
            TemperatureReading(
                id: mapping.id,
                label: presentation.text(mapping.label),
                celsius: Double(try readFloat(for: mapping.key)),
                source: "apple_smc"
            )
        }
    }

    public func healthSnapshot() -> BridgeHealthSnapshot {
        lock.lock()
        let lastErrorMessage = self.lastErrorMessage
        lock.unlock()

        let privileged = FPAppleSMCIsPrivileged() == 1
        let presentation = FanPilotPresentation()
        let notes = profile.notes.map { presentation.text($0, replacements: ["model": profile.modelIdentifier]) }
        return BridgeHealthSnapshot(
            mode: privileged ? .native : .dryRun,
            safetyState: lastErrorMessage == nil ? (privileged ? .safe : .reducedFunction) : .fault,
            isPrivileged: privileged,
            lastError: lastErrorMessage,
            updatedAt: updatedAtProvider(),
            notes: privileged ? notes : notes + [presentation.text("hardware.note.not_privileged")]
        )
    }

    private func fanKeys(for fanID: String) throws -> FanKeySet {
        guard let fan = profile.fanKeySets.first(where: { $0.id == fanID }) else {
            throw AppleSMCBridgeError.unsupportedModel(profile.modelIdentifier)
        }
        return fan
    }

    private func ensureSupported() throws {
        guard profile.hardwareSupportTier != .unsupported else {
            throw AppleSMCBridgeError.unsupportedModel(profile.modelIdentifier)
        }
    }

    private func ensureWritable() throws {
        try ensureSupported()
        guard FPAppleSMCIsPrivileged() == 1 else {
            throw AppleSMCBridgeError.permissionDenied("AppleSMC", Self.notPrivilegedCode)
        }
    }

    private func readFloat(for key: String) throws -> Float {
        var value: Float = 0
        let result = FPAppleSMCReadFloat(key, &value)
        guard result == 0 else {
            remember(error: AppleSMCBridgeError.keyReadFailed(key, result))
            throw AppleSMCBridgeError.keyReadFailed(key, result)
        }
        clearError()
        return value
    }

    private func readUInt8(for key: String) throws -> UInt8 {
        var value: UInt32 = 0
        var size: UInt32 = 0
        let result = FPAppleSMCReadUInt32(key, &value, &size)
        guard result == 0, size == 1 else {
            remember(error: AppleSMCBridgeError.keyReadFailed(key, result))
            throw AppleSMCBridgeError.keyReadFailed(key, result)
        }
        clearError()
        return UInt8(value)
    }

    private func handleWriteResult(_ result: Int32, key: String) throws {
        guard result == 0 else {
            let error: AppleSMCBridgeError
            if result == Self.notPrivilegedCode {
                error = .permissionDenied(key, result)
            } else {
                error = .keyWriteFailed(key, result)
            }
            remember(error: error)
            throw error
        }

        clearError()
    }

    private func remember(error: Error) {
        lock.lock()
        lastErrorMessage = error.localizedDescription
        lock.unlock()
    }

    private func clearError() {
        lock.lock()
        lastErrorMessage = nil
        lock.unlock()
    }

    fileprivate static func describe(code: Int32) -> String {
        let message = FPAppleSMCErrorString(code)
        if let message {
            return "\(String(cString: message)) (0x\(String(UInt32(bitPattern: code), radix: 16)))"
        }
        return "0x\(String(UInt32(bitPattern: code), radix: 16))"
    }
}
