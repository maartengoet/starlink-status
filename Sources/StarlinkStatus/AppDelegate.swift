import AppKit
import Combine
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private let settings: AppSettings
    private let monitor: StarlinkMonitor
    private let notificationController = StarlinkNotificationController()
    private let loginItemController = LoginItemController()
    private var settingsWindowController: NSWindowController?
    private var cancellables = Set<AnyCancellable>()

    override init() {
        let settings = AppSettings()
        self.settings = settings
        monitor = StarlinkMonitor(provider: Self.makeProvider(endpoint: settings.dishEndpoint))
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        configureStatusItem()
        configureNotifications()
        configureLaunchAtLogin()
        configurePopover()
        updatePopoverSize()
        monitor.start()
        refreshNotificationAuthorization()
        refreshLaunchAtLoginStatus()
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        refreshNotificationAuthorization()
        refreshLaunchAtLoginStatus()
    }

    private func configureStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        guard let button = statusItem.button else {
            return
        }

        button.target = self
        button.action = #selector(togglePopover(_:))
        button.imagePosition = .imageOnly
        button.toolTip = "Starlink Status"

        monitor.$snapshot
            .combineLatest(settings.$language)
            .sink { [weak self] snapshot, language in
                Task { @MainActor in
                    self?.renderStatusItem(snapshot, language: language)
                }
            }
            .store(in: &cancellables)

        settings.$language
            .sink { [weak self] language in
                Task { @MainActor in
                    self?.settingsWindowController?.window?.title = L10n(language: language).settingsTitle
                }
            }
            .store(in: &cancellables)

        settings.$fontSize
            .sink { [weak self] _ in
                Task { @MainActor in
                    self?.updatePopoverSize()
                }
            }
            .store(in: &cancellables)

        settings.$dishEndpoint
            .sink { [weak self] endpoint in
                Task { @MainActor in
                    self?.monitor.useProvider(Self.makeProvider(endpoint: endpoint))
                }
            }
            .store(in: &cancellables)
    }

    private func configureNotifications() {
        settings.$notificationsEnabled
            .removeDuplicates()
            .sink { [weak self] enabled in
                Task { @MainActor in
                    self?.updateNotifications(enabled: enabled)
                }
            }
            .store(in: &cancellables)

        monitor.$snapshot
            .combineLatest(settings.$language)
            .sink { [weak self] snapshot, language in
                Task { @MainActor in
                    self?.notificationController.handle(snapshot: snapshot, language: language)
                }
            }
            .store(in: &cancellables)
    }

    private func configureLaunchAtLogin() {
        settings.$launchAtLoginEnabled
            .removeDuplicates()
            .dropFirst()
            .sink { [weak self] enabled in
                Task { @MainActor in
                    self?.updateLaunchAtLogin(enabled: enabled)
                }
            }
            .store(in: &cancellables)
    }

    private func updateNotifications(enabled: Bool) {
        notificationController.setEnabled(false)

        guard enabled else {
            settings.notificationsPermissionDenied = false
            return
        }

        notificationController.requestAuthorization { [weak self] granted in
            Task { @MainActor in
                guard let self else {
                    return
                }

                if granted {
                    self.settings.notificationsPermissionDenied = false
                    self.notificationController.setEnabled(true)
                    self.notificationController.prime(with: self.monitor.snapshot)
                } else {
                    self.settings.notificationsPermissionDenied = true
                    self.notificationController.setEnabled(false)
                }
            }
        }
    }

    private func refreshNotificationAuthorization() {
        notificationController.authorizationState { [weak self] state in
            Task { @MainActor in
                guard let self else {
                    return
                }

                switch state {
                case .allowed:
                    self.settings.notificationsPermissionDenied = false
                    if self.settings.notificationsEnabled {
                        self.notificationController.setEnabled(true)
                        self.notificationController.prime(with: self.monitor.snapshot)
                    }
                case .denied:
                    self.settings.notificationsPermissionDenied = self.settings.notificationsEnabled
                    self.notificationController.setEnabled(false)
                case .notDetermined:
                    self.settings.notificationsPermissionDenied = false
                    self.notificationController.setEnabled(false)
                }
            }
        }
    }

    private func updateLaunchAtLogin(enabled: Bool) {
        do {
            try loginItemController.setEnabled(enabled)
        } catch {
            NSLog("Starlink Status launch-at-login update failed: \(error.localizedDescription)")
        }

        refreshLaunchAtLoginStatus()
    }

    private func refreshLaunchAtLoginStatus() {
        switch loginItemController.status() {
        case .enabled:
            settings.launchAtLoginEnabled = true
            settings.launchAtLoginRequiresApproval = false
        case .disabled:
            settings.launchAtLoginEnabled = false
            settings.launchAtLoginRequiresApproval = false
        case .requiresApproval:
            settings.launchAtLoginEnabled = true
            settings.launchAtLoginRequiresApproval = true
        }
    }

    private func configurePopover() {
        let actions = PopoverActions(
            refresh: { [weak self] in self?.monitor.refreshNow() },
            copyDiagnostics: { [weak self] in self?.copyDiagnostics() },
            openSettings: { [weak self] in self?.openSettings() },
            quit: { NSApp.terminate(nil) }
        )

        popover.behavior = .transient
        popover.contentSize = PopoverLayout(fontSize: settings.fontSize).contentSize
        popover.contentViewController = NSHostingController(
            rootView: PopoverView(monitor: monitor, settings: settings, actions: actions)
        )
    }

    private func updatePopoverSize() {
        popover.contentSize = PopoverLayout(fontSize: settings.fontSize).contentSize
    }

    private static func makeProvider(endpoint: String) -> StarlinkDataProvider {
        if #available(macOS 15.0, *) {
            return LocalStarlinkProvider(endpoint: endpoint)
        } else {
            return UnavailableStarlinkProvider(reason: "Local Starlink gRPC requires macOS 15 or newer.")
        }
    }

    private func renderStatusItem(_ snapshot: StarlinkSnapshot, language: AppLanguage) {
        guard let button = statusItem.button else {
            return
        }

        button.image = SatelliteStatusIcon.make(for: snapshot.healthLevel)
        button.title = ""
        button.toolTip = L10n(language: language).menuBarTooltip(snapshot)
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        if popover.isShown {
            popover.performClose(sender)
            return
        }

        guard let button = statusItem.button else {
            return
        }

        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    private func copyDiagnostics() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(monitor.snapshot.diagnosticsText, forType: .string)
    }

    private func openSettings() {
        refreshNotificationAuthorization()
        refreshLaunchAtLoginStatus()

        if let settingsWindowController {
            settingsWindowController.showWindow(nil)
            settingsWindowController.window?.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        let hostingController = NSHostingController(
            rootView: SettingsView(settings: settings) { [weak self] in
                self?.settingsWindowController?.close()
            }
        )
        let window = NSWindow(contentViewController: hostingController)
        window.title = L10n(language: settings.language).settingsTitle
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()

        let windowController = NSWindowController(window: window)
        settingsWindowController = windowController
        windowController.showWindow(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}
