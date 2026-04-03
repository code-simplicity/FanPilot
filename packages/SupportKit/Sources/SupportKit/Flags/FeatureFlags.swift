public struct FeatureFlags: Codable, Hashable, Sendable {
    public let enableDryRunFanControl: Bool
    public let enableDiagnostics: Bool
    public let enablePrivateSMCAdapter: Bool

    public init(
        enableDryRunFanControl: Bool = true,
        enableDiagnostics: Bool = true,
        enablePrivateSMCAdapter: Bool = false
    ) {
        self.enableDryRunFanControl = enableDryRunFanControl
        self.enableDiagnostics = enableDiagnostics
        self.enablePrivateSMCAdapter = enablePrivateSMCAdapter
    }

    public static let `default` = FeatureFlags()
}
