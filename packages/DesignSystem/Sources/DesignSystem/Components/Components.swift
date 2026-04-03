import SwiftUI
#if canImport(CoreKit)
import CoreKit
#endif
#if canImport(SupportKit)
import SupportKit
#endif

public struct StatusBadge: View {
    private let severity: ThermalSeverity
    private let palette: FanPilotThemePalette

    public init(severity: ThermalSeverity, palette: FanPilotThemePalette) {
        self.severity = severity
        self.palette = palette
    }

    public var body: some View {
        let presentation = FanPilotPresentation()

        return Text(presentation.thermalSeverity(severity))
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(backgroundColor)
            .clipShape(Capsule())
    }

    private var backgroundColor: Color {
        switch severity {
        case .normal:
            palette.positive
        case .warm:
            palette.accent
        case .warning:
            palette.caution
        case .danger:
            palette.danger
        }
    }
}

public struct SidebarSectionRow: View {
    private let title: String
    private let subtitle: String
    private let systemImage: String
    private let isSelected: Bool
    private let palette: FanPilotThemePalette

    public init(
        title: String,
        subtitle: String,
        systemImage: String,
        isSelected: Bool,
        palette: FanPilotThemePalette
    ) {
        self.title = title
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.isSelected = isSelected
        self.palette = palette
    }

    public var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(isSelected ? .white : palette.accent)
                .frame(width: 30, height: 30)
                .background(
                    Circle()
                        .fill(isSelected ? palette.accent : palette.accentMuted)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.secondaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: FanPilotTheme.Metrics.cornerRadiusS, style: .continuous)
                .fill(isSelected ? palette.cardBackground : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: FanPilotTheme.Metrics.cornerRadiusS, style: .continuous)
                .stroke(isSelected ? palette.outline : Color.clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
    }
}

public struct HeroPanel<Content: View>: View {
    private let eyebrow: String
    private let title: String
    private let summary: String
    private let palette: FanPilotThemePalette
    private let content: Content

    public init(
        eyebrow: String,
        title: String,
        summary: String,
        palette: FanPilotThemePalette,
        @ViewBuilder content: () -> Content
    ) {
        self.eyebrow = eyebrow
        self.title = title
        self.summary = summary
        self.palette = palette
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: FanPilotTheme.Metrics.spacingM) {
            VStack(alignment: .leading, spacing: 8) {
                Text(eyebrow.uppercased())
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(0.8)
                    .foregroundStyle(palette.accent)

                Text(title)
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.primaryText)

                Text(summary)
                    .font(.system(size: 14))
                    .foregroundStyle(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }

            content
        }
        .padding(FanPilotTheme.Metrics.spacingXL)
        .background(palette.heroBackground)
        .overlay(
            RoundedRectangle(cornerRadius: FanPilotTheme.Metrics.heroRadius, style: .continuous)
                .stroke(palette.outline, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: FanPilotTheme.Metrics.heroRadius, style: .continuous))
        .shadow(color: palette.shadowColor, radius: palette.shadowRadius, x: 0, y: palette.shadowYOffset)
    }
}

public struct MetricCard<Content: View>: View {
    private let title: String
    private let subtitle: String?
    private let palette: FanPilotThemePalette
    private let content: Content

    public init(
        title: String,
        subtitle: String? = nil,
        palette: FanPilotThemePalette,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.palette = palette
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: FanPilotTheme.Metrics.spacingS) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.secondaryText)

                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(palette.tertiaryText)
                }
            }

            content
        }
        .padding(FanPilotTheme.Metrics.spacingM)
        .background(palette.cardBackground)
        .clipShape(RoundedRectangle(cornerRadius: FanPilotTheme.Metrics.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: FanPilotTheme.Metrics.cornerRadius, style: .continuous)
                .stroke(palette.outline, lineWidth: 1)
        )
        .shadow(
            color: palette.shadowColor,
            radius: palette.shadowRadius,
            x: 0,
            y: palette.shadowYOffset
        )
    }
}

public struct HeroMetricCard: View {
    private let title: String
    private let value: String
    private let subtitle: String
    private let systemImage: String
    private let palette: FanPilotThemePalette

    public init(title: String, value: String, subtitle: String, systemImage: String, palette: FanPilotThemePalette) {
        self.title = title
        self.value = value
        self.subtitle = subtitle
        self.systemImage = systemImage
        self.palette = palette
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(palette.accent)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(palette.accentMuted))
                Spacer()
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(palette.secondaryText)

                Text(value)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.primaryText)

                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.tertiaryText)
            }
        }
        .padding(FanPilotTheme.Metrics.spacingM)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: 158, alignment: .topLeading)
        .background(palette.elevatedCardBackground)
        .clipShape(RoundedRectangle(cornerRadius: FanPilotTheme.Metrics.cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: FanPilotTheme.Metrics.cornerRadius, style: .continuous)
                .stroke(palette.outline, lineWidth: 1)
        )
    }
}

public struct LabeledValueRow: View {
    private let title: String
    private let value: String
    private let palette: FanPilotThemePalette

    public init(title: String, value: String, palette: FanPilotThemePalette) {
        self.title = title
        self.value = value
        self.palette = palette
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.secondaryText)
                .frame(width: 132, alignment: .leading)
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(palette.primaryText)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

public struct SectionHeader: View {
    private let eyebrow: String?
    private let title: String
    private let summary: String?
    private let palette: FanPilotThemePalette

    public init(eyebrow: String? = nil, title: String, summary: String? = nil, palette: FanPilotThemePalette) {
        self.eyebrow = eyebrow
        self.title = title
        self.summary = summary
        self.palette = palette
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let eyebrow {
                Text(eyebrow.uppercased())
                    .font(.system(size: 11, weight: .bold, design: .rounded))
                    .tracking(0.7)
                    .foregroundStyle(palette.accent)
            }

            Text(title)
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(palette.primaryText)

            if let summary {
                Text(summary)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

public struct CompactInfoCard: View {
    private let title: String
    private let value: String
    private let detail: String?
    private let systemImage: String?
    private let palette: FanPilotThemePalette

    public init(
        title: String,
        value: String,
        detail: String? = nil,
        systemImage: String? = nil,
        palette: FanPilotThemePalette
    ) {
        self.title = title
        self.value = value
        self.detail = detail
        self.systemImage = systemImage
        self.palette = palette
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.accent)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(palette.accentMuted))
            }

            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.secondaryText)

            Text(value)
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(palette.primaryText)
                .fixedSize(horizontal: false, vertical: true)

            if let detail {
                Text(detail)
                    .font(.system(size: 11))
                    .foregroundStyle(palette.tertiaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(FanPilotTheme.Metrics.spacingM)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(palette.secondaryCardBackground)
        .clipShape(RoundedRectangle(cornerRadius: FanPilotTheme.Metrics.cornerRadiusS, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: FanPilotTheme.Metrics.cornerRadiusS, style: .continuous)
                .stroke(palette.outline, lineWidth: 1)
        )
    }
}

public struct DashboardMetricGrid<Content: View>: View {
    private let palette: FanPilotThemePalette
    private let content: Content

    public init(palette: FanPilotThemePalette, @ViewBuilder content: () -> Content) {
        self.palette = palette
        self.content = content()
    }

    public var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: FanPilotTheme.Metrics.spacingM) {
                content
            }
            VStack(alignment: .leading, spacing: FanPilotTheme.Metrics.spacingM) {
                content
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .tint(palette.accent)
    }
}

public struct KeyValueItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let value: String
    public let detail: String?

    public init(id: String? = nil, title: String, value: String, detail: String? = nil) {
        self.id = id ?? title
        self.title = title
        self.value = value
        self.detail = detail
    }
}

public struct KeyValueGrid: View {
    private let items: [KeyValueItem]
    private let columns: Int
    private let palette: FanPilotThemePalette

    public init(items: [KeyValueItem], columns: Int = 2, palette: FanPilotThemePalette) {
        self.items = items
        self.columns = columns
        self.palette = palette
    }

    public var body: some View {
        let gridColumns = Array(
            repeating: GridItem(.flexible(minimum: 180), spacing: FanPilotTheme.Metrics.spacingM, alignment: .topLeading),
            count: max(1, columns)
        )

        LazyVGrid(columns: gridColumns, alignment: .leading, spacing: FanPilotTheme.Metrics.spacingM) {
            ForEach(items) { item in
                CompactInfoCard(
                    title: item.title,
                    value: item.value,
                    detail: item.detail,
                    palette: palette
                )
            }
        }
    }
}

public struct SidebarStatusCard<Content: View>: View {
    private let title: String
    private let eyebrow: String?
    private let palette: FanPilotThemePalette
    private let content: Content

    public init(
        title: String,
        eyebrow: String? = nil,
        palette: FanPilotThemePalette,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.eyebrow = eyebrow
        self.palette = palette
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(eyebrow: eyebrow, title: title, palette: palette)
            content
        }
        .padding(14)
        .background(palette.cardBackground)
        .overlay(
            RoundedRectangle(cornerRadius: FanPilotTheme.Metrics.cornerRadius, style: .continuous)
                .stroke(palette.outline, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: FanPilotTheme.Metrics.cornerRadius, style: .continuous))
    }
}

public struct TemperatureGauge: View {
    private let title: String
    private let celsius: Double
    private let palette: FanPilotThemePalette

    public init(title: String, celsius: Double, palette: FanPilotThemePalette) {
        self.title = title
        self.celsius = celsius
        self.palette = palette
    }

    public var body: some View {
        let presentation = FanPilotPresentation()

        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(palette.primaryText)
                Spacer()
                Text(presentation.formattedTemperature(celsius))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.primaryText)
            }

            GeometryReader { proxy in
                let progress = max(0.04, min(1, celsius / 100))

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(palette.secondaryCardBackground)
                    Capsule()
                        .fill(barColor)
                        .frame(width: proxy.size.width * progress)
                }
            }
            .frame(height: 10)
        }
    }

    private var barColor: Color {
        switch ThermalSeverity(temperature: celsius, pressure: .nominal) {
        case .normal:
            palette.positive
        case .warm:
            palette.accent
        case .warning:
            palette.caution
        case .danger:
            palette.danger
        }
    }
}

public struct FanRow: View {
    private let fan: FanStatus
    private let palette: FanPilotThemePalette

    public init(fan: FanStatus, palette: FanPilotThemePalette) {
        self.fan = fan
        self.palette = palette
    }

    public var body: some View {
        let presentation = FanPilotPresentation()

        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(fan.label)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                Text("\(presentation.formattedRPM(fan.minimumRPM)) - \(presentation.formattedRPM(fan.maximumRPM))")
                    .font(.system(size: 11))
                    .foregroundStyle(palette.secondaryText)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 2) {
                Text(presentation.formattedRPM(fan.currentRPM))
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.primaryText)
                if let targetRPM = fan.targetRPM {
                    Text(
                        presentation.text(
                            "fan.target_rpm",
                            replacements: ["value": presentation.formattedRPM(targetRPM)]
                        )
                    )
                    .font(.system(size: 11))
                    .foregroundStyle(palette.secondaryText)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

public struct ModeSegmentedControl: View {
    @Binding private var selection: ControlMode
    private let palette: FanPilotThemePalette

    public init(selection: Binding<ControlMode>, palette: FanPilotThemePalette) {
        self._selection = selection
        self.palette = palette
    }

    public var body: some View {
        let presentation = FanPilotPresentation()

        return Picker(presentation.text("control.mode_picker"), selection: $selection) {
            ForEach(ControlMode.allCases, id: \.self) { mode in
                Text(presentation.controlMode(mode)).tag(mode)
            }
        }
        .pickerStyle(.segmented)
        .tint(palette.accent)
    }
}

public struct SettingsSectionCard<Content: View>: View {
    private let title: String
    private let eyebrow: String?
    private let palette: FanPilotThemePalette
    private let content: Content

    public init(
        title: String,
        eyebrow: String? = nil,
        palette: FanPilotThemePalette,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.eyebrow = eyebrow
        self.palette = palette
        self.content = content()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: FanPilotTheme.Metrics.spacingS) {
            SectionHeader(eyebrow: eyebrow, title: title, palette: palette)

            content
        }
        .padding(FanPilotTheme.Metrics.spacingL)
        .background(palette.cardBackground)
        .overlay(
            RoundedRectangle(cornerRadius: FanPilotTheme.Metrics.cornerRadius, style: .continuous)
                .stroke(palette.outline, lineWidth: 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: FanPilotTheme.Metrics.cornerRadius, style: .continuous))
        .shadow(color: palette.shadowColor, radius: palette.shadowRadius, x: 0, y: palette.shadowYOffset)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
