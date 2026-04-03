import Foundation
#if canImport(CoreKit)
import CoreKit
#endif
#if canImport(SupportKit)
import SupportKit
#endif

public actor SensorAggregator {
    private let providers: [any SensorProvider]

    public init(providers: [any SensorProvider]) {
        self.providers = providers
    }

    public func collectSnapshot(
        modelIdentifier: String,
        deviceName: String,
        hardwareSupportTier: HardwareSupportTier,
        controlSource: ControlSource = .system,
        bridgeHealth: BridgeHealthSnapshot = .dryRun
    ) async -> ThermalSnapshot {
        var allTemperatures: [TemperatureReading] = []
        var fans: [FanStatus] = []
        var notes: [String] = []
        var pressure = ThermalPressureLevel(processInfoState: ProcessInfo.processInfo.thermalState)
        let presentation = FanPilotPresentation()

        for provider in providers {
            do {
                let payload = try await provider.read()
                allTemperatures.append(contentsOf: payload.temperatures)
                if !payload.fans.isEmpty {
                    fans = payload.fans
                }

                if let providerPressure = payload.thermalPressure {
                    pressure = providerPressure
                }

                notes.append(contentsOf: payload.notes)
            } catch {
                notes.append(
                    presentation.text(
                        "hardware.note.provider_failed",
                        replacements: ["source": provider.sourceIdentifier, "detail": error.localizedDescription]
                    )
                )
            }
        }

        return ThermalSnapshot(
            modelIdentifier: modelIdentifier,
            deviceName: deviceName,
            hardwareSupportTier: hardwareSupportTier,
            timestamp: .now,
            temperatures: allTemperatures,
            fans: fans,
            thermalPressure: pressure,
            controlSource: controlSource,
            bridgeHealth: bridgeHealth,
            notes: notes
        )
    }
}

public struct DefaultCapabilityProbe: CapabilityProbe {
    private let profile: HardwareProfile
    private let bridge: any NativeFanBridge

    public init(
        bridge: any NativeFanBridge = AppleSMCBridgeAdapter(),
        profile: HardwareProfile = .current
    ) {
        self.bridge = bridge
        self.profile = profile
    }

    public func probe() async -> CapabilityState {
        let health = bridge.healthSnapshot()
        let fans = (try? bridge.readFans()) ?? []
        let supportsNativeControl = profile.hardwareSupportTier.allowsNativeControl
            && health.mode == .native
            && health.isPrivileged
            && !fans.isEmpty
        let presentation = FanPilotPresentation()
        let controllableFans = fans.map { fan in
            FanCapability(
                id: fan.fanID,
                label: profile.fanKeySets.first(where: { $0.id == fan.fanID }).map { presentation.text($0.label) } ?? fan.fanID,
                minimumRPM: fan.minimumRPM,
                maximumRPM: fan.maximumRPM
            )
        }

        var notes = profile.notes.map { presentation.text($0, replacements: ["model": profile.modelIdentifier]) } + health.notes
        if supportsNativeControl {
            notes.append(
                presentation.text(
                    "hardware.note.detected_controllable_fans",
                    replacements: ["count": String(fans.count)]
                )
            )
        } else if profile.hardwareSupportTier == .monitorOnly {
            notes.append(presentation.text("hardware.note.monitor_only_active"))
        } else if !fans.isEmpty {
            notes.append(presentation.text("hardware.note.detected_fans_but_unprivileged"))
        } else {
            notes.append(presentation.text("hardware.note.no_controllable_fans"))
        }

        return CapabilityState(
            modelIdentifier: profile.modelIdentifier,
            deviceDisplayName: profile.deviceDisplayName,
            hardwareSupportTier: profile.hardwareSupportTier,
            bridgeMode: health.mode,
            supportsFanControl: supportsNativeControl,
            supportsManualMode: supportsNativeControl,
            supportsSmartAuto: supportsNativeControl,
            controlSafetyState: health.safetyState,
            supportedSensors: [
                SensorCapability(id: "thermal", label: presentation.text("sensor.thermal_pressure"), isWritable: false),
                SensorCapability(id: "battery", label: presentation.text("sensor.battery"), isWritable: false),
                SensorCapability(id: "private_smc", label: presentation.text("sensor.private_smc"), isWritable: false),
            ],
            controllableFans: controllableFans,
            notes: notes
        )
    }
}
