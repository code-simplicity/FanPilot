import Combine
import Foundation
import Security
import ServiceManagement
#if canImport(CoreKit)
import CoreKit
#endif
#if canImport(IPCBridge)
import IPCBridge
#endif
#if canImport(SupportKit)
import SupportKit
#endif

private enum DaemonRuntimeKind {
    case running
    case serviceUnavailable
    case requiresApproval
    case notRegistered
    case notFound
    case legacyRunning
    case legacyResidual
    case unknown
}

private enum NormalEnvironmentKind {
    case connected
    case readyToRegister
    case approvalRequired
    case runtimeUnreachable
    case legacyResidual
    case installRequired
    case signingRequired
    case bundleIncomplete
}

@MainActor
final class FanPilotDashboardViewModel: ObservableObject {
    private static let daemonPlistName = "com.combat.FanPilot.daemon.plist"
    private static let legacyDaemonToolPath = "/Library/PrivilegedHelperTools/FanPilotDaemon"
    private static let legacyDaemonPlistPath = "/Library/LaunchDaemons/com.combat.FanPilot.daemon.plist"
    private static let embeddedDaemonRelativePath = "Contents/MacOS/FanPilotDaemon"
    private static let embeddedDaemonPlistRelativePath = "Contents/Library/LaunchDaemons/com.combat.FanPilot.daemon.plist"
    private static let bootstrapPresentation = FanPilotPresentation()

    private let logger = FanPilotLogger(category: "app-view-model")
    private let configStore = AppConfigStore()
    private let liveClient = FanPilotServiceClient()
    private let daemonService = SMAppService.daemon(plistName: daemonPlistName)

    @Published var snapshot: ThermalSnapshot = MockDataFactory.snapshot()
    @Published var capability: CapabilityState = MockDataFactory.capabilityState()
    @Published var config: AppConfig = MockDataFactory.config()
    @Published var bridgeHealth: BridgeHealthSnapshot = MockDataFactory.dryRunBridgeHealth()
    @Published var auditTrail: [ControlAuditEntry] = []
    @Published var connectionState = bootstrapPresentation.text("state.connection.mock_preview")
    @Published var daemonRegistrationState = bootstrapPresentation.text("state.daemon.not_registered")
    @Published var daemonRegistrationHint = bootstrapPresentation.text("hint.daemon.not_registered")
    @Published var launchAtLoginState = bootstrapPresentation.text("state.daemon.not_registered")
    @Published var appBundlePath = Bundle.main.bundleURL.resolvingSymlinksInPath().path
    @Published var installState = bootstrapPresentation.text("state.install.not_installed")
    @Published var installHint = bootstrapPresentation.text("hint.install.not_installed")
    @Published var signingState = bootstrapPresentation.text("state.signing.ad_hoc")
    @Published var signingHint = bootstrapPresentation.text("hint.signing.ad_hoc")
    @Published var signingTeamState = bootstrapPresentation.text("state.team.unbound")
    @Published var readinessState = bootstrapPresentation.text("state.readiness.pending")
    @Published var readinessHint = bootstrapPresentation.text("hint.readiness.pending")
    @Published var normalEnvironmentState = bootstrapPresentation.text("state.normal_environment.ready_to_register")
    @Published var normalEnvironmentHint = bootstrapPresentation.text("hint.normal_environment.ready_to_register")
    @Published var normalEnvironmentActionState: String?
    @Published var daemonRuntimeState = bootstrapPresentation.text("state.daemon_runtime.unreachable")
    @Published var daemonRuntimeHint = bootstrapPresentation.text("hint.daemon_runtime.unreachable")
    @Published var nativeWriteState = bootstrapPresentation.text("state.native_write.preview")
    @Published var nativeWriteHint = bootstrapPresentation.text("hint.native_write.preview")
    @Published var lastControlResultState = bootstrapPresentation.text("state.control_result.idle")
    @Published var lastControlResultHint = bootstrapPresentation.text("hint.control_result.idle")
    @Published var lastError: String?
    @Published var isLoading = false
    @Published var isUsingMockData = true
    @Published var manualRPM: Double = 3200
    @Published var systemPresentationRevision = 0

    private var refreshTask: Task<Void, Never>?
    private var hasAttemptedAutomaticDaemonRegistration = false
    private var isInstalledInApplicationsDirectory = false
    private var isBundleReadyForNormalEnvironment = false
    private var currentTeamIdentifier: String?
    private var legacyDaemonInstallActive = false
    private var daemonRuntimeKind: DaemonRuntimeKind = .unknown
    private var normalEnvironmentKind: NormalEnvironmentKind = .bundleIncomplete
    private var isNormalEnvironmentActionInFlight = false
    private var shouldContinueNormalEnvironmentVerification = false

    private var presentation: FanPilotPresentation {
        FanPilotPresentation(preferredLanguage: config.preferredLanguage)
    }

    var latestNote: String? {
        lastError ?? bridgeHealth.lastError ?? snapshot.notes.first ?? capability.notes.first
    }

    var lastUpdatedText: String {
        presentation.formattedTime(snapshot.timestamp)
    }

    var statusSummary: String {
        if isUsingMockData {
            return presentation.text("status.summary.preview")
        }

        return presentation.text(
            "status.summary.live",
            replacements: [
                "source": presentation.controlSource(snapshot.controlSource),
                "bridge": bridgeStatusText,
            ]
        )
    }

    var bridgeStatusText: String {
        if isUsingMockData {
            return presentation.text("state.bridge_status.mock")
        }

        switch bridgeHealth.safetyState {
        case .fault:
            return presentation.text("state.bridge_status.fault")
        case .fallback:
            return presentation.text("state.bridge_status.fallback")
        case .safe where snapshot.controlSource == .fanpilotNative:
            return presentation.text("state.bridge_status.native_active")
        case .safe:
            return presentation.text("state.bridge_status.native_ready")
        case .reducedFunction where bridgeHealth.mode == .native:
            return presentation.text("state.bridge_status.native_ready")
        case .reducedFunction:
            return presentation.text("state.bridge_status.dry_run")
        }
    }

    var controlAvailabilityText: String {
        switch capability.hardwareSupportTier {
        case .verifiedNative where capability.supportsFanControl:
            return presentation.text(
                "status.control_availability.native",
                replacements: [
                    "mode": presentation.controlMode(config.preferredMode),
                    "bridge": presentation.bridgeMode(bridgeHealth.mode),
                ]
            )
        case .verifiedNative:
            return presentation.text(
                "status.control_availability.privilege_limited",
                replacements: [
                    "bridge": presentation.bridgeMode(bridgeHealth.mode),
                    "safety": presentation.safetyState(bridgeHealth.safetyState),
                ]
            )
        case .monitorOnly:
            return presentation.text(
                "status.control_availability.monitor_only",
                replacements: [
                    "support": presentation.hardwareSupport(capability.hardwareSupportTier),
                ]
            )
        case .unsupported:
            return presentation.text(
                "status.control_availability.unsupported",
                replacements: [
                    "support": presentation.hardwareSupport(capability.hardwareSupportTier),
                ]
            )
        }
    }

    var bridgePrivilegeText: String {
        bridgeHealth.isPrivileged
            ? presentation.text("status.bridge_privilege.privileged")
            : presentation.text("status.bridge_privilege.unprivileged")
    }

    var settingsWindowTitle: String {
        presentation.text("window.settings_title")
    }

    var canAttemptDaemonRegistration: Bool {
        !legacyDaemonInstallActive && isInstalledInApplicationsDirectory && currentTeamIdentifier != nil
    }

    var canConnectNormalEnvironment: Bool {
        !isNormalEnvironmentActionInFlight
            && isBundleReadyForNormalEnvironment
            && isInstalledInApplicationsDirectory
            && currentTeamIdentifier != nil
            && normalEnvironmentKind != .connected
    }

    var canCleanupLegacyDevelopmentArtifacts: Bool {
        !isNormalEnvironmentActionInFlight && legacyDaemonInstallActive
    }

    var shouldOfferLoginItemsApproval: Bool {
        daemonService.status == .requiresApproval || normalEnvironmentKind == .approvalRequired
    }

    var isNormalEnvironmentConnected: Bool {
        normalEnvironmentKind == .connected
    }

    var canWriteFanTargets: Bool {
        controlCommandBlockedReason == nil
    }

    var menuBarDisplayText: String? {
        switch config.preferredMenuBarDisplay {
        case .iconOnly:
            return nil
        case .iconAndHighestTemperature:
            if let peak = snapshot.highestTemperatureCelsius {
                return presentation.formattedTemperature(peak)
            }
            return "--"
        case .iconAndPrimaryFanRPM:
            if let fan = snapshot.fans.first {
                return presentation.formattedRPM(fan.currentRPM)
            }
            return "--"
        }
    }

    var menuBarIconAssetName: String {
        switch config.preferredMenuBarIconStyle {
        case .fan:
            "MenuBarFan"
        case .gauge:
            "MenuBarGauge"
        case .thermometer:
            "MenuBarThermometer"
        }
    }

    var diagnosticsNotes: [String] {
        let combined = capability.notes + snapshot.notes + bridgeHealth.notes + auditTrail.prefix(5).map(\.detail)
        return Array(NSOrderedSet(array: combined)) as? [String] ?? combined
    }

    func start() {
        guard refreshTask == nil else { return }
        syncLocalization()
        refreshServiceManagementState()

        refreshTask = Task {
            await loadInitialState()

            while !Task.isCancelled {
                await refresh()
                try? await Task.sleep(for: .seconds(max(2, config.sampleIntervalSeconds)))
            }
        }
    }

    func stop() {
        refreshTask?.cancel()
        refreshTask = nil
    }

    func refresh() async {
        syncLocalization()
        isLoading = true
        defer { isLoading = false }

        do {
            let capability = try await liveClient.fetchCapabilities()
            let snapshot = try await liveClient.fetchSnapshot()
            let bridgeHealth = try await liveClient.fetchBridgeHealth()
            let auditTrail = try await liveClient.fetchControlAuditTrail()
            let config = try await liveClient.fetchConfig()

            self.capability = capability
            self.snapshot = snapshot
            self.bridgeHealth = bridgeHealth
            self.auditTrail = auditTrail
            self.config = config
            syncLocalization()
            self.connectionState = presentation.text("state.connection.live_xpc")
            self.isUsingMockData = false
            self.lastError = nil
            self.syncManualDraft()
        } catch {
            logger.debug("XPC 刷新失败：\(error.localizedDescription)")
            self.capability = MockDataFactory.capabilityState()
            self.snapshot = MockDataFactory.snapshot(mode: config.preferredMode)
            self.bridgeHealth = MockDataFactory.dryRunBridgeHealth()
            self.auditTrail = []
            self.connectionState = presentation.text("state.connection.mock_preview")
            self.isUsingMockData = true
            self.lastError = presentation.text(
                "error.xpc_refresh_failed",
                replacements: ["detail": error.localizedDescription]
            )
            self.syncManualDraft()
        }

        refreshServiceManagementState()
        refreshRuntimeDiagnostics()
    }

    func applyMode(_ mode: ControlMode) {
        if let blockedReason = controlCommandBlockedReason {
            lastError = blockedReason
            lastControlResultState = presentation.text("state.control_result.failed")
            lastControlResultHint = blockedReason
            return
        }

        let targets = mode == .manual ? buildManualTargets(rpm: Int(manualRPM.rounded())) : config.manualTargets
        let nextConfig = makeConfig(preferredMode: mode, manualTargets: targets)
        syncLocalization()

        Task {
            do {
                lastError = nil
                lastControlResultState = presentation.text("state.control_result.pending")
                lastControlResultHint = presentation.text("hint.control_result.pending")
                try await pushControlConfig(nextConfig)
                await verifyControlApplication(expectedMode: mode, expectedTargets: targets)
            } catch {
                lastError = presentation.text(
                    "error.mode_switch_failed",
                    replacements: ["detail": error.localizedDescription]
                )
                lastControlResultState = presentation.text("state.control_result.failed")
                lastControlResultHint = error.localizedDescription
            }
        }
    }

    func restoreSystemControl() {
        if let blockedReason = controlCommandBlockedReason {
            lastError = blockedReason
            lastControlResultState = presentation.text("state.control_result.failed")
            lastControlResultHint = blockedReason
            return
        }

        Task {
            do {
                lastError = nil
                lastControlResultState = presentation.text("state.control_result.pending")
                lastControlResultHint = presentation.text("hint.control_result.pending")
                try await liveClient.restoreSystemControl()
                let nextConfig = makeConfig(preferredMode: .systemAuto)
                try await saveLocalConfig(nextConfig)
                config = nextConfig
                await refresh()
                if snapshot.controlSource == .system {
                    lastControlResultState = presentation.text("state.control_result.applied")
                    lastControlResultHint = presentation.text("hint.control_result.applied")
                } else {
                    let detail = presentation.text("hint.control_result.system_not_restored")
                    lastError = detail
                    lastControlResultState = presentation.text("state.control_result.failed")
                    lastControlResultHint = detail
                }
            } catch {
                lastError = presentation.text(
                    "error.restore_system_failed",
                    replacements: ["detail": error.localizedDescription]
                )
                lastControlResultState = presentation.text("state.control_result.failed")
                lastControlResultHint = error.localizedDescription
            }
        }
    }

    func updateSampleInterval(_ value: Double) {
        let nextConfig = makeConfig(sampleIntervalSeconds: value)
        config = nextConfig
        syncLocalization()

        Task {
            try? await persistPreferenceConfig(nextConfig)
        }
    }

    func toggleDiagnostics(_ enabled: Bool) {
        let nextConfig = makeConfig(diagnosticsEnabled: enabled)
        config = nextConfig
        syncLocalization()

        Task {
            try? await persistPreferenceConfig(nextConfig)
        }
    }

    func toggleLaunchAtLogin(_ enabled: Bool) {
        let nextConfig = makeConfig(launchAtLogin: enabled)
        config = nextConfig
        syncLocalization()

        Task {
            await updateLaunchAtLoginRegistration(enabled: enabled)
            try? await persistPreferenceConfig(nextConfig)
            refreshServiceManagementState()
        }
    }

    func updatePreferredLanguage(_ language: AppLanguage) {
        let nextConfig = makeConfig(preferredLanguage: language)
        config = nextConfig
        syncLocalization()
        capability = MockDataFactory.capabilityState()
        snapshot = MockDataFactory.snapshot(mode: config.preferredMode)
        refreshServiceManagementState()
        syncManualDraft()

        Task {
            do {
                try await persistPreferenceConfig(nextConfig)
                await refresh()
            } catch {
                lastError = presentation.text(
                    "error.language_update_failed",
                    replacements: ["detail": error.localizedDescription]
                )
            }
        }
    }

    func updatePreferredThemeMode(_ mode: AppThemeMode) {
        let nextConfig = makeConfig(preferredThemeMode: mode)
        config = nextConfig
        systemPresentationRevision &+= 1

        Task {
            do {
                try await persistPreferenceConfig(nextConfig)
            } catch {
                lastError = presentation.text(
                    "error.theme_update_failed",
                    replacements: ["detail": error.localizedDescription]
                )
            }
        }
    }

    func updatePreferredThemeVariant(_ variant: AppThemeVariant) {
        let nextConfig = makeConfig(preferredThemeVariant: variant)
        config = nextConfig
        systemPresentationRevision &+= 1

        Task {
            do {
                try await persistPreferenceConfig(nextConfig)
            } catch {
                lastError = presentation.text(
                    "error.theme_update_failed",
                    replacements: ["detail": error.localizedDescription]
                )
            }
        }
    }

    func updatePreferredMenuBarDisplay(_ mode: MenuBarDisplayMode) {
        let nextConfig = makeConfig(preferredMenuBarDisplay: mode)
        config = nextConfig

        Task {
            try? await persistPreferenceConfig(nextConfig)
        }
    }

    func updatePreferredMenuBarIconStyle(_ style: MenuBarIconStyle) {
        let nextConfig = makeConfig(preferredMenuBarIconStyle: style)
        config = nextConfig

        Task {
            try? await persistPreferenceConfig(nextConfig)
        }
    }

    func refreshNow() {
        Task {
            await refresh()
        }
    }

    func handleApplicationDidBecomeActive() {
        let followsSystemLanguage = config.preferredLanguage == .system
        let followsSystemAppearance = config.preferredThemeMode == .system
        refreshServiceManagementState()

        if followsSystemLanguage || followsSystemAppearance {
            syncLocalization()
            systemPresentationRevision &+= 1
        }

        if isUsingMockData, followsSystemLanguage {
            capability = MockDataFactory.capabilityState()
            snapshot = MockDataFactory.snapshot(mode: config.preferredMode)
            bridgeHealth = MockDataFactory.dryRunBridgeHealth()
            syncManualDraft()
        }

        if followsSystemLanguage || shouldContinueNormalEnvironmentVerification {
            Task {
                await refresh()
            }
        }
    }

    func connectNormalEnvironment() {
        guard !isNormalEnvironmentActionInFlight else { return }

        Task {
            await performNormalEnvironmentConnection()
        }
    }

    func cleanupLegacyDevelopmentArtifacts() {
        guard canCleanupLegacyDevelopmentArtifacts else { return }

        Task {
            isNormalEnvironmentActionInFlight = true
            normalEnvironmentActionState = presentation.text("state.normal_environment_action.cleaning_legacy")
            defer {
                isNormalEnvironmentActionInFlight = false
                refreshServiceManagementState()
            }

            do {
                try await removeLegacyDevelopmentArtifacts()
                lastError = nil
                normalEnvironmentActionState = presentation.text("state.normal_environment_action.completed")
            } catch {
                lastError = presentation.text(
                    "error.legacy_cleanup_failed",
                    replacements: ["detail": error.localizedDescription]
                )
                normalEnvironmentActionState = presentation.text("state.normal_environment_action.failed")
            }
        }
    }

    func registerDaemon() {
        connectNormalEnvironment()
    }

    func unregisterDaemon() {
        Task {
            do {
                try await daemonService.unregister()
                lastError = nil
            } catch {
                lastError = presentation.text(
                    "error.daemon_unregister_failed",
                    replacements: ["detail": error.localizedDescription]
                )
            }

            refreshServiceManagementState()
        }
    }

    func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    func applyManualRPM() {
        let targets = buildManualTargets(rpm: Int(manualRPM.rounded()))
        guard !targets.isEmpty else {
            lastError = presentation.text("error.manual_targets_unavailable")
            return
        }

        if let blockedReason = controlCommandBlockedReason {
            lastError = blockedReason
            lastControlResultState = presentation.text("state.control_result.failed")
            lastControlResultHint = blockedReason
            return
        }

        let nextConfig = makeConfig(preferredMode: .manual, manualTargets: targets)
        syncLocalization()

        Task {
            do {
                lastError = nil
                lastControlResultState = presentation.text("state.control_result.pending")
                lastControlResultHint = presentation.text("hint.control_result.pending")
                try await pushControlConfig(nextConfig)
                await verifyControlApplication(expectedMode: .manual, expectedTargets: targets)
            } catch {
                lastError = presentation.text(
                    "error.manual_apply_failed",
                    replacements: ["detail": error.localizedDescription]
                )
                lastControlResultState = presentation.text("state.control_result.failed")
                lastControlResultHint = error.localizedDescription
            }
        }
    }

    private func loadInitialState() async {
        config = await configStore.load()
        syncLocalization()
        capability = MockDataFactory.capabilityState()
        snapshot = MockDataFactory.snapshot(mode: config.preferredMode)
        syncManualDraft()
        await refresh()
    }

    private func persistPreferenceConfig(_ newConfig: AppConfig) async throws {
        syncLocalization()
        try await saveLocalConfig(newConfig)

        do {
            try await liveClient.updateConfig(newConfig)
        } catch {
            logger.debug("配置未同步到 daemon：\(error.localizedDescription)")
        }
    }

    private func saveLocalConfig(_ newConfig: AppConfig) async throws {
        try await configStore.save(newConfig)
        config = newConfig
        syncLocalization()
    }

    private func pushControlConfig(_ newConfig: AppConfig) async throws {
        try await liveClient.updateConfig(newConfig)
        try await saveLocalConfig(newConfig)
        await refresh()
    }

    private func verifyControlApplication(expectedMode: ControlMode, expectedTargets: [ManualFanTarget]) async {
        try? await Task.sleep(for: .milliseconds(450))
        await refresh()

        switch expectedMode {
        case .manual:
            let auditTargets = auditTrail.first?.appliedTargets ?? [:]
            let verifiedTargets = expectedTargets.allSatisfy { target in
                auditTargets[target.fanID] == target.value
            }

            if snapshot.controlSource == .fanpilotNative && verifiedTargets {
                lastControlResultState = presentation.text("state.control_result.applied")
                lastControlResultHint = presentation.text("hint.control_result.applied")
            } else {
                let detail = presentation.text("hint.control_result.not_verified")
                lastError = detail
                lastControlResultState = presentation.text("state.control_result.failed")
                lastControlResultHint = detail
            }
        case .smartAuto:
            if snapshot.controlSource == .fanpilotNative || bridgeHealth.mode == .native {
                lastControlResultState = presentation.text("state.control_result.applied")
                lastControlResultHint = presentation.text("hint.control_result.applied")
            } else {
                let detail = presentation.text("hint.control_result.not_verified")
                lastError = detail
                lastControlResultState = presentation.text("state.control_result.failed")
                lastControlResultHint = detail
            }
        case .systemAuto:
            if snapshot.controlSource == .system {
                lastControlResultState = presentation.text("state.control_result.applied")
                lastControlResultHint = presentation.text("hint.control_result.applied")
            } else {
                let detail = presentation.text("hint.control_result.system_not_restored")
                lastError = detail
                lastControlResultState = presentation.text("state.control_result.failed")
                lastControlResultHint = detail
            }
        }
    }

    private func updateLaunchAtLoginRegistration(enabled: Bool) async {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try await SMAppService.mainApp.unregister()
            }
        } catch {
            logger.debug("登录项更新失败：\(error.localizedDescription)")
            lastError = presentation.text(
                "error.login_item_update_failed",
                replacements: ["detail": error.localizedDescription]
            )
        }

        refreshServiceManagementState()
    }

    private func buildManualTargets(rpm: Int) -> [ManualFanTarget] {
        let fans = capability.controllableFans.isEmpty ? MockDataFactory.capabilityState().controllableFans : capability.controllableFans

        return fans.map { fan in
            let clamped = min(max(rpm, fan.minimumRPM), fan.maximumRPM)
            return ManualFanTarget(fanID: fan.id, mode: .fixedRPM, value: clamped)
        }
    }

    private func syncManualDraft() {
        if let target = config.manualTargets.first {
            manualRPM = Double(target.value)
            return
        }

        if let currentFan = snapshot.fans.first {
            manualRPM = Double(currentFan.targetRPM ?? currentFan.currentRPM)
            return
        }

        if let fan = capability.controllableFans.first {
            manualRPM = Double(fan.minimumRPM)
        }
    }

    private var controlCommandBlockedReason: String? {
        guard isNormalEnvironmentConnected else {
            return normalEnvironmentHint
        }

        guard capability.hardwareSupportTier.allowsNativeControl else {
            return presentation.text("hint.native_write.monitor_only")
        }

        guard capability.supportsFanControl else {
            return presentation.text("hint.native_write.monitor_only")
        }

        guard !isUsingMockData else {
            return presentation.text("hint.native_write.preview")
        }

        guard bridgeHealth.mode == .native else {
            return presentation.text("hint.native_write.dry_run")
        }

        guard bridgeHealth.isPrivileged else {
            return presentation.text("hint.native_write.unprivileged")
        }

        return nil
    }

    private func refreshRuntimeDiagnostics() {
        switch daemonService.status {
        case .enabled:
            daemonRuntimeKind = isUsingMockData ? .serviceUnavailable : .running
        case .requiresApproval:
            daemonRuntimeKind = .requiresApproval
        case .notRegistered:
            daemonRuntimeKind = legacyDaemonInstallActive
                ? (isUsingMockData ? .legacyResidual : .legacyRunning)
                : .notRegistered
        case .notFound:
            daemonRuntimeKind = legacyDaemonInstallActive
                ? (isUsingMockData ? .legacyResidual : .legacyRunning)
                : .notFound
        @unknown default:
            daemonRuntimeKind = legacyDaemonInstallActive
                ? (isUsingMockData ? .legacyResidual : .legacyRunning)
                : .unknown
        }

        refreshNormalEnvironmentState()

        switch daemonRuntimeKind {
        case .running:
            daemonRuntimeState = presentation.text("state.daemon_runtime.running")
            daemonRuntimeHint = presentation.text("hint.daemon_runtime.running")
        case .serviceUnavailable:
            daemonRuntimeState = presentation.text("state.daemon_runtime.unreachable")
            daemonRuntimeHint = presentation.text("hint.daemon_runtime.unreachable")
        case .requiresApproval:
            daemonRuntimeState = presentation.text("state.daemon_runtime.requires_approval")
            daemonRuntimeHint = presentation.text("hint.daemon_runtime.requires_approval")
        case .notRegistered:
            daemonRuntimeState = presentation.text("state.daemon_runtime.not_registered")
            daemonRuntimeHint = presentation.text("hint.daemon_runtime.not_registered")
        case .notFound:
            daemonRuntimeState = presentation.text("state.daemon_runtime.not_found")
            daemonRuntimeHint = presentation.text("hint.daemon_runtime.not_found")
        case .legacyRunning:
            daemonRuntimeState = presentation.text("state.daemon_runtime.legacy_running")
            daemonRuntimeHint = presentation.text("hint.daemon_runtime.legacy_running")
        case .legacyResidual:
            daemonRuntimeState = presentation.text("state.daemon_runtime.legacy_residual")
            daemonRuntimeHint = presentation.text("hint.daemon_runtime.legacy_residual")
        case .unknown:
            daemonRuntimeState = presentation.text("state.daemon_runtime.unreachable")
            daemonRuntimeHint = presentation.text("hint.daemon_runtime.unreachable")
        }

        if !capability.hardwareSupportTier.allowsNativeControl {
            nativeWriteState = presentation.text("state.native_write.monitor_only")
            nativeWriteHint = presentation.text("hint.native_write.monitor_only")
        } else if isUsingMockData {
            nativeWriteState = presentation.text("state.native_write.preview")
            nativeWriteHint = presentation.text("hint.native_write.preview")
        } else if bridgeHealth.mode != .native {
            nativeWriteState = presentation.text("state.native_write.dry_run")
            nativeWriteHint = presentation.text("hint.native_write.dry_run")
        } else if !bridgeHealth.isPrivileged {
            nativeWriteState = presentation.text("state.native_write.unprivileged")
            nativeWriteHint = presentation.text("hint.native_write.unprivileged")
        } else {
            nativeWriteState = presentation.text("state.native_write.ready")
            nativeWriteHint = presentation.text("hint.native_write.ready")
        }

        if let lastError {
            lastControlResultState = presentation.text("state.control_result.failed")
            lastControlResultHint = lastError
        } else if let latestAudit = auditTrail.first, latestAudit.controlSource == .fanpilotNative, !latestAudit.appliedTargets.isEmpty {
            lastControlResultState = presentation.text("state.control_result.applied")
            lastControlResultHint = presentation.text("hint.control_result.applied")
        } else if config.preferredMode == .systemAuto, snapshot.controlSource == .system {
            lastControlResultState = presentation.text("state.control_result.applied")
            lastControlResultHint = presentation.text("hint.control_result.applied")
        } else if auditTrail.isEmpty {
            lastControlResultState = presentation.text("state.control_result.idle")
            lastControlResultHint = presentation.text("hint.control_result.idle")
        }

        if normalEnvironmentKind == .connected {
            shouldContinueNormalEnvironmentVerification = false
            if isNormalEnvironmentActionInFlight {
                normalEnvironmentActionState = presentation.text("state.normal_environment_action.completed")
                isNormalEnvironmentActionInFlight = false
            }
        }
    }

    private func syncLocalization() {
        AppLocalization.setPreferredLanguage(config.preferredLanguage)
    }

    private func makeConfig(
        sampleIntervalSeconds: Double? = nil,
        preferredMode: ControlMode? = nil,
        smartAutoCurve: SmartAutoCurve? = nil,
        launchAtLogin: Bool? = nil,
        manualTargets: [ManualFanTarget]? = nil,
        diagnosticsEnabled: Bool? = nil,
        preferredLanguage: AppLanguage? = nil,
        preferredThemeMode: AppThemeMode? = nil,
        preferredThemeVariant: AppThemeVariant? = nil,
        preferredMenuBarDisplay: MenuBarDisplayMode? = nil,
        preferredMenuBarIconStyle: MenuBarIconStyle? = nil
    ) -> AppConfig {
        AppConfig(
            sampleIntervalSeconds: sampleIntervalSeconds ?? config.sampleIntervalSeconds,
            preferredMode: preferredMode ?? config.preferredMode,
            smartAutoCurve: smartAutoCurve ?? config.smartAutoCurve,
            launchAtLogin: launchAtLogin ?? config.launchAtLogin,
            manualTargets: manualTargets ?? config.manualTargets,
            diagnosticsEnabled: diagnosticsEnabled ?? config.diagnosticsEnabled,
            preferredLanguage: preferredLanguage ?? config.preferredLanguage,
            preferredThemeMode: preferredThemeMode ?? config.preferredThemeMode,
            preferredThemeVariant: preferredThemeVariant ?? config.preferredThemeVariant,
            preferredMenuBarDisplay: preferredMenuBarDisplay ?? config.preferredMenuBarDisplay,
            preferredMenuBarIconStyle: preferredMenuBarIconStyle ?? config.preferredMenuBarIconStyle
        )
    }

    private func refreshServiceManagementState() {
        legacyDaemonInstallActive = isLegacyDaemonInstallPresent()

        switch daemonService.status {
        case .enabled, .requiresApproval:
            daemonRegistrationState = daemonService.status.displayText(presentation)
            daemonRegistrationHint = daemonService.status.hintText(presentation)
        default:
            if legacyDaemonInstallActive {
                if isUsingMockData {
                    daemonRegistrationState = presentation.text("state.daemon.dev_residual")
                    daemonRegistrationHint = presentation.text("hint.daemon.dev_residual")
                } else {
                    daemonRegistrationState = presentation.text("state.daemon.dev_enabled")
                    daemonRegistrationHint = presentation.text("hint.daemon.dev_enabled")
                }
            } else {
                daemonRegistrationState = daemonService.status.displayText(presentation)
                daemonRegistrationHint = daemonService.status.hintText(presentation)
            }
        }

        launchAtLoginState = SMAppService.mainApp.status.displayText(presentation)
        refreshLocalRuntimeState(legacyInstallActive: legacyDaemonInstallActive)
        refreshRuntimeDiagnostics()
    }

    private func attemptAutomaticDaemonRegistrationIfNeeded() async {
        refreshServiceManagementState()

        guard !hasAttemptedAutomaticDaemonRegistration else { return }
        guard !isLegacyDaemonInstallPresent() else { return }
        guard canAttemptDaemonRegistration else { return }
        guard daemonService.status == .notRegistered else { return }

        hasAttemptedAutomaticDaemonRegistration = true

        do {
            try daemonService.register()
            lastError = nil
            refreshServiceManagementState()
        } catch {
            logger.debug("自动注册后台服务失败：\(error.localizedDescription)")
            lastError = presentation.text(
                "error.daemon_auto_register_failed",
                replacements: ["detail": error.localizedDescription]
            )
        }
    }

    private func refreshLocalRuntimeState(legacyInstallActive: Bool) {
        let bundleURL = Bundle.main.bundleURL.resolvingSymlinksInPath()
        appBundlePath = bundleURL.path

        if bundleURL.path.hasPrefix("/Applications/") {
            isInstalledInApplicationsDirectory = true
            installState = presentation.text("state.install.applications")
            installHint = presentation.text("hint.install.applications")
        } else if bundleURL.path.contains("/.derived-data/") {
            isInstalledInApplicationsDirectory = false
            installState = presentation.text("state.install.development_directory")
            installHint = presentation.text("hint.install.development_directory")
        } else {
            isInstalledInApplicationsDirectory = false
            installState = presentation.text("state.install.not_installed")
            installHint = presentation.text("hint.install.not_installed")
        }

        let signature = LocalCodeSignatureInfo.inspect(bundleURL: bundleURL)
        signingState = signature.displayText(using: presentation)
        signingHint = signature.hintText(using: presentation)
        currentTeamIdentifier = signature.teamIdentifier
        signingTeamState = signature.teamIdentifier ?? presentation.text("state.team.unbound")
        isBundleReadyForNormalEnvironment = isNormalEnvironmentBundlePresent(bundleURL: bundleURL)

        if daemonService.status == .enabled, !isUsingMockData {
            readinessState = presentation.text("state.readiness.ready")
            readinessHint = presentation.text("hint.normal_environment.connected")
        } else if daemonService.status == .requiresApproval {
            readinessState = presentation.text("state.readiness.ready")
            readinessHint = presentation.text("hint.normal_environment.approval_required")
        } else if legacyInstallActive {
            if isUsingMockData {
                readinessState = presentation.text("state.readiness.dev_pending")
                readinessHint = presentation.text("hint.readiness.dev_pending")
            } else {
                readinessState = presentation.text("state.readiness.dev_running")
                readinessHint = presentation.text("hint.readiness.dev_running")
            }
        } else if isInstalledInApplicationsDirectory, signature.teamIdentifier != nil {
            readinessState = presentation.text("state.readiness.ready")
            readinessHint = presentation.text("hint.readiness.ready")
        } else if signature.teamIdentifier == nil {
            readinessState = presentation.text("state.readiness.missing_signing")
            readinessHint = presentation.text("hint.readiness.missing_signing")
        } else {
            readinessState = presentation.text("state.readiness.waiting_install")
            readinessHint = presentation.text("hint.readiness.waiting_install")
        }
    }

    private func refreshNormalEnvironmentState() {
        if !isBundleReadyForNormalEnvironment {
            normalEnvironmentKind = .bundleIncomplete
        } else if currentTeamIdentifier == nil {
            normalEnvironmentKind = .signingRequired
        } else if !isInstalledInApplicationsDirectory {
            normalEnvironmentKind = .installRequired
        } else {
            switch daemonService.status {
            case .enabled:
                normalEnvironmentKind = isUsingMockData ? .runtimeUnreachable : .connected
            case .requiresApproval:
                normalEnvironmentKind = .approvalRequired
            case .notRegistered, .notFound:
                normalEnvironmentKind = legacyDaemonInstallActive ? .legacyResidual : .readyToRegister
            @unknown default:
                normalEnvironmentKind = legacyDaemonInstallActive ? .legacyResidual : .runtimeUnreachable
            }
        }

        switch normalEnvironmentKind {
        case .connected:
            normalEnvironmentState = presentation.text("state.normal_environment.connected")
            normalEnvironmentHint = presentation.text("hint.normal_environment.connected")
        case .readyToRegister:
            normalEnvironmentState = presentation.text("state.normal_environment.ready_to_register")
            normalEnvironmentHint = presentation.text("hint.normal_environment.ready_to_register")
        case .approvalRequired:
            normalEnvironmentState = presentation.text("state.normal_environment.approval_required")
            normalEnvironmentHint = presentation.text("hint.normal_environment.approval_required")
        case .runtimeUnreachable:
            normalEnvironmentState = presentation.text("state.normal_environment.runtime_unreachable")
            normalEnvironmentHint = presentation.text("hint.normal_environment.runtime_unreachable")
        case .legacyResidual:
            normalEnvironmentState = presentation.text("state.normal_environment.legacy_residual")
            normalEnvironmentHint = presentation.text("hint.normal_environment.legacy_residual")
        case .installRequired:
            normalEnvironmentState = presentation.text("state.normal_environment.install_required")
            normalEnvironmentHint = presentation.text("hint.normal_environment.install_required")
        case .signingRequired:
            normalEnvironmentState = presentation.text("state.normal_environment.signing_required")
            normalEnvironmentHint = presentation.text("hint.normal_environment.signing_required")
        case .bundleIncomplete:
            normalEnvironmentState = presentation.text("state.normal_environment.bundle_incomplete")
            normalEnvironmentHint = presentation.text("hint.normal_environment.bundle_incomplete")
        }
    }

    private func performNormalEnvironmentConnection() async {
        guard !isNormalEnvironmentActionInFlight else { return }
        isNormalEnvironmentActionInFlight = true
        shouldContinueNormalEnvironmentVerification = true
        lastError = nil
        normalEnvironmentActionState = presentation.text("state.normal_environment_action.checking_bundle")
        refreshServiceManagementState()

        defer {
            refreshServiceManagementState()
            if normalEnvironmentKind != .connected {
                shouldContinueNormalEnvironmentVerification = true
            }
            isNormalEnvironmentActionInFlight = false
        }

        guard isBundleReadyForNormalEnvironment else {
            lastError = normalEnvironmentHint
            normalEnvironmentActionState = presentation.text("state.normal_environment_action.failed")
            return
        }

        guard currentTeamIdentifier != nil else {
            lastError = normalEnvironmentHint
            normalEnvironmentActionState = presentation.text("state.normal_environment_action.failed")
            return
        }

        guard isInstalledInApplicationsDirectory else {
            lastError = normalEnvironmentHint
            normalEnvironmentActionState = presentation.text("state.normal_environment_action.failed")
            return
        }

        if legacyDaemonInstallActive {
            normalEnvironmentActionState = presentation.text("state.normal_environment_action.cleaning_legacy")
            do {
                try await removeLegacyDevelopmentArtifacts()
                refreshServiceManagementState()
            } catch {
                lastError = presentation.text(
                    "error.legacy_cleanup_failed",
                    replacements: ["detail": error.localizedDescription]
                )
                normalEnvironmentActionState = presentation.text("state.normal_environment_action.failed")
                return
            }
        }

        normalEnvironmentActionState = presentation.text("state.normal_environment_action.registering")
        do {
            try daemonService.register()
        } catch {
            lastError = presentation.text(
                "error.daemon_register_failed",
                replacements: ["detail": error.localizedDescription]
            )
            normalEnvironmentActionState = presentation.text("state.normal_environment_action.failed")
            refreshServiceManagementState()
            return
        }

        refreshServiceManagementState()
        if daemonService.status == .requiresApproval {
            normalEnvironmentActionState = presentation.text("state.normal_environment_action.waiting_approval")
            openLoginItemsSettings()
            return
        }

        normalEnvironmentActionState = presentation.text("state.normal_environment_action.verifying_xpc")
        for _ in 0..<8 {
            await refresh()
            refreshServiceManagementState()

            if normalEnvironmentKind == .connected {
                normalEnvironmentActionState = presentation.text("state.normal_environment_action.verifying_native_write")
                refreshRuntimeDiagnostics()
                normalEnvironmentActionState = presentation.text("state.normal_environment_action.completed")
                return
            }

            if daemonService.status == .requiresApproval {
                normalEnvironmentActionState = presentation.text("state.normal_environment_action.waiting_approval")
                openLoginItemsSettings()
                return
            }

            try? await Task.sleep(for: .seconds(1))
        }

        refreshServiceManagementState()
        if normalEnvironmentKind == .runtimeUnreachable {
            lastError = normalEnvironmentHint
        }
        normalEnvironmentActionState = presentation.text("state.normal_environment_action.failed")
    }

    private func removeLegacyDevelopmentArtifacts() async throws {
        let command = """
        set -e
        /bin/launchctl bootout system/com.combat.FanPilot.daemon >/dev/null 2>&1 || true
        /bin/rm -f \(Self.shellQuoted(Self.legacyDaemonToolPath)) \(Self.shellQuoted(Self.legacyDaemonPlistPath))
        """
        _ = try await runPrivilegedAppleScript(command)
    }

    private func runPrivilegedAppleScript(_ shellCommand: String) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            let process = Process()
            let outputPipe = Pipe()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            process.arguments = [
                "-e",
                "do shell script \(Self.appleScriptQuoted(shellCommand)) with administrator privileges"
            ]
            process.standardOutput = outputPipe
            process.standardError = outputPipe
            process.terminationHandler = { process in
                let data = outputPipe.fileHandleForReading.readDataToEndOfFile()
                let output = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if process.terminationStatus == 0 {
                    continuation.resume(returning: output)
                } else {
                    let description = output.isEmpty ? "Exit status \(process.terminationStatus)" : output
                    continuation.resume(
                        throwing: NSError(
                            domain: "FanPilot.PrivilegedShell",
                            code: Int(process.terminationStatus),
                            userInfo: [NSLocalizedDescriptionKey: description]
                        )
                    )
                }
            }

            do {
                try process.run()
            } catch {
                continuation.resume(throwing: error)
            }
        }
    }

    private func isLegacyDaemonInstallPresent() -> Bool {
        let fileManager = FileManager.default
        return fileManager.isExecutableFile(atPath: Self.legacyDaemonToolPath)
            && fileManager.fileExists(atPath: Self.legacyDaemonPlistPath)
    }

    private func isNormalEnvironmentBundlePresent(bundleURL: URL) -> Bool {
        let fileManager = FileManager.default
        let daemonPath = bundleURL.appendingPathComponent(Self.embeddedDaemonRelativePath).path
        let plistPath = bundleURL.appendingPathComponent(Self.embeddedDaemonPlistRelativePath).path
        return fileManager.isExecutableFile(atPath: daemonPath)
            && fileManager.fileExists(atPath: plistPath)
    }

    private static func shellQuoted(_ value: String) -> String {
        "'\(value.replacingOccurrences(of: "'", with: "'\"'\"'"))'"
    }

    private static func appleScriptQuoted(_ value: String) -> String {
        let escaped = value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        return "\"\(escaped)\""
    }
}

private extension SMAppService.Status {
    func displayText(_ presentation: FanPilotPresentation) -> String {
        switch self {
        case .enabled:
            presentation.text("state.daemon.enabled")
        case .requiresApproval:
            presentation.text("state.daemon.requires_approval")
        case .notFound:
            presentation.text("state.daemon.not_found")
        case .notRegistered:
            presentation.text("state.daemon.not_registered")
        @unknown default:
            presentation.text("state.daemon.unknown")
        }
    }

    func hintText(_ presentation: FanPilotPresentation) -> String {
        switch self {
        case .enabled:
            presentation.text("hint.daemon.enabled")
        case .requiresApproval:
            presentation.text("hint.daemon.requires_approval")
        case .notFound:
            presentation.text("hint.daemon.not_found")
        case .notRegistered:
            presentation.text("hint.daemon.not_registered")
        @unknown default:
            presentation.text("hint.daemon.unknown")
        }
    }
}

private struct LocalCodeSignatureInfo {
    let teamIdentifier: String?
    let identifier: String?
    let isAdHoc: Bool
    let hasSignature: Bool

    func displayText(using presentation: FanPilotPresentation) -> String {
        if !hasSignature {
            return presentation.text("state.signing.none")
        }
        if let teamIdentifier {
            return presentation.text("state.signing.apple_development", replacements: ["team": teamIdentifier])
        }
        if isAdHoc {
            return presentation.text("state.signing.ad_hoc")
        }
        return presentation.text("state.signing.unknown_team")
    }

    func hintText(using presentation: FanPilotPresentation) -> String {
        if let teamIdentifier {
            return presentation.text("hint.signing.apple_development", replacements: ["team": teamIdentifier])
        }
        if isAdHoc {
            return presentation.text("hint.signing.ad_hoc")
        }
        if hasSignature {
            return presentation.text("hint.signing.unknown_team")
        }
        return presentation.text("hint.signing.none")
    }

    static func inspect(bundleURL: URL) -> LocalCodeSignatureInfo {
        var staticCode: SecStaticCode?
        let createStatus = SecStaticCodeCreateWithPath(bundleURL as CFURL, [], &staticCode)
        guard createStatus == errSecSuccess, let staticCode else {
            return LocalCodeSignatureInfo(teamIdentifier: nil, identifier: nil, isAdHoc: false, hasSignature: false)
        }

        var information: CFDictionary?
        let infoStatus = SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &information)
        guard infoStatus == errSecSuccess, let information = information as? [String: Any] else {
            return LocalCodeSignatureInfo(teamIdentifier: nil, identifier: nil, isAdHoc: false, hasSignature: false)
        }

        let teamIdentifier = information[kSecCodeInfoTeamIdentifier as String] as? String
        let identifier = information[kSecCodeInfoIdentifier as String] as? String
        let hasSignature = identifier != nil

        return LocalCodeSignatureInfo(
            teamIdentifier: teamIdentifier,
            identifier: identifier,
            isAdHoc: hasSignature && teamIdentifier == nil,
            hasSignature: hasSignature
        )
    }
}
