import Foundation
#if canImport(CoreKit)
import CoreKit
#endif
#if canImport(SupportKit)
import SupportKit
#endif

public struct PrivateSMCProvider: SensorProvider {
    public let sourceIdentifier = "private_smc"
    private let bridge: any NativeFanBridge & NativeSensorBridge
    private let profile: HardwareProfile

    public init(
        bridge: any NativeFanBridge & NativeSensorBridge = AppleSMCBridgeAdapter(),
        profile: HardwareProfile = .current
    ) {
        self.bridge = bridge
        self.profile = profile
    }

    public func read() async throws -> SensorPayload {
        var temperatures: [TemperatureReading] = []
        var fans: [FanStatus] = []
        var notes: [String] = []
        let presentation = FanPilotPresentation()

        do {
            temperatures = try bridge.readTemperatures()
            notes.append(presentation.text("hardware.note.apple_smc_temperature_read"))
        } catch {
            notes.append(
                presentation.text(
                    "hardware.note.apple_smc_temperature_failed",
                    replacements: ["detail": error.localizedDescription]
                )
            )
        }

        do {
            fans = try bridge.readFans().map { fan in
                FanStatus(
                    id: fan.fanID,
                    label: profile.fanKeySets.first(where: { $0.id == fan.fanID }).map { presentation.text($0.label) } ?? fan.fanID,
                    currentRPM: fan.currentRPM,
                    minimumRPM: fan.minimumRPM,
                    maximumRPM: fan.maximumRPM,
                    targetRPM: fan.targetRPM
                )
            }
            notes.append(presentation.text("hardware.note.apple_smc_fan_read"))
        } catch {
            notes.append(
                presentation.text(
                    "hardware.note.apple_smc_fan_failed",
                    replacements: ["detail": error.localizedDescription]
                )
            )
        }

        notes.append(contentsOf: bridge.healthSnapshot().notes)

        return SensorPayload(
            temperatures: temperatures,
            fans: fans,
            notes: notes
        )
    }
}
