import Darwin
import Foundation
#if canImport(CoreKit)
import CoreKit
#endif

public enum MachineFamily: String, Codable, Hashable, Sendable {
    case m5Pro = "m5_pro"
    case m2Family = "m2_family"
    case appleSilicon = "apple_silicon"
    case unknown
}

public struct MachineDescriptor: Codable, Hashable, Sendable {
    public let modelIdentifier: String
    public let deviceDisplayName: String
    public let family: MachineFamily
    public let isAppleSilicon: Bool

    public init(
        modelIdentifier: String,
        deviceDisplayName: String,
        family: MachineFamily,
        isAppleSilicon: Bool
    ) {
        self.modelIdentifier = modelIdentifier
        self.deviceDisplayName = deviceDisplayName
        self.family = family
        self.isAppleSilicon = isAppleSilicon
    }

    public static func current() -> MachineDescriptor {
        resolve(modelIdentifier: readModelIdentifier())
    }

    public static func resolve(modelIdentifier: String) -> MachineDescriptor {
        let normalized = modelIdentifier.isEmpty ? "unknown" : modelIdentifier

        switch normalized {
        case "Mac17,8":
            return MachineDescriptor(
                modelIdentifier: normalized,
                deviceDisplayName: "MacBook Pro (M5 Pro)",
                family: .m5Pro,
                isAppleSilicon: true
            )
        default:
            if normalized.hasPrefix("Mac14") || normalized.hasPrefix("Mac15") || normalized.hasPrefix("Mac13") {
                return MachineDescriptor(
                    modelIdentifier: normalized,
                    deviceDisplayName: "Apple Silicon Mac (M2 family)",
                    family: .m2Family,
                    isAppleSilicon: true
                )
            }

            if normalized.hasPrefix("Mac") {
                return MachineDescriptor(
                    modelIdentifier: normalized,
                    deviceDisplayName: "Apple Silicon Mac (\(normalized))",
                    family: .appleSilicon,
                    isAppleSilicon: true
                )
            }

            return MachineDescriptor(
                modelIdentifier: normalized,
                deviceDisplayName: "Unsupported Mac (\(normalized))",
                family: .unknown,
                isAppleSilicon: false
            )
        }
    }

    private static func readModelIdentifier() -> String {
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

public enum HardwareProfileRegistry {
    public static func currentProfile() -> HardwareProfile {
        profile(for: MachineDescriptor.current())
    }

    public static func profile(for machine: MachineDescriptor) -> HardwareProfile {
        switch machine.family {
        case .m5Pro:
            verifiedNativeProfile(for: machine)
        case .m2Family:
            monitorOnlyProfile(for: machine, notes: [
                "hardware.note.monitor_only_m2",
                "hardware.note.native_control_requires_verified_profile",
            ])
        case .appleSilicon:
            monitorOnlyProfile(for: machine, notes: [
                "hardware.note.monitor_only_generic",
                "hardware.note.native_control_requires_verified_profile",
            ])
        case .unknown:
            HardwareProfile(
                modelIdentifier: machine.modelIdentifier,
                deviceDisplayName: machine.deviceDisplayName,
                hardwareSupportTier: .unsupported,
                supportedFanIdentifiers: [],
                fanKeySets: [],
                temperatureKeyMaps: [],
                notes: [
                    "hardware.note.unsupported_machine",
                ]
            )
        }
    }

    private static func verifiedNativeProfile(for machine: MachineDescriptor) -> HardwareProfile {
        HardwareProfile(
            modelIdentifier: machine.modelIdentifier,
            deviceDisplayName: machine.deviceDisplayName,
            hardwareSupportTier: .verifiedNative,
            supportedFanIdentifiers: ["left", "right"],
            fanKeySets: sharedFanKeySets,
            temperatureKeyMaps: sharedTemperatureKeyMaps,
            notes: [
                "hardware.note.verified_native_profile",
                "hardware.note.verified_native_keys",
            ]
        )
    }

    private static func monitorOnlyProfile(for machine: MachineDescriptor, notes: [String]) -> HardwareProfile {
        HardwareProfile(
            modelIdentifier: machine.modelIdentifier,
            deviceDisplayName: machine.deviceDisplayName,
            hardwareSupportTier: .monitorOnly,
            supportedFanIdentifiers: ["left", "right"],
            fanKeySets: sharedFanKeySets,
            temperatureKeyMaps: sharedTemperatureKeyMaps,
            notes: notes
        )
    }

    private static let sharedFanKeySets = [
        FanKeySet(
            index: 0,
            id: "left",
            label: "fan.left",
            currentRPMKey: "F0Ac",
            minimumRPMKey: "F0Mn",
            maximumRPMKey: "F0Mx",
            targetRPMKey: "F0Tg",
            modeKey: "F0md",
            stateKey: "F0St"
        ),
        FanKeySet(
            index: 1,
            id: "right",
            label: "fan.right",
            currentRPMKey: "F1Ac",
            minimumRPMKey: "F1Mn",
            maximumRPMKey: "F1Mx",
            targetRPMKey: "F1Tg",
            modeKey: "F1md",
            stateKey: "F1St"
        ),
    ]

    private static let sharedTemperatureKeyMaps = [
        TemperatureKeyMap(id: "soc", label: "sensor.soc", key: "TCMb"),
        TemperatureKeyMap(id: "battery-0", label: "sensor.battery_pack", key: "TB0T"),
        TemperatureKeyMap(id: "battery-1", label: "sensor.battery_cell", key: "TB1T"),
        TemperatureKeyMap(id: "charger-hotspot", label: "sensor.charger_hotspot", key: "TCHP"),
    ]
}
