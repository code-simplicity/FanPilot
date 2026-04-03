import CoreKit
import Foundation
import Testing
@testable import HardwareKit

@Test
func verifiedProfileResolvesToNativeControl() {
    let machine = MachineDescriptor.resolve(modelIdentifier: "Mac17,8")
    let profile = HardwareProfileRegistry.profile(for: machine)

    #expect(profile.modelIdentifier == "Mac17,8")
    #expect(profile.hardwareSupportTier == .verifiedNative)
}

@Test
func m2ProfileFallsBackToMonitorOnly() {
    let machine = MachineDescriptor.resolve(modelIdentifier: "Mac14,5")
    let profile = HardwareProfileRegistry.profile(for: machine)

    #expect(profile.hardwareSupportTier == .monitorOnly)
    #expect(profile.deviceDisplayName.contains("M2"))
}

@Test
func unknownMachineDoesNotEnableNativeControl() {
    let machine = MachineDescriptor.resolve(modelIdentifier: "Unknown,1")
    let profile = HardwareProfileRegistry.profile(for: machine)

    #expect(profile.hardwareSupportTier == .unsupported)
    #expect(profile.fanKeySets.isEmpty)
}

@Test
func controllerAppliesForcedTargetsWhenBridgeIsPrivileged() async throws {
    let bridge = TestNativeBridge(
        health: BridgeHealthSnapshot(
            mode: .native,
            safetyState: .safe,
            isPrivileged: true,
            lastError: nil,
            updatedAt: .now,
            notes: []
        ),
        fans: [
            NativeFanSnapshot(
                fanID: "left",
                currentRPM: 2400,
                minimumRPM: 1200,
                maximumRPM: 6200,
                targetRPM: 2400,
                mode: .automatic,
                stateCode: 5
            ),
        ]
    )
    let controller = AppleSiliconFanController(
        bridge: bridge,
        profile: HardwareProfileRegistry.profile(for: MachineDescriptor.resolve(modelIdentifier: "Mac17,8")),
        allowsDryRunFallback: false,
        minimumWriteInterval: 0,
        maximumRPMStep: 450
    )

    try await controller.apply(
        decision: ControlDecision(
            mode: .manual,
            shouldRestoreSystemControl: false,
            writeIntent: .setRPM,
            rpmTargets: ["left": 3500],
            appliedTargets: [:],
            fallbackTriggered: false,
            reason: "手动测试"
        )
    )

    #expect(bridge.modeWrites == ["left": .forced])
    #expect(bridge.targetWrites["left"] == 3500)
    #expect(await controller.currentAppliedTargets()["left"] == 3500)
}

@Test
func controllerFallsBackToDryRunWhenBridgeIsNotPrivileged() async throws {
    let bridge = TestNativeBridge(
        health: BridgeHealthSnapshot(
            mode: .dryRun,
            safetyState: .reducedFunction,
            isPrivileged: false,
            lastError: "当前进程不具备真实写扇权限。",
            updatedAt: .now,
            notes: []
        ),
        fans: [
            NativeFanSnapshot(
                fanID: "left",
                currentRPM: 2400,
                minimumRPM: 1200,
                maximumRPM: 6200,
                targetRPM: 2400,
                mode: .automatic,
                stateCode: 5
            ),
        ]
    )
    let controller = AppleSiliconFanController(
        bridge: bridge,
        profile: HardwareProfileRegistry.profile(for: MachineDescriptor.resolve(modelIdentifier: "Mac17,8")),
        allowsDryRunFallback: true
    )

    try await controller.apply(
        decision: ControlDecision(
            mode: .manual,
            shouldRestoreSystemControl: false,
            writeIntent: .setRPM,
            rpmTargets: ["left": 3500],
            appliedTargets: [:],
            fallbackTriggered: false,
            reason: "降级测试"
        )
    )
    try await controller.restoreSystemAuto()

    #expect(bridge.modeWrites.isEmpty)
    #expect(bridge.targetWrites.isEmpty)
}

@Test
func controllerDoesNotWriteForMonitorOnlyProfile() async throws {
    let bridge = TestNativeBridge(
        health: BridgeHealthSnapshot(
            mode: .native,
            safetyState: .safe,
            isPrivileged: true,
            lastError: nil,
            updatedAt: .now,
            notes: []
        ),
        fans: [
            NativeFanSnapshot(
                fanID: "left",
                currentRPM: 2600,
                minimumRPM: 1200,
                maximumRPM: 6200,
                targetRPM: 2600,
                mode: .automatic,
                stateCode: 5
            ),
        ]
    )
    let controller = AppleSiliconFanController(
        bridge: bridge,
        profile: HardwareProfileRegistry.profile(for: MachineDescriptor.resolve(modelIdentifier: "Mac14,5")),
        allowsDryRunFallback: true
    )

    try await controller.apply(
        decision: ControlDecision(
            mode: .manual,
            shouldRestoreSystemControl: false,
            writeIntent: .setRPM,
            rpmTargets: ["left": 3500],
            appliedTargets: [:],
            fallbackTriggered: false,
            reason: "test.reason"
        )
    )

    #expect(bridge.modeWrites.isEmpty)
    #expect(bridge.targetWrites.isEmpty)
}

private final class TestNativeBridge: NativeFanBridge, @unchecked Sendable {
    var health: BridgeHealthSnapshot
    var fans: [NativeFanSnapshot]
    var modeWrites: [String: NativeFanMode] = [:]
    var targetWrites: [String: Int] = [:]

    init(health: BridgeHealthSnapshot, fans: [NativeFanSnapshot]) {
        self.health = health
        self.fans = fans
    }

    func readFans() throws -> [NativeFanSnapshot] {
        fans
    }

    func setFanMode(_ mode: NativeFanMode, for fanID: String) throws {
        modeWrites[fanID] = mode
        fans = fans.map { fan in
            guard fan.fanID == fanID else { return fan }
            return NativeFanSnapshot(
                fanID: fan.fanID,
                currentRPM: fan.currentRPM,
                minimumRPM: fan.minimumRPM,
                maximumRPM: fan.maximumRPM,
                targetRPM: fan.targetRPM,
                mode: mode,
                stateCode: fan.stateCode
            )
        }
    }

    func setTargetRPM(_ rpm: Int, for fanID: String) throws {
        targetWrites[fanID] = rpm
        fans = fans.map { fan in
            guard fan.fanID == fanID else { return fan }
            return NativeFanSnapshot(
                fanID: fan.fanID,
                currentRPM: fan.currentRPM,
                minimumRPM: fan.minimumRPM,
                maximumRPM: fan.maximumRPM,
                targetRPM: rpm,
                mode: fan.mode,
                stateCode: fan.stateCode
            )
        }
    }

    func restoreAutomaticControl() throws {
        modeWrites = [:]
        targetWrites = [:]
    }

    func healthSnapshot() -> BridgeHealthSnapshot {
        health
    }
}
