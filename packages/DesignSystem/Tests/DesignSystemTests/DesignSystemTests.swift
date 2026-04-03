import CoreKit
import Testing
import SwiftUI
@testable import DesignSystem

@Test
func spacingScaleIsAscending() {
    #expect(FanPilotTheme.Metrics.spacingXS < FanPilotTheme.Metrics.spacingL)
}

@Test
func themeResolverAppliesModeAndVariant() {
    let lightGraphite = FanPilotThemeResolver.resolve(mode: .light, variant: .graphite, systemColorScheme: .dark)
    let systemBlue = FanPilotThemeResolver.resolve(mode: .system, variant: .classicBlue, systemColorScheme: .dark)

    #expect(lightGraphite.colorScheme == .light)
    #expect(systemBlue.colorScheme == .dark)
    #expect(FanPilotThemeResolver.colorSchemeOverride(for: .system) == nil)
    #expect(FanPilotThemeResolver.colorSchemeOverride(for: .dark) == .dark)
}
