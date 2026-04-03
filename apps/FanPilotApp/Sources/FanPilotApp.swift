import AppKit
import Foundation
import ServiceManagement
import SwiftUI

@main
struct FanPilotApp: App {
    @NSApplicationDelegateAdaptor(AppLaunchCoordinator.self) private var appLaunchCoordinator
    @StateObject private var viewModel = FanPilotDashboardViewModel()

    init() {
        if CommandBootstrap.handleIfNeeded(arguments: CommandLine.arguments) {
            exit(0)
        }
    }

    var body: some Scene {
        let _ = AppWindowCoordinator.shared.configure(with: viewModel)

        MenuBarExtra {
            StatusMenuContentView(viewModel: viewModel)
                .onAppear {
                    viewModel.start()
                }
        }
    label: {
            MenuBarStatusLabel(viewModel: viewModel)
        }
        .menuBarExtraStyle(.window)
    }
}

private enum CommandBootstrap {
    private static let daemonPlistName = "com.combat.FanPilot.daemon.plist"

    static func handleIfNeeded(arguments: [String]) -> Bool {
        if arguments.contains("--register-daemon") {
            let daemon = SMAppService.daemon(plistName: daemonPlistName)
            do {
                try daemon.register()
                print("REGISTERED:\(daemon.status.rawValue)")
            } catch {
                fputs("REGISTER_ERROR:\(error.localizedDescription)\n", stderr)
                exit(1)
            }
            return true
        }

        if arguments.contains("--daemon-status") {
            let daemon = SMAppService.daemon(plistName: daemonPlistName)
            print("DAEMON_STATUS:\(daemon.status.rawValue)")
            return true
        }

        return false
    }
}

@MainActor
final class AppWindowCoordinator {
    static let shared = AppWindowCoordinator()

    private var viewModel: FanPilotDashboardViewModel?
    private var windowController: NSWindowController?

    private init() {}

    @discardableResult
    func configure(with viewModel: FanPilotDashboardViewModel) -> Self {
        self.viewModel = viewModel
        return self
    }

    func showSettingsWindow() {
        guard let viewModel else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                self.showSettingsWindow()
            }
            return
        }

        let controller = makeWindowController(for: viewModel)
        controller.window?.title = viewModel.settingsWindowTitle
        controller.showWindow(nil)
        controller.window?.makeKeyAndOrderFront(nil)
        controller.window?.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
    }

    private func makeWindowController(for viewModel: FanPilotDashboardViewModel) -> NSWindowController {
        if let windowController {
            return windowController
        }

        let hostingController = NSHostingController(rootView: SettingsWindowView(viewModel: viewModel))
        let window = NSWindow(contentViewController: hostingController)
        window.identifier = NSUserInterfaceItemIdentifier("FanPilotSettingsWindow")
        window.title = viewModel.settingsWindowTitle
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.isReleasedWhenClosed = false
        window.level = .normal
        window.toolbarStyle = .unifiedCompact
        window.setContentSize(NSSize(width: 1220, height: 820))
        window.minSize = NSSize(width: 1040, height: 720)
        window.center()

        let controller = NSWindowController(window: window)
        controller.shouldCascadeWindows = false
        windowController = controller
        return controller
    }
}

private struct MenuBarStatusLabel: View {
    @ObservedObject var viewModel: FanPilotDashboardViewModel

    var body: some View {
        HStack(spacing: 6) {
            menuBarIcon

            if let label = viewModel.menuBarDisplayText {
                Text(label)
                    .font(.system(size: 12, weight: .semibold))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .frame(minWidth: viewModel.menuBarDisplayText == nil ? 22 : 68, minHeight: 22, alignment: .center)
        .contentShape(Rectangle())
    }

    private var menuBarIcon: some View {
        Image(nsImage: resolvedMenuBarImage)
            .renderingMode(.template)
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fit)
            .frame(width: 15, height: 15, alignment: .center)
            .foregroundStyle(.primary)
            .accessibilityHidden(true)
    }

    private var resolvedMenuBarImage: NSImage {
        let descriptor = menuBarIconDescriptor(for: viewModel.config.preferredMenuBarIconStyle)
        return Self.loadTemplateMenuBarImage(
            assetName: descriptor.assetName,
            fallbackSymbol: descriptor.fallbackSymbol
        )
    }

    private func menuBarIconDescriptor(for style: MenuBarIconStyle) -> (assetName: String, fallbackSymbol: String) {
        switch style {
        case .fan:
            return ("MenuBarFan", "fanblades")
        case .gauge:
            return ("MenuBarGauge", "gauge.with.dots.needle.33percent")
        case .thermometer:
            return ("MenuBarThermometer", "thermometer.medium")
        }
    }

    private static func loadTemplateMenuBarImage(assetName: String, fallbackSymbol: String) -> NSImage {
        if let image = templateAssetImage(named: assetName) {
            return image
        }

        if let image = templateSymbolImage(named: fallbackSymbol) {
            return image
        }

        return templateSymbolImage(named: "fanblades") ?? NSImage()
    }

    private static func templateAssetImage(named assetName: String) -> NSImage? {
        guard
            let image = NSImage(named: NSImage.Name(assetName))?.copy() as? NSImage,
            image.size.width > 0,
            image.size.height > 0,
            image.tiffRepresentation != nil
        else {
            return nil
        }

        image.isTemplate = true
        image.size = NSSize(width: 18, height: 18)
        return image
    }

    private static func templateSymbolImage(named symbolName: String) -> NSImage? {
        guard let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil) else {
            return nil
        }

        image.isTemplate = true
        image.size = NSSize(width: 18, height: 18)
        return image
    }
}

private final class AppLaunchCoordinator: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
            AppWindowCoordinator.shared.showSettingsWindow()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        AppWindowCoordinator.shared.showSettingsWindow()
        return true
    }
}
