import Foundation
#if canImport(CoreKit)
import CoreKit
#endif
#if canImport(SupportKit)
import SupportKit
#endif

public struct PowerMetricsProvider: SensorProvider {
    public let sourceIdentifier = "powermetrics"
    private let runner: ProcessRunner
    private let logger = FanPilotLogger(category: "powermetrics")

    public init(runner: ProcessRunner = ProcessRunner()) {
        self.runner = runner
    }

    public func read() async throws -> SensorPayload {
        let presentation = FanPilotPresentation()

        do {
            let output = try await runner.run(
                "/usr/bin/powermetrics",
                arguments: ["-n", "1", "-i", "1000", "--samplers", "thermal"]
            )

            let combined = [output.stdout, output.stderr].joined(separator: "\n").lowercased()
            let pressure: ThermalPressureLevel

            if combined.contains("critical") {
                pressure = .critical
            } else if combined.contains("serious") {
                pressure = .serious
            } else if combined.contains("fair") {
                pressure = .fair
            } else if combined.contains("nominal") {
                pressure = .nominal
            } else {
                pressure = .unknown
            }

            return SensorPayload(
                thermalPressure: pressure,
                notes: [presentation.text("hardware.note.powermetrics_sampled")]
            )
        } catch {
            logger.debug("powermetrics 读取失败：\(error.localizedDescription)")
            return SensorPayload(
                thermalPressure: ThermalPressureLevel(processInfoState: ProcessInfo.processInfo.thermalState),
                notes: [
                    presentation.text(
                        "hardware.note.powermetrics_fallback",
                        replacements: ["detail": error.localizedDescription]
                    ),
                ]
            )
        }
    }
}
