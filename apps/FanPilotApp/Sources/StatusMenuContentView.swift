import AppKit
import SwiftUI
#if canImport(CoreKit)
import CoreKit
#endif
#if canImport(DesignSystem)
import DesignSystem
#endif
#if canImport(SupportKit)
import SupportKit
#endif

struct StatusMenuContentView: View {
    @ObservedObject var viewModel: FanPilotDashboardViewModel
    @Environment(\.colorScheme) private var colorScheme

    private var presentation: FanPilotPresentation {
        FanPilotPresentation(preferredLanguage: viewModel.config.preferredLanguage)
    }

    private var palette: FanPilotThemePalette {
        FanPilotThemeResolver.resolve(
            mode: viewModel.config.preferredThemeMode,
            variant: viewModel.config.preferredThemeVariant,
            systemColorScheme: colorScheme
        )
    }

    private var peakTemperatureText: String {
        if let peak = viewModel.snapshot.highestTemperatureCelsius {
            return presentation.formattedTemperature(peak)
        }
        return "--"
    }

    private var primaryFanText: String {
        if let fan = viewModel.snapshot.fans.first {
            return presentation.formattedRPM(fan.currentRPM)
        }
        return "--"
    }

    var body: some View {
        let _ = viewModel.systemPresentationRevision

        VStack(alignment: .leading, spacing: FanPilotTheme.Metrics.spacingM) {
            header
            metrics
            runtimeCard
            quickControls
            footer
        }
        .padding(FanPilotTheme.Metrics.spacingM)
        .frame(width: 360, alignment: .topLeading)
        .background(palette.windowBackground)
        .tint(palette.accent)
        .preferredColorScheme(FanPilotThemeResolver.colorSchemeOverride(for: viewModel.config.preferredThemeMode))
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            viewModel.handleApplicationDidBecomeActive()
        }
        .onAppear {
            viewModel.handleApplicationDidBecomeActive()
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("FanPilot")
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                        .foregroundStyle(palette.primaryText)

                    Text(viewModel.snapshot.deviceName)
                        .font(.system(size: 12))
                        .foregroundStyle(palette.secondaryText)
                }

                Spacer(minLength: 16)

                StatusBadge(severity: viewModel.snapshot.severity, palette: palette)
            }

            HStack(spacing: 8) {
                statusChip(presentation.controlMode(viewModel.config.preferredMode))
                statusChip(viewModel.isUsingMockData ? presentation.text("common.preview") : presentation.text("common.live"))
                statusChip(viewModel.nativeWriteState)
            }
        }
    }

    private var metrics: some View {
        HStack(spacing: FanPilotTheme.Metrics.spacingS) {
            HeroMetricCard(
                title: presentation.text("dashboard.metric.peak_temperature"),
                value: peakTemperatureText,
                subtitle: presentation.thermalPressure(viewModel.snapshot.thermalPressure),
                systemImage: "thermometer.medium",
                palette: palette
            )
            HeroMetricCard(
                title: presentation.text("dashboard.metric.primary_fan"),
                value: primaryFanText,
                subtitle: viewModel.snapshot.fans.first?.label ?? presentation.text("dashboard.metric.fallback"),
                systemImage: "fanblades",
                palette: palette
            )
        }
    }

    private var runtimeCard: some View {
        SettingsSectionCard(
            title: presentation.text("menu.service_title"),
            eyebrow: presentation.text("sidebar.status_eyebrow"),
            palette: palette
        ) {
            VStack(alignment: .leading, spacing: 12) {
                LabeledValueRow(title: presentation.text("menu.service.daemon_runtime"), value: viewModel.daemonRuntimeState, palette: palette)
                LabeledValueRow(title: presentation.text("menu.service.native_write"), value: viewModel.nativeWriteState, palette: palette)
                LabeledValueRow(title: presentation.text("menu.service.last_control_result"), value: viewModel.lastControlResultState, palette: palette)

                Text(viewModel.statusSummary)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(viewModel.isUsingMockData ? palette.caution : palette.positive)
            }
        }
    }

    private var quickControls: some View {
        SettingsSectionCard(
            title: presentation.text("dashboard.actions.title"),
            eyebrow: presentation.text("dashboard.actions.eyebrow"),
            palette: palette
        ) {
            VStack(alignment: .leading, spacing: 12) {
                if viewModel.config.preferredMode == .manual {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(presentation.text("menu.manual.target_rpm"))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(palette.secondaryText)
                            Spacer()
                            Text(presentation.formattedRPM(Int(viewModel.manualRPM)))
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(palette.primaryText)
                        }

                        Slider(
                            value: Binding(
                                get: { viewModel.manualRPM },
                                set: { viewModel.manualRPM = $0 }
                            ),
                            in: Double(viewModel.capability.controllableFans.map(\.minimumRPM).min() ?? 1200)
                                ... Double(viewModel.capability.controllableFans.map(\.maximumRPM).max() ?? 6200),
                            step: 100
                        )
                        .disabled(!viewModel.canWriteFanTargets)

                        Button(presentation.text("button.apply_manual_rpm")) {
                            viewModel.applyManualRPM()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!viewModel.canWriteFanTargets)
                    }
                }

                HStack(spacing: 10) {
                    Button(presentation.text("button.settings")) {
                        AppWindowCoordinator.shared.showSettingsWindow()
                    }

                    Button(presentation.text("button.refresh")) {
                        viewModel.refreshNow()
                    }

                    Spacer()
                }
                .buttonStyle(.bordered)

                Button(presentation.text("button.restore_system")) {
                    viewModel.restoreSystemControl()
                }
                .buttonStyle(.bordered)

                if !viewModel.isNormalEnvironmentConnected {
                    Button(presentation.text("button.connect_normal_environment")) {
                        viewModel.connectNormalEnvironment()
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!viewModel.canConnectNormalEnvironment)
                }
            }
        }
    }

    private var footer: some View {
        HStack {
            Text(
                presentation.text(
                    "menu.footer.last_refresh",
                    replacements: ["value": viewModel.lastUpdatedText]
                )
            )
            .font(.system(size: 11))
            .foregroundStyle(palette.secondaryText)

            Spacer()

            if viewModel.isLoading {
                ProgressView()
                    .controlSize(.small)
            }
        }
    }

    private func statusChip(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(palette.primaryText)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(palette.chipBackground)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(palette.outline, lineWidth: 1))
    }
}
