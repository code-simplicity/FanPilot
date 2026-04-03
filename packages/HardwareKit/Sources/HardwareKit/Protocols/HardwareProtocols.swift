import Foundation
#if canImport(CoreKit)
import CoreKit
#endif

public struct SensorPayload: Sendable {
    public var temperatures: [TemperatureReading]
    public var fans: [FanStatus]
    public var thermalPressure: ThermalPressureLevel?
    public var notes: [String]

    public init(
        temperatures: [TemperatureReading] = [],
        fans: [FanStatus] = [],
        thermalPressure: ThermalPressureLevel? = nil,
        notes: [String] = []
    ) {
        self.temperatures = temperatures
        self.fans = fans
        self.thermalPressure = thermalPressure
        self.notes = notes
    }
}

public protocol SensorProvider: Sendable {
    var sourceIdentifier: String { get }
    func read() async throws -> SensorPayload
}

public protocol CapabilityProbe: Sendable {
    func probe() async -> CapabilityState
}

public protocol FanController: Sendable {
    func apply(decision: ControlDecision) async throws
    func restoreSystemAuto() async throws
}

public protocol NativeFanBridge: Sendable {
    func readFans() throws -> [NativeFanSnapshot]
    func setFanMode(_ mode: NativeFanMode, for fanID: String) throws
    func setTargetRPM(_ rpm: Int, for fanID: String) throws
    func restoreAutomaticControl() throws
    func healthSnapshot() -> BridgeHealthSnapshot
}

public protocol NativeSensorBridge: Sendable {
    func readTemperatures() throws -> [TemperatureReading]
}

public enum NativeFanMode: Int, Codable, Hashable, Sendable {
    case automatic = 0
    case forced = 1
}

public struct NativeFanSnapshot: Hashable, Sendable {
    public let fanID: String
    public let currentRPM: Int
    public let minimumRPM: Int
    public let maximumRPM: Int
    public let targetRPM: Int
    public let mode: NativeFanMode
    public let stateCode: Int

    public init(
        fanID: String,
        currentRPM: Int,
        minimumRPM: Int,
        maximumRPM: Int,
        targetRPM: Int,
        mode: NativeFanMode,
        stateCode: Int
    ) {
        self.fanID = fanID
        self.currentRPM = currentRPM
        self.minimumRPM = minimumRPM
        self.maximumRPM = maximumRPM
        self.targetRPM = targetRPM
        self.mode = mode
        self.stateCode = stateCode
    }
}

public struct FanKeySet: Codable, Hashable, Sendable {
    public let index: Int
    public let id: String
    public let label: String
    public let currentRPMKey: String
    public let minimumRPMKey: String
    public let maximumRPMKey: String
    public let targetRPMKey: String
    public let modeKey: String
    public let stateKey: String

    public init(
        index: Int,
        id: String,
        label: String,
        currentRPMKey: String,
        minimumRPMKey: String,
        maximumRPMKey: String,
        targetRPMKey: String,
        modeKey: String,
        stateKey: String
    ) {
        self.index = index
        self.id = id
        self.label = label
        self.currentRPMKey = currentRPMKey
        self.minimumRPMKey = minimumRPMKey
        self.maximumRPMKey = maximumRPMKey
        self.targetRPMKey = targetRPMKey
        self.modeKey = modeKey
        self.stateKey = stateKey
    }
}

public struct TemperatureKeyMap: Codable, Hashable, Sendable {
    public let id: String
    public let label: String
    public let key: String

    public init(id: String, label: String, key: String) {
        self.id = id
        self.label = label
        self.key = key
    }
}

public struct HardwareProfile: Codable, Hashable, Sendable {
    public let modelIdentifier: String
    public let deviceDisplayName: String
    public let hardwareSupportTier: HardwareSupportTier
    public let supportedFanIdentifiers: [String]
    public let fanKeySets: [FanKeySet]
    public let temperatureKeyMaps: [TemperatureKeyMap]
    public let notes: [String]

    public init(
        modelIdentifier: String,
        deviceDisplayName: String,
        hardwareSupportTier: HardwareSupportTier,
        supportedFanIdentifiers: [String],
        fanKeySets: [FanKeySet],
        temperatureKeyMaps: [TemperatureKeyMap],
        notes: [String]
    ) {
        self.modelIdentifier = modelIdentifier
        self.deviceDisplayName = deviceDisplayName
        self.hardwareSupportTier = hardwareSupportTier
        self.supportedFanIdentifiers = supportedFanIdentifiers
        self.fanKeySets = fanKeySets
        self.temperatureKeyMaps = temperatureKeyMaps
        self.notes = notes
    }

    public static var current: HardwareProfile {
        HardwareProfileRegistry.currentProfile()
    }
}
