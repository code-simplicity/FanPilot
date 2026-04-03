import Foundation
import CoreKit
import Testing
@testable import SupportKit

@Test
func featureFlagsDefaultEnablesDryRun() {
    #expect(FeatureFlags.default.enableDryRunFanControl)
}

@Test
func appConfigFallsBackToSystemLanguageWhenDecodingLegacyPayload() throws {
    let payload = """
    {
      "sampleIntervalSeconds": 7,
      "preferredMode": "manual",
      "smartAutoCurve": {
        "coolThreshold": 55,
        "warmThreshold": 70,
        "hotThreshold": 85,
        "criticalThreshold": 92,
        "hysteresis": 3
      },
      "launchAtLogin": false,
      "manualTargets": [],
      "diagnosticsEnabled": true
    }
    """.data(using: .utf8)!

    let config = try JSONDecoder().decode(AppConfig.self, from: payload)

    #expect(config.preferredLanguage == AppLanguage.system)
    #expect(config.preferredThemeMode == AppThemeMode.system)
    #expect(config.preferredThemeVariant == AppThemeVariant.default)
    #expect(config.preferredMenuBarDisplay == MenuBarDisplayMode.iconAndHighestTemperature)
    #expect(config.preferredMenuBarIconStyle == MenuBarIconStyle.fan)
    #expect(config.preferredMode == ControlMode.manual)
}

@Test
func localizationReturnsRequestedLanguageAndThemeLabels() {
    let english = FanPilotPresentation(preferredLanguage: .english)
    let chinese = FanPilotPresentation(preferredLanguage: .zhHans)
    let japanese = FanPilotPresentation(preferredLanguage: .japanese)

    #expect(english.controlMode(.manual) == "Manual")
    #expect(chinese.controlMode(.manual) == "手动")
    #expect(japanese.controlMode(.manual) == "手動")
    #expect(english.themeModeLabel(.dark) == "Dark")
    #expect(chinese.themeVariantLabel(.graphite) == "石墨灰")
    #expect(japanese.themeVariantLabel(.classicBlue) == "クラシックブルー")
    #expect(english.menuBarDisplayLabel(.iconAndHighestTemperature) == "Icon + Temperature")
    #expect(chinese.menuBarIconStyleLabel(.fan) == "风扇")
    #expect(japanese.menuBarDisplayLabel(.iconOnly) == "アイコンのみ")
}
