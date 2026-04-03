import Foundation
#if canImport(CoreKit)
import CoreKit
#endif
#if canImport(SupportKit)
import SupportKit
#endif

public enum FanControllerError: Error {
    case unsupportedHardware
    case emptyTarget
    case invalidTarget(String)
}

public actor AppleSiliconFanController: FanController {
    private let bridge: any NativeFanBridge
    private let profile: HardwareProfile
    private let allowsDryRunFallback: Bool
    private let minimumWriteInterval: TimeInterval
    private let maximumRPMStep: Int
    private let logger = FanPilotLogger(category: "fan-controller")
    private var lastWriteAt: Date?
    private var lastAppliedTargets: [String: Int] = [:]

    public init(
        bridge: any NativeFanBridge = AppleSMCBridgeAdapter(),
        profile: HardwareProfile = .current,
        allowsDryRunFallback: Bool = true,
        minimumWriteInterval: TimeInterval = 2,
        maximumRPMStep: Int = 450
    ) {
        self.bridge = bridge
        self.profile = profile
        self.allowsDryRunFallback = allowsDryRunFallback
        self.minimumWriteInterval = minimumWriteInterval
        self.maximumRPMStep = maximumRPMStep
    }

    public func apply(decision: ControlDecision) async throws {
        guard !decision.shouldRestoreSystemControl else {
            try await restoreSystemAuto()
            return
        }

        guard !decision.rpmTargets.isEmpty else {
            throw FanControllerError.emptyTarget
        }

        let health = bridge.healthSnapshot()
        if health.mode != .native || !health.isPrivileged {
            logger.info("桥接当前处于 \(health.mode.displayName)，无法真实写扇。")
            if allowsDryRunFallback {
                return
            }
            throw FanControllerError.unsupportedHardware
        }

        guard profile.hardwareSupportTier.allowsNativeControl else {
            logger.info("当前机型 \(profile.modelIdentifier) 仅允许监测，不执行真实写扇。")
            if allowsDryRunFallback {
                return
            }
            throw FanControllerError.unsupportedHardware
        }

        do {
            let snapshots = try bridge.readFans()
            let now = Date()
            let shouldStep = decision.mode == .smartAuto && shouldApplyStep(at: now)

            for snapshot in snapshots {
                guard let requested = decision.rpmTargets[snapshot.fanID] else { continue }
                guard profile.supportedFanIdentifiers.contains(snapshot.fanID) else {
                    throw FanControllerError.invalidTarget(snapshot.fanID)
                }

                let clamped = max(snapshot.minimumRPM, min(snapshot.maximumRPM, requested))
                let target = shouldStep ? steppedTarget(requested: clamped, current: snapshot.targetRPM) : clamped

                try bridge.setFanMode(.forced, for: snapshot.fanID)
                try bridge.setTargetRPM(target, for: snapshot.fanID)
                lastAppliedTargets[snapshot.fanID] = target
            }

            lastWriteAt = now
            logger.info("已原生写入风扇目标：\(lastAppliedTargets)")
        } catch {
            do {
                try bridge.restoreAutomaticControl()
                lastAppliedTargets.removeAll()
            } catch {
                logger.error("真实写扇失败且恢复系统自动控扇失败。")
            }
            throw error
        }
    }

    public func restoreSystemAuto() async throws {
        lastAppliedTargets.removeAll()
        lastWriteAt = nil
        let health = bridge.healthSnapshot()
        if (!profile.hardwareSupportTier.allowsNativeControl || health.mode != .native || !health.isPrivileged)
            && allowsDryRunFallback {
            logger.info("当前无特权 bridge，恢复系统自动控扇仅记录为 dry-run。")
            return
        }
        try bridge.restoreAutomaticControl()
        logger.info("恢复系统自动控扇。")
    }

    public func currentAppliedTargets() -> [String: Int] {
        lastAppliedTargets
    }

    private func shouldApplyStep(at now: Date) -> Bool {
        guard let lastWriteAt else {
            return false
        }
        return now.timeIntervalSince(lastWriteAt) < minimumWriteInterval
    }

    private func steppedTarget(requested: Int, current: Int) -> Int {
        if requested == current {
            return requested
        }
        if requested > current {
            return min(requested, current + maximumRPMStep)
        }
        return max(requested, current - maximumRPMStep)
    }
}
