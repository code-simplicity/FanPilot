import Dispatch
import Foundation
#if canImport(CoreKit)
import CoreKit
#endif
#if canImport(HardwareKit)
import HardwareKit
#endif
#if canImport(IPCBridge)
import IPCBridge
#endif
#if canImport(SupportKit)
import SupportKit
#endif

final class ReplyBox<Closure>: @unchecked Sendable {
    let closure: Closure

    init(_ closure: Closure) {
        self.closure = closure
    }
}

final class FanPilotDaemonService: NSObject, FanPilotXPCServiceProtocol, @unchecked Sendable {
    private let logger = FanPilotLogger(category: "daemon")
    private let configStore = AppConfigStore()
    private let profile: HardwareProfile
    private let bridge: AppleSMCBridgeAdapter
    private let capabilityProbe: DefaultCapabilityProbe
    private let controller: AppleSiliconFanController
    private let aggregator: SensorAggregator
    private let stateLock = NSLock()
    private let auditTrailLimit = 30

    private var latestBridgeHealth: BridgeHealthSnapshot
    private var latestControlSource: ControlSource = .system
    private var auditTrail: [ControlAuditEntry] = []
    private var controlLoopTask: Task<Void, Never>?

    override init() {
        let profile = HardwareProfile.current
        let bridge = AppleSMCBridgeAdapter(profile: profile)
        self.profile = profile
        self.bridge = bridge
        self.capabilityProbe = DefaultCapabilityProbe(bridge: bridge, profile: profile)
        self.controller = AppleSiliconFanController(bridge: bridge, profile: profile)
        self.aggregator = SensorAggregator(
            providers: [
                PowerMetricsProvider(),
                IORegProvider(),
                PrivateSMCProvider(bridge: bridge, profile: profile),
            ]
        )
        self.latestBridgeHealth = bridge.healthSnapshot()
        super.init()
        self.controlLoopTask = Task { [weak self] in
            await self?.runControlLoop()
        }
    }

    deinit {
        controlLoopTask?.cancel()
    }

    func fetchCapabilities(_ reply: @escaping (Data?, NSString?) -> Void) {
        let replyBox = ReplyBox(reply)
        Task { [self, capabilityProbe, replyBox] in
            let config = await configStore.load()
            syncLocalization(config)
            let capability = await capabilityProbe.probe()
            replyBox.closure(try? WireCoder.encode(capability), nil)
        }
    }

    func fetchSnapshot(_ reply: @escaping (Data?, NSString?) -> Void) {
        let replyBox = ReplyBox(reply)
        Task { [self, replyBox] in
            let snapshot = await makeSnapshot()
            replyBox.closure(try? WireCoder.encode(snapshot), nil)
        }
    }

    func fetchBridgeHealth(_ reply: @escaping (Data?, NSString?) -> Void) {
        let replyBox = ReplyBox(reply)
        Task { [self, replyBox] in
            let config = await configStore.load()
            syncLocalization(config)
            let health = refreshBridgeHealth()
            replyBox.closure(try? WireCoder.encode(health), nil)
        }
    }

    func fetchControlAuditTrail(_ reply: @escaping (Data?, NSString?) -> Void) {
        let replyBox = ReplyBox(reply)
        Task { [self, replyBox] in
            replyBox.closure(try? WireCoder.encode(currentAuditTrail()), nil)
        }
    }

    func fetchConfig(_ reply: @escaping (Data?, NSString?) -> Void) {
        let replyBox = ReplyBox(reply)
        Task { [configStore, replyBox] in
            let config = await configStore.load()
            AppLocalization.setPreferredLanguage(config.preferredLanguage)
            replyBox.closure(try? WireCoder.encode(config), nil)
        }
    }

    func updateConfig(_ payload: Data, reply: @escaping (NSString?) -> Void) {
        let replyBox = ReplyBox(reply)
        Task { [self, configStore, replyBox] in
            do {
                let config = try WireCoder.decode(AppConfig.self, from: payload)
                syncLocalization(config)
                try await configStore.save(config)
                try await applyControl(using: config, auditTitle: presentation(for: config).text("audit.config_updated"))
                replyBox.closure(nil)
            } catch {
                replyBox.closure(error.localizedDescription as NSString)
            }
        }
    }

    func setControlMode(_ mode: NSString, reply: @escaping (NSString?) -> Void) {
        let modeValue = mode as String
        let replyBox = ReplyBox(reply)
        Task { [self, configStore, replyBox] in
            do {
                let currentConfig = await configStore.load()
                syncLocalization(currentConfig)
                guard let parsedMode = ControlMode(rawValue: modeValue) else {
                    throw BridgeError.remoteFailure(presentation(for: currentConfig).text("error.invalid_control_mode"))
                }

                let config = AppConfig(
                    sampleIntervalSeconds: currentConfig.sampleIntervalSeconds,
                    preferredMode: parsedMode,
                    smartAutoCurve: currentConfig.smartAutoCurve,
                    launchAtLogin: currentConfig.launchAtLogin,
                    manualTargets: currentConfig.manualTargets,
                    diagnosticsEnabled: currentConfig.diagnosticsEnabled,
                    preferredLanguage: currentConfig.preferredLanguage,
                    preferredThemeMode: currentConfig.preferredThemeMode,
                    preferredThemeVariant: currentConfig.preferredThemeVariant,
                    preferredMenuBarDisplay: currentConfig.preferredMenuBarDisplay,
                    preferredMenuBarIconStyle: currentConfig.preferredMenuBarIconStyle
                )

                try await configStore.save(config)
                try await applyControl(using: config, auditTitle: presentation(for: config).text("audit.mode_changed"))
                replyBox.closure(nil)
            } catch {
                replyBox.closure(error.localizedDescription as NSString)
            }
        }
    }

    func setManualCommand(_ payload: Data, reply: @escaping (NSString?) -> Void) {
        let replyBox = ReplyBox(reply)
        Task { [self, configStore, replyBox] in
            do {
                let target = try WireCoder.decode(ManualFanTarget.self, from: payload)
                let currentConfig = await configStore.load()
                syncLocalization(currentConfig)
                let config = AppConfig(
                    sampleIntervalSeconds: currentConfig.sampleIntervalSeconds,
                    preferredMode: .manual,
                    smartAutoCurve: currentConfig.smartAutoCurve,
                    launchAtLogin: currentConfig.launchAtLogin,
                    manualTargets: [target],
                    diagnosticsEnabled: currentConfig.diagnosticsEnabled,
                    preferredLanguage: currentConfig.preferredLanguage,
                    preferredThemeMode: currentConfig.preferredThemeMode,
                    preferredThemeVariant: currentConfig.preferredThemeVariant,
                    preferredMenuBarDisplay: currentConfig.preferredMenuBarDisplay,
                    preferredMenuBarIconStyle: currentConfig.preferredMenuBarIconStyle
                )

                try await configStore.save(config)
                try await applyControl(using: config, auditTitle: presentation(for: config).text("audit.manual_control"))
                replyBox.closure(nil)
            } catch {
                replyBox.closure(error.localizedDescription as NSString)
            }
        }
    }

    func restoreSystemControl(_ reply: @escaping (NSString?) -> Void) {
        let replyBox = ReplyBox(reply)
        Task { [self, replyBox] in
            let config = await configStore.load()
            syncLocalization(config)
            let presentation = presentation(for: config)
            do {
                try await controller.restoreSystemAuto()
                storeControlSource(.system)
                let health = refreshBridgeHealth(
                    overridingState: bridge.healthSnapshot().isPrivileged ? .safe : .reducedFunction,
                    overridingError: nil,
                    extraNotes: [presentation.text("audit.restore_system_note")]
                )
                appendAudit(
                    title: presentation.text("audit.restore_system"),
                    detail: presentation.text("audit.restore_system_detail"),
                    safetyState: health.safetyState,
                    controlSource: .system,
                    appliedTargets: [:]
                )
                replyBox.closure(nil)
            } catch {
                let fallbackHealth = refreshBridgeHealth(
                    overridingState: .fallback,
                    overridingError: error.localizedDescription,
                    extraNotes: [presentation.text("audit.restore_system_failed_note")]
                )
                appendAudit(
                    title: presentation.text("audit.restore_system_failed"),
                    detail: error.localizedDescription,
                    safetyState: fallbackHealth.safetyState,
                    controlSource: .system,
                    appliedTargets: [:]
                )
                replyBox.closure(error.localizedDescription as NSString)
            }
        }
    }

    func prepareForTermination() {
        let semaphore = DispatchSemaphore(value: 0)
        Task {
            defer { semaphore.signal() }
            do {
                try await controller.restoreSystemAuto()
                storeControlSource(.system)
                _ = refreshBridgeHealth(
                    overridingState: bridge.healthSnapshot().isPrivileged ? .safe : .reducedFunction,
                    overridingError: nil,
                    extraNotes: ["daemon 退出时已请求恢复系统自动控扇。"]
                )
            } catch {
                logger.error("daemon 退出恢复系统自动控扇失败：\(error.localizedDescription)")
            }
        }
        _ = semaphore.wait(timeout: .now() + 2)
    }

    private func runControlLoop() async {
        while !Task.isCancelled {
            let config = await configStore.load()
            syncLocalization(config)

            do {
                try await applyControl(using: config, auditTitle: presentation(for: config).text("audit.background_loop"), emitsAudit: false)
            } catch {
                logger.error("后台控制循环失败：\(error.localizedDescription)")
            }

            let interval = max(2, config.sampleIntervalSeconds)
            try? await Task.sleep(for: .seconds(interval))
        }
    }

    private func makeSnapshot() async -> ThermalSnapshot {
        let config = await configStore.load()
        syncLocalization(config)
        let bridgeHealth = refreshBridgeHealth()
        let base = await aggregator.collectSnapshot(
            modelIdentifier: profile.modelIdentifier,
            deviceName: profile.deviceDisplayName,
            hardwareSupportTier: profile.hardwareSupportTier,
            controlSource: currentControlSource(),
            bridgeHealth: bridgeHealth
        )
        let capability = await capabilityProbe.probe()
        let decision = CoolingPolicy.evaluate(snapshot: base, capability: capability, config: config)
        let fallback = MockDataFactory.snapshot(mode: config.preferredMode)
        let decisionReason = presentation(for: config).text(decision.reason)

        return ThermalSnapshot(
            modelIdentifier: base.modelIdentifier,
            deviceName: base.deviceName,
            hardwareSupportTier: base.hardwareSupportTier,
            timestamp: base.timestamp,
            temperatures: base.temperatures.isEmpty ? fallback.temperatures : base.temperatures,
            fans: base.fans.isEmpty ? fallback.fans : base.fans,
            thermalPressure: base.thermalPressure,
            controlSource: currentControlSource(),
            bridgeHealth: currentBridgeHealth(),
            notes: deduplicatedNotes(base.notes + [decisionReason] + currentBridgeHealth().notes)
        )
    }

    private func applyControl(
        using config: AppConfig,
        auditTitle: String,
        emitsAudit: Bool = true
    ) async throws {
        syncLocalization(config)
        let presentation = presentation(for: config)
        let capability = await capabilityProbe.probe()
        let bridgeHealth = refreshBridgeHealth()
        let liveSnapshot = await aggregator.collectSnapshot(
            modelIdentifier: profile.modelIdentifier,
            deviceName: profile.deviceDisplayName,
            hardwareSupportTier: profile.hardwareSupportTier,
            controlSource: currentControlSource(),
            bridgeHealth: bridgeHealth
        )
        let snapshot = ThermalSnapshot(
            modelIdentifier: liveSnapshot.modelIdentifier,
            deviceName: liveSnapshot.deviceName,
            hardwareSupportTier: liveSnapshot.hardwareSupportTier,
            timestamp: liveSnapshot.timestamp,
            temperatures: liveSnapshot.temperatures.isEmpty ? MockDataFactory.snapshot(mode: config.preferredMode).temperatures : liveSnapshot.temperatures,
            fans: liveSnapshot.fans,
            thermalPressure: liveSnapshot.thermalPressure,
            controlSource: currentControlSource(),
            bridgeHealth: bridgeHealth,
            notes: liveSnapshot.notes
        )
        let decision = CoolingPolicy.evaluate(snapshot: snapshot, capability: capability, config: config)
        let decisionReason = presentation.text(decision.reason)

        do {
            try await controller.apply(decision: decision)

            let appliedTargets = decision.shouldRestoreSystemControl
                ? [:]
                : await controller.currentAppliedTargets()
            let postSource: ControlSource =
                decision.shouldRestoreSystemControl ? .system : (capability.supportsFanControl ? .fanpilotNative : .system)

            storeControlSource(postSource)
            let postHealth = refreshBridgeHealth(
                overridingState: capability.supportsFanControl
                    ? bridge.healthSnapshot().safetyState
                    : .reducedFunction,
                overridingError: nil,
                extraNotes: decision.shouldRestoreSystemControl
                    ? ["当前由系统负责控扇。"]
                    : ["最近一次原生控扇已应用成功。"]
            )

            if emitsAudit {
                appendAudit(
                    title: auditTitle,
                    detail: decisionReason,
                    safetyState: postHealth.safetyState,
                    controlSource: postSource,
                    appliedTargets: appliedTargets.isEmpty ? decision.rpmTargets : appliedTargets
                )
            }

            logger.info("已应用控制决策：\(decisionReason)")
        } catch {
            do {
                try await controller.restoreSystemAuto()
            } catch {
                logger.error("控扇失败后恢复系统自动控扇也失败：\(error.localizedDescription)")
            }

            storeControlSource(.system)
            let fallbackHealth = refreshBridgeHealth(
                overridingState: .fallback,
                overridingError: error.localizedDescription,
                extraNotes: [presentation.text("audit.auto_fallback_note")]
            )

            appendAudit(
                title: presentation.text("audit.auto_fallback"),
                detail: error.localizedDescription,
                safetyState: fallbackHealth.safetyState,
                controlSource: .system,
                appliedTargets: [:]
            )
            logger.error("应用控制决策失败：\(error.localizedDescription)")
            throw error
        }
    }

    @discardableResult
    private func refreshBridgeHealth(
        overridingState: ControlSafetyState? = nil,
        overridingError: String? = nil,
        extraNotes: [String] = []
    ) -> BridgeHealthSnapshot {
        let base = bridge.healthSnapshot()
        let health = BridgeHealthSnapshot(
            mode: base.mode,
            safetyState: overridingState ?? base.safetyState,
            isPrivileged: base.isPrivileged,
            lastError: overridingError ?? base.lastError,
            updatedAt: .now,
            notes: deduplicatedNotes(base.notes + extraNotes)
        )

        stateLock.lock()
        latestBridgeHealth = health
        stateLock.unlock()
        return health
    }

    private func storeControlSource(_ source: ControlSource) {
        stateLock.lock()
        latestControlSource = source
        stateLock.unlock()
    }

    private func currentBridgeHealth() -> BridgeHealthSnapshot {
        stateLock.lock()
        defer { stateLock.unlock() }
        return latestBridgeHealth
    }

    private func currentControlSource() -> ControlSource {
        stateLock.lock()
        defer { stateLock.unlock() }
        return latestControlSource
    }

    private func currentAuditTrail() -> [ControlAuditEntry] {
        stateLock.lock()
        defer { stateLock.unlock() }
        return auditTrail
    }

    private func appendAudit(
        title: String,
        detail: String,
        safetyState: ControlSafetyState,
        controlSource: ControlSource,
        appliedTargets: [String: Int]
    ) {
        let entry = ControlAuditEntry(
            timestamp: .now,
            title: title,
            detail: detail,
            safetyState: safetyState,
            controlSource: controlSource,
            appliedTargets: appliedTargets
        )

        stateLock.lock()
        auditTrail.insert(entry, at: 0)
        if auditTrail.count > auditTrailLimit {
            auditTrail.removeLast(auditTrail.count - auditTrailLimit)
        }
        stateLock.unlock()
    }

    private func deduplicatedNotes(_ notes: [String]) -> [String] {
        Array(NSOrderedSet(array: notes)) as? [String] ?? notes
    }

    private func syncLocalization(_ config: AppConfig) {
        AppLocalization.setPreferredLanguage(config.preferredLanguage)
    }

    private func presentation(for config: AppConfig) -> FanPilotPresentation {
        FanPilotPresentation(preferredLanguage: config.preferredLanguage)
    }
}
