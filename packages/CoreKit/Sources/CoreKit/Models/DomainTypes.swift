import Foundation

public enum AppLanguage: String, Codable, CaseIterable, Sendable {
    case system
    case zhHans = "zh-Hans"
    case english = "en"
    case japanese = "ja"
}

public enum AppThemeMode: String, Codable, CaseIterable, Sendable {
    case system
    case light
    case dark
}

public enum AppThemeVariant: String, Codable, CaseIterable, Sendable {
    case `default`
    case classicBlue = "classic_blue"
    case graphite
}

public enum MenuBarDisplayMode: String, Codable, CaseIterable, Sendable {
    case iconOnly = "icon_only"
    case iconAndHighestTemperature = "icon_and_highest_temperature"
    case iconAndPrimaryFanRPM = "icon_and_primary_fan_rpm"
}

public enum MenuBarIconStyle: String, Codable, CaseIterable, Sendable {
    case fan
    case gauge
    case thermometer
}

public enum ControlMode: String, Codable, CaseIterable, Sendable {
    case systemAuto = "system_auto"
    case smartAuto = "smart_auto"
    case manual

    public var displayName: String {
        switch self {
        case .systemAuto:
            "System Auto"
        case .smartAuto:
            "Smart Auto"
        case .manual:
            "Manual"
        }
    }
}

public enum FanTargetMode: String, Codable, CaseIterable, Sendable {
    case fixedRPM = "fixed_rpm"
    case fixedPercent = "fixed_percent"
}

public enum BridgeMode: String, Codable, CaseIterable, Sendable {
    case dryRun = "dry_run"
    case native

    public var displayName: String {
        switch self {
        case .dryRun:
            "Dry Run"
        case .native:
            "Native"
        }
    }
}

public enum ControlSafetyState: String, Codable, CaseIterable, Sendable {
    case safe
    case reducedFunction = "reduced_function"
    case fallback
    case fault

    public var displayName: String {
        switch self {
        case .safe:
            "安全"
        case .reducedFunction:
            "降级"
        case .fallback:
            "已回退"
        case .fault:
            "故障"
        }
    }
}

public enum ControlSource: String, Codable, CaseIterable, Sendable {
    case system
    case fanpilotNative = "fanpilot_native"

    public var displayName: String {
        switch self {
        case .system:
            "System"
        case .fanpilotNative:
            "FanPilot Native"
        }
    }
}

public enum FanWriteIntent: String, Codable, CaseIterable, Sendable {
    case restore
    case setRPM = "set_rpm"
}

public enum HardwareSupportTier: String, Codable, CaseIterable, Sendable {
    case verifiedNative = "verified_native"
    case monitorOnly = "monitor_only"
    case unsupported

    public var allowsNativeControl: Bool {
        self == .verifiedNative
    }
}

public enum ThermalPressureLevel: String, Codable, CaseIterable, Sendable {
    case nominal
    case fair
    case serious
    case critical
    case unknown

    public var displayName: String {
        switch self {
        case .nominal:
            "正常"
        case .fair:
            "轻度升温"
        case .serious:
            "高热压力"
        case .critical:
            "临界高温"
        case .unknown:
            "未知"
        }
    }
}

public enum ThermalSeverity: String, Codable, CaseIterable, Sendable {
    case normal
    case warm
    case warning
    case danger

    public var displayName: String {
        switch self {
        case .normal:
            "正常"
        case .warm:
            "升温"
        case .warning:
            "警告"
        case .danger:
            "危险"
        }
    }
}

public struct TemperatureReading: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let label: String
    public let celsius: Double
    public let source: String

    public init(id: String, label: String, celsius: Double, source: String) {
        self.id = id
        self.label = label
        self.celsius = celsius
        self.source = source
    }
}

public struct FanStatus: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let label: String
    public let currentRPM: Int
    public let minimumRPM: Int
    public let maximumRPM: Int
    public let targetRPM: Int?

    public init(
        id: String,
        label: String,
        currentRPM: Int,
        minimumRPM: Int,
        maximumRPM: Int,
        targetRPM: Int? = nil
    ) {
        self.id = id
        self.label = label
        self.currentRPM = currentRPM
        self.minimumRPM = minimumRPM
        self.maximumRPM = maximumRPM
        self.targetRPM = targetRPM
    }
}

public struct SensorCapability: Codable, Hashable, Sendable {
    public let id: String
    public let label: String
    public let isWritable: Bool

    public init(id: String, label: String, isWritable: Bool) {
        self.id = id
        self.label = label
        self.isWritable = isWritable
    }
}

public struct FanCapability: Codable, Hashable, Sendable {
    public let id: String
    public let label: String
    public let minimumRPM: Int
    public let maximumRPM: Int

    public init(id: String, label: String, minimumRPM: Int, maximumRPM: Int) {
        self.id = id
        self.label = label
        self.minimumRPM = minimumRPM
        self.maximumRPM = maximumRPM
    }
}

public struct CapabilityState: Codable, Hashable, Sendable {
    public let modelIdentifier: String
    public let deviceDisplayName: String
    public let hardwareSupportTier: HardwareSupportTier
    public let bridgeMode: BridgeMode
    public let supportsFanControl: Bool
    public let supportsManualMode: Bool
    public let supportsSmartAuto: Bool
    public let controlSafetyState: ControlSafetyState
    public let supportedSensors: [SensorCapability]
    public let controllableFans: [FanCapability]
    public let notes: [String]

    public init(
        modelIdentifier: String,
        deviceDisplayName: String,
        hardwareSupportTier: HardwareSupportTier,
        bridgeMode: BridgeMode,
        supportsFanControl: Bool,
        supportsManualMode: Bool,
        supportsSmartAuto: Bool,
        controlSafetyState: ControlSafetyState,
        supportedSensors: [SensorCapability],
        controllableFans: [FanCapability],
        notes: [String]
    ) {
        self.modelIdentifier = modelIdentifier
        self.deviceDisplayName = deviceDisplayName
        self.hardwareSupportTier = hardwareSupportTier
        self.bridgeMode = bridgeMode
        self.supportsFanControl = supportsFanControl
        self.supportsManualMode = supportsManualMode
        self.supportsSmartAuto = supportsSmartAuto
        self.controlSafetyState = controlSafetyState
        self.supportedSensors = supportedSensors
        self.controllableFans = controllableFans
        self.notes = notes
    }

    public static let unsupported = CapabilityState(
        modelIdentifier: "unknown",
        deviceDisplayName: "Unsupported Mac",
        hardwareSupportTier: .unsupported,
        bridgeMode: .dryRun,
        supportsFanControl: false,
        supportsManualMode: false,
        supportsSmartAuto: false,
        controlSafetyState: .fault,
        supportedSensors: [],
        controllableFans: [],
        notes: ["当前环境尚未接入真实风扇写入。"]
    )
}

public struct BridgeHealthSnapshot: Codable, Hashable, Sendable {
    public let mode: BridgeMode
    public let safetyState: ControlSafetyState
    public let isPrivileged: Bool
    public let lastError: String?
    public let updatedAt: Date
    public let notes: [String]

    public init(
        mode: BridgeMode,
        safetyState: ControlSafetyState,
        isPrivileged: Bool,
        lastError: String?,
        updatedAt: Date,
        notes: [String]
    ) {
        self.mode = mode
        self.safetyState = safetyState
        self.isPrivileged = isPrivileged
        self.lastError = lastError
        self.updatedAt = updatedAt
        self.notes = notes
    }

    public static let dryRun = BridgeHealthSnapshot(
        mode: .dryRun,
        safetyState: .reducedFunction,
        isPrivileged: false,
        lastError: "当前进程不具备真实写扇权限。",
        updatedAt: .now,
        notes: ["风扇控制会停留在 dry-run。"]
    )
}

public struct ControlAuditEntry: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let timestamp: Date
    public let title: String
    public let detail: String
    public let safetyState: ControlSafetyState
    public let controlSource: ControlSource
    public let appliedTargets: [String: Int]

    public init(
        id: UUID = UUID(),
        timestamp: Date,
        title: String,
        detail: String,
        safetyState: ControlSafetyState,
        controlSource: ControlSource,
        appliedTargets: [String: Int]
    ) {
        self.id = id
        self.timestamp = timestamp
        self.title = title
        self.detail = detail
        self.safetyState = safetyState
        self.controlSource = controlSource
        self.appliedTargets = appliedTargets
    }
}

public struct ManualFanTarget: Codable, Hashable, Sendable {
    public let fanID: String
    public let mode: FanTargetMode
    public let value: Int

    public init(fanID: String, mode: FanTargetMode, value: Int) {
        self.fanID = fanID
        self.mode = mode
        self.value = value
    }
}

public struct SmartAutoCurve: Codable, Hashable, Sendable {
    public let coolThreshold: Double
    public let warmThreshold: Double
    public let hotThreshold: Double
    public let criticalThreshold: Double
    public let hysteresis: Double

    public init(
        coolThreshold: Double,
        warmThreshold: Double,
        hotThreshold: Double,
        criticalThreshold: Double,
        hysteresis: Double
    ) {
        self.coolThreshold = coolThreshold
        self.warmThreshold = warmThreshold
        self.hotThreshold = hotThreshold
        self.criticalThreshold = criticalThreshold
        self.hysteresis = hysteresis
    }

    public static let `default` = SmartAutoCurve(
        coolThreshold: 55,
        warmThreshold: 70,
        hotThreshold: 85,
        criticalThreshold: 92,
        hysteresis: 3
    )
}

public struct AppConfig: Codable, Hashable, Sendable {
    public let sampleIntervalSeconds: Double
    public let preferredMode: ControlMode
    public let smartAutoCurve: SmartAutoCurve
    public let launchAtLogin: Bool
    public let manualTargets: [ManualFanTarget]
    public let diagnosticsEnabled: Bool
    public let preferredLanguage: AppLanguage
    public let preferredThemeMode: AppThemeMode
    public let preferredThemeVariant: AppThemeVariant
    public let preferredMenuBarDisplay: MenuBarDisplayMode
    public let preferredMenuBarIconStyle: MenuBarIconStyle

    public init(
        sampleIntervalSeconds: Double,
        preferredMode: ControlMode,
        smartAutoCurve: SmartAutoCurve,
        launchAtLogin: Bool,
        manualTargets: [ManualFanTarget],
        diagnosticsEnabled: Bool,
        preferredLanguage: AppLanguage,
        preferredThemeMode: AppThemeMode,
        preferredThemeVariant: AppThemeVariant,
        preferredMenuBarDisplay: MenuBarDisplayMode,
        preferredMenuBarIconStyle: MenuBarIconStyle
    ) {
        self.sampleIntervalSeconds = sampleIntervalSeconds
        self.preferredMode = preferredMode
        self.smartAutoCurve = smartAutoCurve
        self.launchAtLogin = launchAtLogin
        self.manualTargets = manualTargets
        self.diagnosticsEnabled = diagnosticsEnabled
        self.preferredLanguage = preferredLanguage
        self.preferredThemeMode = preferredThemeMode
        self.preferredThemeVariant = preferredThemeVariant
        self.preferredMenuBarDisplay = preferredMenuBarDisplay
        self.preferredMenuBarIconStyle = preferredMenuBarIconStyle
    }

    public static let `default` = AppConfig(
        sampleIntervalSeconds: 5,
        preferredMode: .smartAuto,
        smartAutoCurve: .default,
        launchAtLogin: true,
        manualTargets: [],
        diagnosticsEnabled: true,
        preferredLanguage: .system,
        preferredThemeMode: .system,
        preferredThemeVariant: .default,
        preferredMenuBarDisplay: .iconAndHighestTemperature,
        preferredMenuBarIconStyle: .fan
    )

    enum CodingKeys: String, CodingKey {
        case sampleIntervalSeconds
        case preferredMode
        case smartAutoCurve
        case launchAtLogin
        case manualTargets
        case diagnosticsEnabled
        case preferredLanguage
        case preferredThemeMode
        case preferredThemeVariant
        case preferredMenuBarDisplay
        case preferredMenuBarIconStyle
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        sampleIntervalSeconds = try container.decodeIfPresent(Double.self, forKey: .sampleIntervalSeconds)
            ?? Self.default.sampleIntervalSeconds
        preferredMode = try container.decodeIfPresent(ControlMode.self, forKey: .preferredMode)
            ?? Self.default.preferredMode
        smartAutoCurve = try container.decodeIfPresent(SmartAutoCurve.self, forKey: .smartAutoCurve)
            ?? Self.default.smartAutoCurve
        launchAtLogin = try container.decodeIfPresent(Bool.self, forKey: .launchAtLogin)
            ?? Self.default.launchAtLogin
        manualTargets = try container.decodeIfPresent([ManualFanTarget].self, forKey: .manualTargets)
            ?? Self.default.manualTargets
        diagnosticsEnabled = try container.decodeIfPresent(Bool.self, forKey: .diagnosticsEnabled)
            ?? Self.default.diagnosticsEnabled
        preferredLanguage = try container.decodeIfPresent(AppLanguage.self, forKey: .preferredLanguage)
            ?? Self.default.preferredLanguage
        preferredThemeMode = try container.decodeIfPresent(AppThemeMode.self, forKey: .preferredThemeMode)
            ?? Self.default.preferredThemeMode
        preferredThemeVariant = try container.decodeIfPresent(AppThemeVariant.self, forKey: .preferredThemeVariant)
            ?? Self.default.preferredThemeVariant
        preferredMenuBarDisplay = try container.decodeIfPresent(MenuBarDisplayMode.self, forKey: .preferredMenuBarDisplay)
            ?? Self.default.preferredMenuBarDisplay
        preferredMenuBarIconStyle = try container.decodeIfPresent(MenuBarIconStyle.self, forKey: .preferredMenuBarIconStyle)
            ?? Self.default.preferredMenuBarIconStyle
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(sampleIntervalSeconds, forKey: .sampleIntervalSeconds)
        try container.encode(preferredMode, forKey: .preferredMode)
        try container.encode(smartAutoCurve, forKey: .smartAutoCurve)
        try container.encode(launchAtLogin, forKey: .launchAtLogin)
        try container.encode(manualTargets, forKey: .manualTargets)
        try container.encode(diagnosticsEnabled, forKey: .diagnosticsEnabled)
        try container.encode(preferredLanguage, forKey: .preferredLanguage)
        try container.encode(preferredThemeMode, forKey: .preferredThemeMode)
        try container.encode(preferredThemeVariant, forKey: .preferredThemeVariant)
        try container.encode(preferredMenuBarDisplay, forKey: .preferredMenuBarDisplay)
        try container.encode(preferredMenuBarIconStyle, forKey: .preferredMenuBarIconStyle)
    }
}

public struct ThermalSnapshot: Codable, Hashable, Sendable {
    public let modelIdentifier: String
    public let deviceName: String
    public let hardwareSupportTier: HardwareSupportTier
    public let timestamp: Date
    public let temperatures: [TemperatureReading]
    public let fans: [FanStatus]
    public let thermalPressure: ThermalPressureLevel
    public let controlSource: ControlSource
    public let bridgeHealth: BridgeHealthSnapshot
    public let notes: [String]

    public init(
        modelIdentifier: String,
        deviceName: String,
        hardwareSupportTier: HardwareSupportTier,
        timestamp: Date,
        temperatures: [TemperatureReading],
        fans: [FanStatus],
        thermalPressure: ThermalPressureLevel,
        controlSource: ControlSource,
        bridgeHealth: BridgeHealthSnapshot,
        notes: [String]
    ) {
        self.modelIdentifier = modelIdentifier
        self.deviceName = deviceName
        self.hardwareSupportTier = hardwareSupportTier
        self.timestamp = timestamp
        self.temperatures = temperatures
        self.fans = fans
        self.thermalPressure = thermalPressure
        self.controlSource = controlSource
        self.bridgeHealth = bridgeHealth
        self.notes = notes
    }

    public var highestTemperatureCelsius: Double? {
        temperatures.map(\.celsius).max()
    }

    public var severity: ThermalSeverity {
        ThermalSeverity(temperature: highestTemperatureCelsius, pressure: thermalPressure)
    }
}

public struct ControlDecision: Codable, Hashable, Sendable {
    public let mode: ControlMode
    public let shouldRestoreSystemControl: Bool
    public let writeIntent: FanWriteIntent
    public let rpmTargets: [String: Int]
    public let appliedTargets: [String: Int]
    public let fallbackTriggered: Bool
    public let reason: String

    public init(
        mode: ControlMode,
        shouldRestoreSystemControl: Bool,
        writeIntent: FanWriteIntent,
        rpmTargets: [String: Int],
        appliedTargets: [String: Int],
        fallbackTriggered: Bool,
        reason: String
    ) {
        self.mode = mode
        self.shouldRestoreSystemControl = shouldRestoreSystemControl
        self.writeIntent = writeIntent
        self.rpmTargets = rpmTargets
        self.appliedTargets = appliedTargets
        self.fallbackTriggered = fallbackTriggered
        self.reason = reason
    }

    public static func systemAuto(reason: String) -> ControlDecision {
        ControlDecision(
            mode: .systemAuto,
            shouldRestoreSystemControl: true,
            writeIntent: .restore,
            rpmTargets: [:],
            appliedTargets: [:],
            fallbackTriggered: false,
            reason: reason
        )
    }
}

public extension ThermalPressureLevel {
    init(processInfoState: ProcessInfo.ThermalState) {
        switch processInfoState {
        case .nominal:
            self = .nominal
        case .fair:
            self = .fair
        case .serious:
            self = .serious
        case .critical:
            self = .critical
        @unknown default:
            self = .unknown
        }
    }
}

public extension ThermalSeverity {
    init(temperature: Double?, pressure: ThermalPressureLevel) {
        let value = temperature ?? 0

        if pressure == .critical || value >= 92 {
            self = .danger
        } else if pressure == .serious || value >= 85 {
            self = .warning
        } else if pressure == .fair || value >= 70 {
            self = .warm
        } else {
            self = .normal
        }
    }
}
