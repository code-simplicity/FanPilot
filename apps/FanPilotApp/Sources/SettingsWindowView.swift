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

private enum WorkspaceSection: String, CaseIterable, Identifiable {
    case dashboard
    case cooling
    case monitoring
    case about

    var id: String { rawValue }
}

struct SettingsWindowView: View {
    @ObservedObject var viewModel: FanPilotDashboardViewModel
    @Environment(\.colorScheme) private var colorScheme
    @State private var selection: WorkspaceSection = .dashboard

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

    private var primaryFanLabel: String {
        viewModel.snapshot.fans.first?.label ?? presentation.text("dashboard.metric.fallback")
    }

    private var runtimeSummaryItems: [KeyValueItem] {
        [
            KeyValueItem(title: presentation.text("settings.general.normal_environment"), value: viewModel.normalEnvironmentState),
            KeyValueItem(title: presentation.text("settings.general.daemon_runtime"), value: viewModel.daemonRuntimeState),
            KeyValueItem(title: presentation.text("settings.general.native_write"), value: viewModel.nativeWriteState),
            KeyValueItem(title: presentation.text("settings.general.last_control_result"), value: viewModel.lastControlResultState),
            KeyValueItem(title: presentation.text("settings.diagnostics.bridge_status"), value: viewModel.bridgeStatusText),
            KeyValueItem(title: presentation.text("settings.general.menu_bar_display"), value: presentation.menuBarDisplayLabel(viewModel.config.preferredMenuBarDisplay)),
        ]
    }

    private var aboutHardwareItems: [KeyValueItem] {
        [
            KeyValueItem(title: presentation.text("about.device_title"), value: viewModel.snapshot.deviceName),
            KeyValueItem(
                title: presentation.text("about.support_title"),
                value: presentation.hardwareSupport(viewModel.snapshot.hardwareSupportTier),
                detail: viewModel.controlAvailabilityText
            ),
            KeyValueItem(
                title: presentation.text("about.menu_bar_title"),
                value: presentation.menuBarDisplayLabel(viewModel.config.preferredMenuBarDisplay),
                detail: presentation.menuBarIconStyleLabel(viewModel.config.preferredMenuBarIconStyle)
            ),
        ]
    }

    var body: some View {
        let _ = viewModel.systemPresentationRevision

        NavigationSplitView {
            sidebar
        } detail: {
            detailContent
        }
        .navigationSplitViewStyle(.balanced)
        .frame(width: 1180, height: 780)
        .background(palette.windowBackground)
        .tint(palette.accent)
        .preferredColorScheme(FanPilotThemeResolver.colorSchemeOverride(for: viewModel.config.preferredThemeMode))
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            viewModel.handleApplicationDidBecomeActive()
        }
        .onAppear {
            viewModel.start()
            viewModel.handleApplicationDidBecomeActive()
        }
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: FanPilotTheme.Metrics.spacingM) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(alignment: .top, spacing: 12) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .interpolation(.high)
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    VStack(alignment: .leading, spacing: 4) {
                        Text("FanPilot")
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .foregroundStyle(palette.primaryText)

                        Text(presentation.text("sidebar.brand_subtitle"))
                            .font(.system(size: 12))
                            .foregroundStyle(palette.secondaryText)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                ForEach(WorkspaceSection.allCases) { section in
                    Button {
                        selection = section
                    } label: {
                        SidebarSectionRow(
                            title: sidebarTitle(for: section),
                            subtitle: sidebarSubtitle(for: section),
                            systemImage: sidebarImage(for: section),
                            isSelected: selection == section,
                            palette: palette
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer(minLength: 0)

            SidebarStatusCard(title: presentation.text("sidebar.status_title"), palette: palette) {
                VStack(alignment: .leading, spacing: 10) {
                    compactSummaryBlock(
                        title: presentation.text("settings.general.normal_environment"),
                        value: viewModel.normalEnvironmentState
                    )
                    compactSummaryBlock(
                        title: presentation.text("settings.general.native_write"),
                        value: viewModel.nativeWriteState
                    )
                }
            }
        }
        .padding(.horizontal, FanPilotTheme.Metrics.spacingL)
        .padding(.top, FanPilotTheme.Metrics.spacingL)
        .padding(.bottom, FanPilotTheme.Metrics.spacingM)
        .frame(minWidth: FanPilotTheme.Metrics.sidebarWidth, idealWidth: 246, maxWidth: 260, maxHeight: .infinity, alignment: .topLeading)
        .background(palette.sidebarBackground)
    }

    private var detailContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: FanPilotTheme.Metrics.spacingL) {
                switch selection {
                case .dashboard:
                    dashboardView
                case .cooling:
                    coolingView
                case .monitoring:
                    monitoringView
                case .about:
                    aboutView
                }
            }
            .padding(FanPilotTheme.Metrics.spacingXL)
            .frame(maxWidth: 960, alignment: .topLeading)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(palette.panelBackground)
        .scrollBounceBehavior(.basedOnSize)
    }

    private var dashboardView: some View {
        VStack(alignment: .leading, spacing: FanPilotTheme.Metrics.spacingL) {
            HeroPanel(
                eyebrow: presentation.text("dashboard.hero.eyebrow"),
                title: presentation.text("dashboard.hero.title"),
                summary: presentation.text("dashboard.hero.summary"),
                palette: palette
            ) {
                DashboardMetricGrid(palette: palette) {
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
                        subtitle: primaryFanLabel,
                        systemImage: "fanblades.fill",
                        palette: palette
                    )
                    HeroMetricCard(
                        title: presentation.text("dashboard.metric.control_mode"),
                        value: presentation.controlMode(viewModel.config.preferredMode),
                        subtitle: viewModel.isNormalEnvironmentConnected ? presentation.text("dashboard.metric.live_ready") : presentation.text("dashboard.metric.preview_only"),
                        systemImage: "switch.2",
                        palette: palette
                    )
                }
            }

            equalColumns {
                SettingsSectionCard(
                    title: presentation.text("dashboard.actions.title"),
                    eyebrow: presentation.text("dashboard.actions.eyebrow"),
                    palette: palette
                ) {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(viewModel.controlAvailabilityText)
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(palette.primaryText)
                            .fixedSize(horizontal: false, vertical: true)

                        actionRow

                        if viewModel.canCleanupLegacyDevelopmentArtifacts {
                            Button(presentation.text("button.clean_legacy_daemon")) {
                                viewModel.cleanupLegacyDevelopmentArtifacts()
                            }
                            .buttonStyle(.bordered)
                        }

                        shortNote(viewModel.normalEnvironmentHint)
                        shortNote(viewModel.nativeWriteHint)
                    }
                }
            } secondary: {
                SettingsSectionCard(
                    title: presentation.text("dashboard.preferences.title"),
                    eyebrow: presentation.text("dashboard.preferences.eyebrow"),
                    palette: palette
                ) {
                    VStack(alignment: .leading, spacing: 16) {
                        preferenceRow(title: presentation.text("settings.general.language")) {
                            Picker(
                                "",
                                selection: Binding(
                                    get: { viewModel.config.preferredLanguage },
                                    set: { viewModel.updatePreferredLanguage($0) }
                                )
                            ) {
                                ForEach(AppLanguage.allCases, id: \.self) { language in
                                    Text(presentation.languageLabel(language)).tag(language)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: 200, alignment: .leading)
                        }

                        preferenceRow(title: presentation.text("settings.general.appearance")) {
                            Picker(
                                "",
                                selection: Binding(
                                    get: { viewModel.config.preferredThemeMode },
                                    set: { viewModel.updatePreferredThemeMode($0) }
                                )
                            ) {
                                ForEach(AppThemeMode.allCases, id: \.self) { mode in
                                    Text(presentation.themeModeLabel(mode)).tag(mode)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: 200, alignment: .leading)
                        }

                        preferenceRow(title: presentation.text("settings.general.menu_bar_display")) {
                            Picker(
                                "",
                                selection: Binding(
                                    get: { viewModel.config.preferredMenuBarDisplay },
                                    set: { viewModel.updatePreferredMenuBarDisplay($0) }
                                )
                            ) {
                                ForEach(MenuBarDisplayMode.allCases, id: \.self) { mode in
                                    Text(presentation.menuBarDisplayLabel(mode)).tag(mode)
                                }
                            }
                            .labelsHidden()
                            .pickerStyle(.menu)
                            .frame(width: 200, alignment: .leading)
                        }

                        Toggle(
                            presentation.text("settings.general.launch_at_login"),
                            isOn: Binding(
                                get: { viewModel.config.launchAtLogin },
                                set: { viewModel.toggleLaunchAtLogin($0) }
                            )
                        )

                        VStack(alignment: .leading, spacing: 8) {
                            Text(presentation.text("settings.general.sample_interval"))
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(palette.secondaryText)

                            HStack(spacing: 12) {
                                Slider(
                                    value: Binding(
                                        get: { viewModel.config.sampleIntervalSeconds },
                                        set: { viewModel.updateSampleInterval($0) }
                                    ),
                                    in: 2 ... 15,
                                    step: 1
                                )

                                Text("\(Int(viewModel.config.sampleIntervalSeconds))s")
                                    .monospacedDigit()
                                    .frame(width: 42, alignment: .trailing)
                                    .foregroundStyle(palette.secondaryText)
                            }
                        }
                    }
                }
            }

            SettingsSectionCard(
                title: presentation.text("dashboard.runtime.title"),
                eyebrow: presentation.text("dashboard.runtime.eyebrow"),
                palette: palette
            ) {
                KeyValueGrid(items: runtimeSummaryItems, columns: 3, palette: palette)
            }

            SettingsSectionCard(
                title: presentation.text("dashboard.advantages.title"),
                eyebrow: presentation.text("dashboard.advantages.eyebrow"),
                palette: palette
            ) {
                VStack(alignment: .leading, spacing: 16) {
                    advantageRow(
                        title: presentation.text("dashboard.advantages.native_title"),
                        body: presentation.text("dashboard.advantages.native_body"),
                        symbol: "bolt.shield"
                    )
                    advantageRow(
                        title: presentation.text("dashboard.advantages.safety_title"),
                        body: presentation.text("dashboard.advantages.safety_body"),
                        symbol: "checkmark.shield"
                    )
                    advantageRow(
                        title: presentation.text("dashboard.advantages.monitor_title"),
                        body: presentation.text("dashboard.advantages.monitor_body"),
                        symbol: "waveform.path.ecg"
                    )
                }
            }
            .frame(maxWidth: 760, alignment: .leading)
        }
    }

    private var coolingView: some View {
        VStack(alignment: .leading, spacing: FanPilotTheme.Metrics.spacingL) {
            HeroPanel(
                eyebrow: presentation.text("cooling.hero.eyebrow"),
                title: presentation.text("cooling.hero.title"),
                summary: viewModel.controlAvailabilityText,
                palette: palette
            ) {
                DashboardMetricGrid(palette: palette) {
                    HeroMetricCard(
                        title: presentation.text("dashboard.metric.control_mode"),
                        value: presentation.controlMode(viewModel.config.preferredMode),
                        subtitle: viewModel.lastControlResultState,
                        systemImage: "switch.2",
                        palette: palette
                    )
                    HeroMetricCard(
                        title: presentation.text("settings.cooling.native_write"),
                        value: viewModel.nativeWriteState,
                        subtitle: viewModel.bridgePrivilegeText,
                        systemImage: "lock.shield",
                        palette: palette
                    )
                }
            }

            equalColumns {
                SettingsSectionCard(title: presentation.text("settings.cooling.strategy_title"), palette: palette) {
                    VStack(alignment: .leading, spacing: 18) {
                        ModeSegmentedControl(
                            selection: Binding(
                                get: { viewModel.config.preferredMode },
                                set: { viewModel.applyMode($0) }
                            ),
                            palette: palette
                        )

                        KeyValueGrid(
                            items: [
                                KeyValueItem(title: presentation.text("settings.cooling.daemon_runtime"), value: viewModel.daemonRuntimeState),
                                KeyValueItem(title: presentation.text("settings.cooling.native_write"), value: viewModel.nativeWriteState),
                                KeyValueItem(title: presentation.text("settings.cooling.last_control_result"), value: viewModel.lastControlResultState),
                            ],
                            columns: 1,
                            palette: palette
                        )

                        shortNote(viewModel.daemonRuntimeHint)
                        shortNote(viewModel.nativeWriteHint)
                    }
                }
            } secondary: {
                SettingsSectionCard(title: presentation.text("settings.cooling.manual_title"), palette: palette) {
                    VStack(alignment: .leading, spacing: 14) {
                        Text(presentation.text("settings.cooling.manual_subtitle"))
                            .font(.system(size: 12))
                            .foregroundStyle(palette.secondaryText)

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

                        CompactInfoCard(
                            title: presentation.text("settings.cooling.current_value"),
                            value: presentation.formattedRPM(Int(viewModel.manualRPM)),
                            detail: viewModel.canWriteFanTargets ? viewModel.lastControlResultState : viewModel.nativeWriteHint,
                            palette: palette
                        )

                        Button(presentation.text("button.apply_manual_rpm")) {
                            viewModel.applyManualRPM()
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!viewModel.canWriteFanTargets)
                    }
                }
            }

            SettingsSectionCard(title: presentation.text("settings.cooling.smart_auto_title"), palette: palette) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(presentation.text("settings.cooling.smart_auto_subtitle"))
                        .font(.system(size: 12))
                        .foregroundStyle(palette.secondaryText)

                    CompactInfoCard(
                        title: presentation.text("settings.cooling.smart_auto_title"),
                        value: presentation.text(
                            "settings.cooling.thresholds",
                            replacements: [
                                "cool": String(Int(viewModel.config.smartAutoCurve.coolThreshold)),
                                "warm": String(Int(viewModel.config.smartAutoCurve.warmThreshold)),
                                "hot": String(Int(viewModel.config.smartAutoCurve.hotThreshold)),
                                "critical": String(Int(viewModel.config.smartAutoCurve.criticalThreshold)),
                            ]
                        ),
                        detail: presentation.text(
                            "settings.cooling.hysteresis",
                            replacements: ["value": String(Int(viewModel.config.smartAutoCurve.hysteresis))]
                        ),
                        palette: palette
                    )
                }
            }
            .frame(maxWidth: 520, alignment: .leading)
        }
    }

    private var monitoringView: some View {
        VStack(alignment: .leading, spacing: FanPilotTheme.Metrics.spacingL) {
            HeroPanel(
                eyebrow: presentation.text("monitoring.hero.eyebrow"),
                title: presentation.text("monitoring.hero.title"),
                summary: presentation.text(
                    "settings.monitoring.last_updated",
                    replacements: ["value": viewModel.lastUpdatedText]
                ),
                palette: palette
            ) {
                DashboardMetricGrid(palette: palette) {
                    HeroMetricCard(
                        title: presentation.text("dashboard.metric.peak_temperature"),
                        value: peakTemperatureText,
                        subtitle: viewModel.snapshot.deviceName,
                        systemImage: "thermometer.medium",
                        palette: palette
                    )
                    HeroMetricCard(
                        title: presentation.text("dashboard.metric.primary_fan"),
                        value: primaryFanText,
                        subtitle: primaryFanLabel,
                        systemImage: "fanblades",
                        palette: palette
                    )
                }
            }

            equalColumns {
                SettingsSectionCard(title: presentation.text("settings.monitoring.temperature_title"), palette: palette) {
                    VStack(spacing: 12) {
                        ForEach(viewModel.snapshot.temperatures) { temperature in
                            TemperatureGauge(title: temperature.label, celsius: temperature.celsius, palette: palette)
                        }
                    }
                }
            } secondary: {
                SettingsSectionCard(title: presentation.text("settings.monitoring.fan_title"), palette: palette) {
                    VStack(spacing: 12) {
                        ForEach(viewModel.snapshot.fans) { fan in
                            FanRow(fan: fan, palette: palette)
                        }
                    }
                }
            }
        }
    }

    private var aboutView: some View {
        VStack(alignment: .leading, spacing: FanPilotTheme.Metrics.spacingL) {
            HeroPanel(
                eyebrow: presentation.text("about.hero.eyebrow"),
                title: "FanPilot",
                summary: presentation.text("settings.about.tagline"),
                palette: palette
            ) {
                Text(presentation.text("settings.about.description"))
                    .font(.system(size: 14))
                    .foregroundStyle(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: 760, alignment: .leading)

            equalColumns {
                SettingsSectionCard(title: presentation.text("settings.about.platform_title"), palette: palette) {
                    KeyValueGrid(items: aboutHardwareItems, columns: 1, palette: palette)
                }
            } secondary: {
                SettingsSectionCard(title: presentation.text("about.brand_title"), palette: palette) {
                    VStack(alignment: .leading, spacing: 16) {
                        advantageRow(
                            title: presentation.text("dashboard.advantages.native_title"),
                            body: presentation.text("dashboard.advantages.native_body"),
                            symbol: "bolt.shield"
                        )
                        advantageRow(
                            title: presentation.text("dashboard.advantages.safety_title"),
                            body: presentation.text("dashboard.advantages.safety_body"),
                            symbol: "checkmark.shield"
                        )
                    }
                }
            }
        }
    }

    private var actionRow: some View {
        HStack(spacing: 10) {
            Button(presentation.text("button.connect_normal_environment")) {
                viewModel.connectNormalEnvironment()
            }
            .buttonStyle(.borderedProminent)
            .disabled(!viewModel.canConnectNormalEnvironment)

            Button(presentation.text("button.refresh")) {
                viewModel.refreshNow()
            }
            .buttonStyle(.bordered)

            Button(presentation.text("button.restore_system")) {
                viewModel.restoreSystemControl()
            }
            .buttonStyle(.bordered)
        }
    }

    private func equalColumns<Primary: View, Secondary: View>(
        @ViewBuilder primary: () -> Primary,
        @ViewBuilder secondary: () -> Secondary
    ) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: FanPilotTheme.Metrics.spacingL) {
                primary()
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                secondary()
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)

            VStack(alignment: .leading, spacing: FanPilotTheme.Metrics.spacingL) {
                primary()
                secondary()
            }
        }
    }

    private func preferenceRow<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(palette.secondaryText)
                .frame(width: 88, alignment: .leading)
            content()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func advantageRow(title: String, body: String, symbol: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(palette.accent)
                .frame(width: 32, height: 32)
                .background(Circle().fill(palette.accentMuted))

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(palette.primaryText)
                Text(body)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.secondaryText)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func shortNote(_ value: String) -> some View {
        Text(value)
            .font(.system(size: 12))
            .foregroundStyle(palette.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func compactSummaryBlock(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(palette.secondaryText)
            Text(value)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(palette.primaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func sidebarTitle(for section: WorkspaceSection) -> String {
        switch section {
        case .dashboard:
            presentation.text("tab.dashboard")
        case .cooling:
            presentation.text("tab.cooling")
        case .monitoring:
            presentation.text("tab.monitoring")
        case .about:
            presentation.text("tab.about")
        }
    }

    private func sidebarSubtitle(for section: WorkspaceSection) -> String {
        switch section {
        case .dashboard:
            presentation.text("sidebar.dashboard_subtitle")
        case .cooling:
            presentation.text("sidebar.cooling_subtitle")
        case .monitoring:
            presentation.text("sidebar.monitoring_subtitle")
        case .about:
            presentation.text("sidebar.about_subtitle")
        }
    }

    private func sidebarImage(for section: WorkspaceSection) -> String {
        switch section {
        case .dashboard:
            "gauge.with.dots.needle.33percent"
        case .cooling:
            "fanblades"
        case .monitoring:
            "waveform.path.ecg"
        case .about:
            "sparkles"
        }
    }
}
