import Darwin
import Foundation
#if canImport(CoreKit)
import CoreKit
#endif

public enum MockDataFactory {
    public static func dryRunBridgeHealth() -> BridgeHealthSnapshot {
        let presentation = FanPilotPresentation()

        return BridgeHealthSnapshot(
            mode: .dryRun,
            safetyState: .reducedFunction,
            isPrivileged: false,
            lastError: presentation.text("hardware.note.not_privileged"),
            updatedAt: .now,
            notes: [presentation.text("hardware.note.monitor_only_active")]
        )
    }

    public static func capabilityState() -> CapabilityState {
        let presentation = FanPilotPresentation()
        let machine = currentMachine()
        let allowsNativeControl = machine.hardwareSupportTier.allowsNativeControl

        return CapabilityState(
            modelIdentifier: machine.modelIdentifier,
            deviceDisplayName: machine.deviceDisplayName,
            hardwareSupportTier: machine.hardwareSupportTier,
            bridgeMode: .dryRun,
            supportsFanControl: allowsNativeControl,
            supportsManualMode: allowsNativeControl,
            supportsSmartAuto: allowsNativeControl,
            controlSafetyState: .reducedFunction,
            supportedSensors: [
                SensorCapability(id: "cpu", label: presentation.text("sensor.cpu_die"), isWritable: false),
                SensorCapability(id: "gpu", label: presentation.text("sensor.gpu_cluster"), isWritable: false),
                SensorCapability(id: "battery", label: presentation.text("sensor.battery"), isWritable: false),
            ],
            controllableFans: [
                FanCapability(id: "left", label: presentation.text("fan.left"), minimumRPM: 1200, maximumRPM: 6200),
                FanCapability(id: "right", label: presentation.text("fan.right"), minimumRPM: 1200, maximumRPM: 6200),
            ],
            notes: [
                presentation.text("mock.capability_note"),
            ]
        )
    }

    public static func snapshot(mode: ControlMode = .smartAuto) -> ThermalSnapshot {
        let presentation = FanPilotPresentation()
        let machine = currentMachine()
        let baseRPM = mode == .manual ? 4200 : 2600

        return ThermalSnapshot(
            modelIdentifier: machine.modelIdentifier,
            deviceName: machine.deviceDisplayName,
            hardwareSupportTier: machine.hardwareSupportTier,
            timestamp: .now,
            temperatures: [
                TemperatureReading(id: "cpu", label: presentation.text("sensor.cpu"), celsius: 67.4, source: "mock"),
                TemperatureReading(id: "gpu", label: presentation.text("sensor.gpu"), celsius: 61.2, source: "mock"),
                TemperatureReading(id: "battery", label: presentation.text("sensor.battery"), celsius: 32.1, source: "mock"),
            ],
            fans: [
                FanStatus(id: "left", label: presentation.text("fan.left"), currentRPM: baseRPM, minimumRPM: 1200, maximumRPM: 6200, targetRPM: baseRPM + 200),
                FanStatus(id: "right", label: presentation.text("fan.right"), currentRPM: baseRPM + 120, minimumRPM: 1200, maximumRPM: 6200, targetRPM: baseRPM + 280),
            ],
            thermalPressure: .fair,
            controlSource: .system,
            bridgeHealth: dryRunBridgeHealth(),
            notes: [presentation.text("mock.snapshot_note")]
        )
    }

    public static func config() -> AppConfig {
        .default
    }

    private static func currentMachine() -> (modelIdentifier: String, deviceDisplayName: String, hardwareSupportTier: HardwareSupportTier) {
        let modelIdentifier = currentModelIdentifier()

        switch modelIdentifier {
        case "Mac17,8":
            return (modelIdentifier, "MacBook Pro (M5 Pro)", .verifiedNative)
        default:
            if modelIdentifier.hasPrefix("Mac14") || modelIdentifier.hasPrefix("Mac15") || modelIdentifier.hasPrefix("Mac13") {
                return (modelIdentifier, "Apple Silicon Mac (M2 family)", .monitorOnly)
            }

            if modelIdentifier.hasPrefix("Mac") {
                return (modelIdentifier, "Apple Silicon Mac (\(modelIdentifier))", .monitorOnly)
            }

            return (modelIdentifier, "Unsupported Mac (\(modelIdentifier))", .unsupported)
        }
    }

    private static func currentModelIdentifier() -> String {
        var size = 0
        guard sysctlbyname("hw.model", nil, &size, nil, 0) == 0, size > 0 else {
            return "unknown"
        }

        var buffer = [CChar](repeating: 0, count: size)
        guard sysctlbyname("hw.model", &buffer, &size, nil, 0) == 0 else {
            return "unknown"
        }

        return String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
    }
}
