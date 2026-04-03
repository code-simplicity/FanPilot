import Testing
@testable import CoreKit

@Test
func smartAutoEscalatesToMaximumForCriticalTemperature() {
    let capability = CapabilityState(
        modelIdentifier: "Mac17,8",
        deviceDisplayName: "Test Mac",
        hardwareSupportTier: .verifiedNative,
        bridgeMode: .native,
        supportsFanControl: true,
        supportsManualMode: true,
        supportsSmartAuto: true,
        controlSafetyState: .safe,
        supportedSensors: [],
        controllableFans: [
            FanCapability(id: "left", label: "左风扇", minimumRPM: 1200, maximumRPM: 6000),
        ],
        notes: []
    )

    let snapshot = ThermalSnapshot(
        modelIdentifier: "Mac17,8",
        deviceName: "Test Mac",
        hardwareSupportTier: .verifiedNative,
        timestamp: .now,
        temperatures: [
            TemperatureReading(id: "cpu", label: "CPU", celsius: 94, source: "mock"),
        ],
        fans: [],
        thermalPressure: .critical,
        controlSource: .system,
        bridgeHealth: BridgeHealthSnapshot(
            mode: .native,
            safetyState: .safe,
            isPrivileged: true,
            lastError: nil,
            updatedAt: .now,
            notes: []
        ),
        notes: []
    )

    let decision = CoolingPolicy.evaluate(snapshot: snapshot, capability: capability, config: .default)

    #expect(decision.mode == .smartAuto)
    #expect(decision.rpmTargets["left"] == 6000)
}

@Test
func manualModeFallsBackWhenNoTargetExists() {
    let capability = CapabilityState(
        modelIdentifier: "Mac17,8",
        deviceDisplayName: "Test Mac",
        hardwareSupportTier: .verifiedNative,
        bridgeMode: .native,
        supportsFanControl: true,
        supportsManualMode: true,
        supportsSmartAuto: true,
        controlSafetyState: .safe,
        supportedSensors: [],
        controllableFans: [],
        notes: []
    )

    let config = AppConfig(
        sampleIntervalSeconds: 5,
        preferredMode: .manual,
        smartAutoCurve: .default,
        launchAtLogin: true,
        manualTargets: [
            ManualFanTarget(fanID: "left", mode: .fixedRPM, value: 5000),
        ],
        diagnosticsEnabled: true,
        preferredLanguage: .system,
        preferredThemeMode: .system,
        preferredThemeVariant: .default,
        preferredMenuBarDisplay: .iconAndHighestTemperature,
        preferredMenuBarIconStyle: .fan
    )

    let decision = CoolingPolicy.evaluate(
        snapshot: ThermalSnapshot(
            modelIdentifier: "Mac17,8",
            deviceName: "Test Mac",
            hardwareSupportTier: .verifiedNative,
            timestamp: .now,
            temperatures: [],
            fans: [],
            thermalPressure: .unknown,
            controlSource: .system,
            bridgeHealth: BridgeHealthSnapshot(
                mode: .native,
                safetyState: .safe,
                isPrivileged: true,
                lastError: nil,
                updatedAt: .now,
                notes: []
            ),
            notes: []
        ),
        capability: capability,
        config: config
    )

    #expect(decision.shouldRestoreSystemControl)
    #expect(decision.mode == .systemAuto)
}
