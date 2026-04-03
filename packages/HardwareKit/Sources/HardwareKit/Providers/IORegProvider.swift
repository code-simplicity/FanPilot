import Foundation
#if canImport(CoreKit)
import CoreKit
#endif
#if canImport(SupportKit)
import SupportKit
#endif

public struct IORegProvider: SensorProvider {
    public let sourceIdentifier = "ioreg"
    private let runner: ProcessRunner
    private let logger = FanPilotLogger(category: "ioreg")

    public init(runner: ProcessRunner = ProcessRunner()) {
        self.runner = runner
    }

    public func read() async throws -> SensorPayload {
        let presentation = FanPilotPresentation()

        do {
            let output = try await runner.run(
                "/usr/sbin/ioreg",
                arguments: ["-r", "-n", "AppleSmartBattery", "-l"]
            )

            let lines = output.stdout.split(separator: "\n")
            var temperatures: [TemperatureReading] = []

            if let line = lines.first(where: { $0.contains("\"Temperature\"") }),
               let rawValue = line.split(separator: "=").last,
               let value = Double(rawValue.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "\"", with: "")) {
                temperatures.append(
                    TemperatureReading(
                        id: "battery",
                        label: presentation.text("sensor.battery"),
                        celsius: value / 100,
                        source: sourceIdentifier
                    )
                )
            }

            return SensorPayload(
                temperatures: temperatures,
                notes: [presentation.text("hardware.note.ioreg_battery_read")]
            )
        } catch {
            logger.debug("ioreg 读取失败：\(error.localizedDescription)")
            return SensorPayload(
                notes: [
                    presentation.text(
                        "hardware.note.ioreg_unavailable",
                        replacements: ["detail": error.localizedDescription]
                    ),
                ]
            )
        }
    }
}
