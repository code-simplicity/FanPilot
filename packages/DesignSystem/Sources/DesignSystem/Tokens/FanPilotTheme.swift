import AppKit
import SwiftUI
#if canImport(CoreKit)
import CoreKit
#endif

public enum FanPilotTheme {
    public enum Metrics {
        public static let spacingXS: CGFloat = 6
        public static let spacingS: CGFloat = 10
        public static let spacingM: CGFloat = 16
        public static let spacingL: CGFloat = 22
        public static let spacingXL: CGFloat = 30
        public static let cornerRadiusS: CGFloat = 12
        public static let cornerRadius: CGFloat = 18
        public static let windowCornerRadius: CGFloat = 22
        public static let sidebarWidth: CGFloat = 228
        public static let heroRadius: CGFloat = 24
    }
}

public struct FanPilotThemePalette {
    public let colorScheme: ColorScheme
    public let systemAccent: Color
    public let windowBackground: Color
    public let chromeBackground: Color
    public let sidebarBackground: Color
    public let panelBackground: Color
    public let cardBackground: Color
    public let elevatedCardBackground: Color
    public let secondaryCardBackground: Color
    public let heroBackground: LinearGradient
    public let chipBackground: Color
    public let outline: Color
    public let divider: Color
    public let primaryText: Color
    public let secondaryText: Color
    public let tertiaryText: Color
    public let accent: Color
    public let accentMuted: Color
    public let positive: Color
    public let caution: Color
    public let danger: Color
    public let shadowColor: Color
    public let shadowRadius: CGFloat
    public let shadowYOffset: CGFloat

    public init(
        colorScheme: ColorScheme,
        systemAccent: Color,
        windowBackground: Color,
        chromeBackground: Color,
        sidebarBackground: Color,
        panelBackground: Color,
        cardBackground: Color,
        elevatedCardBackground: Color,
        secondaryCardBackground: Color,
        heroBackground: LinearGradient,
        chipBackground: Color,
        outline: Color,
        divider: Color,
        primaryText: Color,
        secondaryText: Color,
        tertiaryText: Color,
        accent: Color,
        accentMuted: Color,
        positive: Color,
        caution: Color,
        danger: Color,
        shadowColor: Color,
        shadowRadius: CGFloat,
        shadowYOffset: CGFloat
    ) {
        self.colorScheme = colorScheme
        self.systemAccent = systemAccent
        self.windowBackground = windowBackground
        self.chromeBackground = chromeBackground
        self.sidebarBackground = sidebarBackground
        self.panelBackground = panelBackground
        self.cardBackground = cardBackground
        self.elevatedCardBackground = elevatedCardBackground
        self.secondaryCardBackground = secondaryCardBackground
        self.heroBackground = heroBackground
        self.chipBackground = chipBackground
        self.outline = outline
        self.divider = divider
        self.primaryText = primaryText
        self.secondaryText = secondaryText
        self.tertiaryText = tertiaryText
        self.accent = accent
        self.accentMuted = accentMuted
        self.positive = positive
        self.caution = caution
        self.danger = danger
        self.shadowColor = shadowColor
        self.shadowRadius = shadowRadius
        self.shadowYOffset = shadowYOffset
    }
}

public enum FanPilotThemeResolver {
    public static func colorSchemeOverride(for mode: AppThemeMode) -> ColorScheme? {
        switch mode {
        case .system:
            nil
        case .light:
            .light
        case .dark:
            .dark
        }
    }

    public static func resolve(
        mode: AppThemeMode,
        variant: AppThemeVariant,
        systemColorScheme: ColorScheme
    ) -> FanPilotThemePalette {
        let colorScheme = resolvedColorScheme(mode: mode, systemColorScheme: systemColorScheme)
        let accent = accentColor(for: variant, colorScheme: colorScheme)

        switch colorScheme {
        case .light:
            return FanPilotThemePalette(
                colorScheme: colorScheme,
                systemAccent: accent,
                windowBackground: Color(nsColor: .windowBackgroundColor),
                chromeBackground: Color.white.opacity(0.82),
                sidebarBackground: Color.white.opacity(0.76),
                panelBackground: Color.white.opacity(0.7),
                cardBackground: Color.white.opacity(0.9),
                elevatedCardBackground: Color.white.opacity(0.98),
                secondaryCardBackground: accent.opacity(0.1),
                heroBackground: LinearGradient(
                    colors: [
                        accent.opacity(0.16),
                        Color.white.opacity(0.9),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                chipBackground: accent.opacity(0.08),
                outline: Color.black.opacity(0.08),
                divider: Color.black.opacity(0.06),
                primaryText: Color(nsColor: .labelColor),
                secondaryText: Color(nsColor: .secondaryLabelColor),
                tertiaryText: Color(nsColor: .tertiaryLabelColor),
                accent: accent,
                accentMuted: accent.opacity(0.16),
                positive: Color(red: 0.15, green: 0.58, blue: 0.36),
                caution: Color(red: 0.86, green: 0.56, blue: 0.14),
                danger: Color(red: 0.81, green: 0.24, blue: 0.20),
                shadowColor: Color.black.opacity(0.08),
                shadowRadius: 18,
                shadowYOffset: 8
            )
        case .dark:
            return FanPilotThemePalette(
                colorScheme: colorScheme,
                systemAccent: accent,
                windowBackground: Color(red: 0.08, green: 0.09, blue: 0.11),
                chromeBackground: Color.white.opacity(0.04),
                sidebarBackground: Color.white.opacity(0.05),
                panelBackground: Color.white.opacity(0.03),
                cardBackground: Color.white.opacity(0.06),
                elevatedCardBackground: Color.white.opacity(0.09),
                secondaryCardBackground: accent.opacity(0.16),
                heroBackground: LinearGradient(
                    colors: [
                        accent.opacity(0.24),
                        Color(red: 0.10, green: 0.11, blue: 0.14),
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                chipBackground: Color.white.opacity(0.08),
                outline: Color.white.opacity(0.1),
                divider: Color.white.opacity(0.08),
                primaryText: Color(nsColor: .labelColor),
                secondaryText: Color(nsColor: .secondaryLabelColor),
                tertiaryText: Color(nsColor: .tertiaryLabelColor),
                accent: accent,
                accentMuted: accent.opacity(0.2),
                positive: Color(red: 0.34, green: 0.82, blue: 0.57),
                caution: Color(red: 0.97, green: 0.72, blue: 0.29),
                danger: Color(red: 0.96, green: 0.45, blue: 0.38),
                shadowColor: Color.black.opacity(0.3),
                shadowRadius: 24,
                shadowYOffset: 12
            )
        @unknown default:
            return resolve(mode: .light, variant: variant, systemColorScheme: .light)
        }
    }

    public static func resolvedColorScheme(mode: AppThemeMode, systemColorScheme: ColorScheme) -> ColorScheme {
        switch mode {
        case .system:
            systemColorScheme
        case .light:
            .light
        case .dark:
            .dark
        }
    }

    private static func accentColor(for variant: AppThemeVariant, colorScheme: ColorScheme) -> Color {
        switch variant {
        case .default:
            return Color(nsColor: .controlAccentColor)
        case .classicBlue:
            return colorScheme == .dark
                ? Color(red: 0.46, green: 0.69, blue: 0.98)
                : Color(red: 0.17, green: 0.43, blue: 0.9)
        case .graphite:
            return colorScheme == .dark
                ? Color(red: 0.76, green: 0.78, blue: 0.82)
                : Color(red: 0.36, green: 0.40, blue: 0.46)
        }
    }
}
