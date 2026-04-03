public enum CoolingPolicy {
    public static func evaluate(
        snapshot: ThermalSnapshot,
        capability: CapabilityState,
        config: AppConfig
    ) -> ControlDecision {
        switch config.preferredMode {
        case .systemAuto:
            return .systemAuto(reason: "cooling.reason.system_auto_selected")
        case .manual:
            return evaluateManual(capability: capability, config: config)
        case .smartAuto:
            return evaluateSmartAuto(snapshot: snapshot, capability: capability, config: config)
        }
    }

    private static func evaluateManual(
        capability: CapabilityState,
        config: AppConfig
    ) -> ControlDecision {
        guard capability.supportsFanControl, capability.supportsManualMode else {
            return .systemAuto(reason: "cooling.reason.manual_unsupported")
        }

        var targets: [String: Int] = [:]

        for target in config.manualTargets {
            guard let fan = capability.controllableFans.first(where: { $0.id == target.fanID }) else {
                continue
            }

            let rpm: Int
            switch target.mode {
            case .fixedRPM:
                rpm = target.value
            case .fixedPercent:
                let percent = max(0, min(100, target.value))
                let span = fan.maximumRPM - fan.minimumRPM
                rpm = fan.minimumRPM + Int(Double(span) * Double(percent) / 100.0)
            }

            targets[target.fanID] = clamp(rpm, min: fan.minimumRPM, max: fan.maximumRPM)
        }

        guard !targets.isEmpty else {
            return .systemAuto(reason: "cooling.reason.manual_missing_targets")
        }

        return ControlDecision(
            mode: .manual,
            shouldRestoreSystemControl: false,
            writeIntent: .setRPM,
            rpmTargets: targets,
            appliedTargets: [:],
            fallbackTriggered: false,
            reason: "cooling.reason.manual_applied"
        )
    }

    private static func evaluateSmartAuto(
        snapshot: ThermalSnapshot,
        capability: CapabilityState,
        config: AppConfig
    ) -> ControlDecision {
        guard capability.supportsFanControl else {
            return .systemAuto(reason: "cooling.reason.smart_auto_unsupported")
        }

        guard let peak = snapshot.highestTemperatureCelsius else {
            return .systemAuto(reason: "cooling.reason.no_temperature_data")
        }

        let curve = config.smartAutoCurve
        let ratio: Double
        let reason: String

        if peak >= curve.criticalThreshold || snapshot.thermalPressure == .critical {
            ratio = 1
            reason = "cooling.reason.critical"
        } else if peak >= curve.hotThreshold || snapshot.thermalPressure == .serious {
            ratio = 0.82
            reason = "cooling.reason.hot"
        } else if peak >= curve.warmThreshold || snapshot.thermalPressure == .fair {
            ratio = 0.58
            reason = "cooling.reason.warm"
        } else if peak >= curve.coolThreshold {
            ratio = 0.32
            reason = "cooling.reason.cooling_up"
        } else {
            ratio = 0.12
            reason = "cooling.reason.minimum_safe_rpm"
        }

        let rpmTargets = capability.controllableFans.reduce(into: [String: Int]()) { result, fan in
            let span = fan.maximumRPM - fan.minimumRPM
            result[fan.id] = fan.minimumRPM + Int(Double(span) * ratio)
        }

        return ControlDecision(
            mode: .smartAuto,
            shouldRestoreSystemControl: false,
            writeIntent: .setRPM,
            rpmTargets: rpmTargets,
            appliedTargets: [:],
            fallbackTriggered: false,
            reason: reason
        )
    }

    private static func clamp(_ value: Int, min minimum: Int, max maximum: Int) -> Int {
        Swift.max(minimum, Swift.min(maximum, value))
    }
}
