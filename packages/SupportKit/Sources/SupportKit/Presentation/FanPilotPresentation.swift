import Foundation
#if canImport(CoreKit)
import CoreKit
#endif

public struct FanPilotPresentation: Sendable {
    private let localizer: AppLocalizer

    public init(preferredLanguage: AppLanguage? = nil) {
        self.localizer = AppLocalization.localizer(for: preferredLanguage)
    }

    public var language: AppLanguage {
        localizer.language
    }

    public var locale: Locale {
        localizer.locale
    }

    public func text(_ key: String, replacements: [String: String] = [:]) -> String {
        localizer.string(key, replacements: replacements)
    }

    public func languageLabel(_ language: AppLanguage) -> String {
        switch language {
        case .system:
            text("language.system")
        case .zhHans:
            text("language.zhHans")
        case .english:
            text("language.english")
        case .japanese:
            text("language.japanese")
        }
    }

    public func themeModeLabel(_ mode: AppThemeMode) -> String {
        switch mode {
        case .system:
            text("theme.mode.system")
        case .light:
            text("theme.mode.light")
        case .dark:
            text("theme.mode.dark")
        }
    }

    public func themeVariantLabel(_ variant: AppThemeVariant) -> String {
        switch variant {
        case .default:
            text("theme.variant.default")
        case .classicBlue:
            text("theme.variant.classic_blue")
        case .graphite:
            text("theme.variant.graphite")
        }
    }

    public func menuBarDisplayLabel(_ mode: MenuBarDisplayMode) -> String {
        switch mode {
        case .iconOnly:
            text("menu_bar.display.icon_only")
        case .iconAndHighestTemperature:
            text("menu_bar.display.highest_temperature")
        case .iconAndPrimaryFanRPM:
            text("menu_bar.display.primary_fan_rpm")
        }
    }

    public func menuBarIconStyleLabel(_ style: MenuBarIconStyle) -> String {
        switch style {
        case .fan:
            text("menu_bar.icon.fan")
        case .gauge:
            text("menu_bar.icon.gauge")
        case .thermometer:
            text("menu_bar.icon.thermometer")
        }
    }

    public func controlMode(_ mode: ControlMode) -> String {
        switch mode {
        case .systemAuto:
            text("control_mode.system_auto")
        case .smartAuto:
            text("control_mode.smart_auto")
        case .manual:
            text("control_mode.manual")
        }
    }

    public func bridgeMode(_ mode: BridgeMode) -> String {
        switch mode {
        case .dryRun:
            text("bridge_mode.dry_run")
        case .native:
            text("bridge_mode.native")
        }
    }

    public func safetyState(_ state: ControlSafetyState) -> String {
        switch state {
        case .safe:
            text("safety.safe")
        case .reducedFunction:
            text("safety.reduced_function")
        case .fallback:
            text("safety.fallback")
        case .fault:
            text("safety.fault")
        }
    }

    public func controlSource(_ source: ControlSource) -> String {
        switch source {
        case .system:
            text("source.system")
        case .fanpilotNative:
            text("source.fanpilot_native")
        }
    }

    public func thermalPressure(_ level: ThermalPressureLevel) -> String {
        switch level {
        case .nominal:
            text("pressure.nominal")
        case .fair:
            text("pressure.fair")
        case .serious:
            text("pressure.serious")
        case .critical:
            text("pressure.critical")
        case .unknown:
            text("pressure.unknown")
        }
    }

    public func thermalSeverity(_ severity: ThermalSeverity) -> String {
        switch severity {
        case .normal:
            text("severity.normal")
        case .warm:
            text("severity.warm")
        case .warning:
            text("severity.warning")
        case .danger:
            text("severity.danger")
        }
    }

    public func hardwareSupport(_ tier: HardwareSupportTier) -> String {
        switch tier {
        case .verifiedNative:
            text("support.verified_native")
        case .monitorOnly:
            text("support.monitor_only")
        case .unsupported:
            text("support.unsupported")
        }
    }

    public func yesNo(_ value: Bool) -> String {
        value ? text("common.yes") : text("common.no")
    }

    public func formattedTime(_ date: Date) -> String {
        date.formatted(
            Date.FormatStyle(date: .omitted, time: .standard)
                .locale(locale)
        )
    }

    public func formattedTemperature(_ celsius: Double) -> String {
        let value = celsius.formatted(
            FloatingPointFormatStyle<Double>.number
                .precision(.fractionLength(1))
                .locale(locale)
        )
        return "\(value)°C"
    }

    public func formattedRPM(_ rpm: Int) -> String {
        let value = rpm.formatted(
            IntegerFormatStyle<Int>.number
                .locale(locale)
        )
        return text("fan.rpm_value", replacements: ["value": value])
    }

    public func formattedPercent(_ value: Double) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .percent
        formatter.maximumFractionDigits = 0
        formatter.locale = locale
        return formatter.string(from: NSNumber(value: value)) ?? "\(Int(value * 100))%"
    }
}
