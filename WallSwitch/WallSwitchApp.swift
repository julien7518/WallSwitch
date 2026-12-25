import AppKit
import Carbon
import ServiceManagement
import SwiftUI

@main
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let model = AppModel()
    private var preferences: Preferences?
    private var window: NSWindow?
    private var statusItem: NSStatusItem?
    private var appearanceMenuItem: NSMenuItem?
    private var language = AppLanguage.current
    private var defaultsObserver: NSObjectProtocol?

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) {
            app.run()
        }
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        #if DEBUG
        if Self.isRunningTests { return }
        #endif
        let preferences = Preferences()
        preferences.onPresenceChange = { [weak self] in
            self?.applyPresence()
        }
        self.preferences = preferences
        preferences.activate()
        installMainMenu()
        observeLanguageChanges()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if DEBUG
        if Self.isRunningTests { return }
        #endif
        // Start observing even when a login launch keeps the window hidden.
        model.start()

        // The launch Apple Event is available once launching has finished.
        if Self.shouldShowWindowOnLaunch() {
            showMainWindow()
        }
    }

    /// Closing the window must not stop the appearance observer.
    func applicationShouldTerminateAfterLastWindowClosed(
        _ sender: NSApplication
    ) -> Bool {
        false
    }

    func applicationShouldHandleReopen(
        _ sender: NSApplication,
        hasVisibleWindows flag: Bool
    ) -> Bool {
        showMainWindow()
        return true
    }

    // MARK: - Window

    private func showMainWindow() {
        guard let preferences else { return }
        model.validateWallpapers()
        preferences.refreshLoginItemStatus()
        let window = self.window ?? makeMainWindow(preferences: preferences)
        self.window = window
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func makeMainWindow(preferences: Preferences) -> NSWindow {
        let hosting = NSHostingController(
            rootView: ContentView(model: model, preferences: preferences)
        )
        let window = NSWindow(contentViewController: hosting)
        window.styleMask = [
            .titled, .closable, .miniaturizable, .fullSizeContentView,
        ]
        window.title = "WallSwitch"
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.backgroundColor = .clear
        window.isOpaque = false
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.setContentSize(hosting.view.fittingSize)
        window.center()
        window.setFrameAutosaveName("WallSwitchMainWindow")
        return window
    }

    // MARK: - Dock and menu bar presence

    private func applyPresence() {
        guard let preferences else { return }

        let policy: NSApplication.ActivationPolicy =
            preferences.showDockIcon ? .regular : .accessory
        if NSApp.activationPolicy() != policy {
            NSApp.setActivationPolicy(policy)
            if let window, window.isVisible {
                NSApp.activate(ignoringOtherApps: true)
                window.makeKeyAndOrderFront(nil)
            }
        }

        if preferences.showMenuBarIcon {
            if statusItem == nil {
                statusItem = makeStatusItem()
            }
        } else if let statusItem {
            NSStatusBar.system.removeStatusItem(statusItem)
            self.statusItem = nil
        }
    }

    private func makeStatusItem() -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(
            withLength: NSStatusItem.squareLength
        )
        let image = NSImage(
            systemSymbolName: "circle.lefthalf.filled",
            accessibilityDescription: "WallSwitch"
        )
        image?.isTemplate = true
        item.button?.image = image
        item.menu = makeStatusMenu()
        return item
    }

    private func makeStatusMenu() -> NSMenu {
        let menu = NSMenu()
        menu.delegate = self

        let appearanceItem = NSMenuItem(
            title: "",
            action: #selector(toggleAppearanceFromStatusItem),
            keyEquivalent: ""
        )
        appearanceItem.target = self
        menu.addItem(appearanceItem)
        appearanceMenuItem = appearanceItem
        updateAppearanceMenuItem()

        menu.addItem(.separator())

        let openItem = NSMenuItem(
            title: localized("Open WallSwitch"),
            action: #selector(openFromStatusItem),
            keyEquivalent: ""
        )
        openItem.target = self
        menu.addItem(openItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: localized("Quit WallSwitch"),
            action: #selector(quitFromStatusItem),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)
        return menu
    }

    private func updateAppearanceMenuItem() {
        let target: AppearanceMode =
            SystemAppearance.current == .dark ? .light : .dark
        appearanceMenuItem?.title =
            target == .dark
            ? localized("Switch to Dark Mode")
            : localized("Switch to Light Mode")
        appearanceMenuItem?.image = NSImage(
            systemSymbolName: target == .dark ? "moon.fill" : "sun.max.fill",
            accessibilityDescription: nil
        )
    }

    @objc private func toggleAppearanceFromStatusItem() {
        let target: AppearanceMode =
            SystemAppearance.current == .dark ? .light : .dark
        guard SystemAppearance.set(target) else {
            showAppearanceError()
            return
        }
        updateAppearanceMenuItem()
    }

    private func showAppearanceError() {
        let alert = NSAlert()
        alert.messageText = localized("Couldn't change the appearance.")
        alert.informativeText = localized(
            "Allow WallSwitch to control System Events in System Settings > Privacy & Security > Automation."
        )
        alert.alertStyle = .warning
        alert.addButton(withTitle: localized("OK"))
        alert.runModal()
    }

    @objc private func openFromStatusItem() {
        showMainWindow()
    }

    @objc private func quitFromStatusItem() {
        NSApp.terminate(nil)
    }

    // MARK: - Launch behaviour

    /// A Finder/Dock/`open` launch brings a launch Apple Event and shows the
    /// window. A login-item launch is an `kAEOpenApplication` event carrying
    /// the `keyAELaunchedAsLogInItem` parameter; it stays hidden in the
    /// background as long as the login item is registered. A direct
    /// (development) launch with no login item still shows the window.
    private static func shouldShowWindowOnLaunch() -> Bool {
        let launchEvent = NSAppleEventManager.shared().currentAppleEvent
        if isLoginItemLaunch(launchEvent) {
            return false
        }
        if launchEvent != nil {
            return true
        }
        let status = SMAppService.mainApp.status
        return status != .enabled && status != .requiresApproval
    }

    /// Login-item launches are reported through the `keyAELaunchedAsLogInItem`
    /// parameter of the `kAEOpenApplication` launch event.
    private static func isLoginItemLaunch(_ event: NSAppleEventDescriptor?) -> Bool {
        guard let event else { return false }
        guard event.eventID == kAEOpenApplication else { return false }
        guard let parameter = event.paramDescriptor(forKeyword: keyAEPropData) else {
            return false
        }
        return parameter.enumCodeValue == keyAELaunchedAsLogInItem
    }

    // MARK: - Main menu

    private func installMainMenu() {
        let mainMenu = NSMenu()

        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        let appMenu = NSMenu()
        appMenu.addItem(
            withTitle: localized("About WallSwitch"),
            action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(.separator())
        appMenu.addItem(
            withTitle: localized("Hide WallSwitch"),
            action: #selector(NSApplication.hide(_:)),
            keyEquivalent: "h"
        )
        let hideOthersItem = NSMenuItem(
            title: localized("Hide Others"),
            action: #selector(NSApplication.hideOtherApplications(_:)),
            keyEquivalent: "h"
        )
        hideOthersItem.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(hideOthersItem)
        appMenu.addItem(
            withTitle: localized("Show All"),
            action: #selector(NSApplication.unhideAllApplications(_:)),
            keyEquivalent: ""
        )
        appMenu.addItem(.separator())
        appMenu.addItem(
            withTitle: localized("Quit WallSwitch"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        appMenuItem.submenu = appMenu

        let windowMenuItem = NSMenuItem()
        mainMenu.addItem(windowMenuItem)
        let windowMenu = NSMenu(title: localized("Window"))
        windowMenu.addItem(
            withTitle: localized("Close"),
            action: #selector(NSWindow.performClose(_:)),
            keyEquivalent: "w"
        )
        windowMenu.addItem(
            withTitle: localized("Minimize"),
            action: #selector(NSWindow.performMiniaturize(_:)),
            keyEquivalent: "m"
        )
        windowMenuItem.submenu = windowMenu
        NSApp.windowsMenu = windowMenu

        NSApp.mainMenu = mainMenu
    }

    #if DEBUG
    private static var isRunningTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || NSClassFromString("XCTestCase") != nil
    }
    #endif

    // MARK: - Localization

    private func localized(_ key: String.LocalizationValue) -> String {
        String(localized: key, locale: AppLanguage.currentLocale)
    }

    /// AppKit menus and alerts don't read SwiftUI's environment locale, so
    /// rebuild them when the stored language preference changes.
    private func observeLanguageChanges() {
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.applyLanguageIfNeeded()
            }
        }
    }

    private func applyLanguageIfNeeded() {
        let current = AppLanguage.current
        guard current != language else { return }
        language = current
        installMainMenu()
        if let statusItem {
            statusItem.menu = makeStatusMenu()
        }
    }
}

extension AppDelegate: NSWindowDelegate {
    func windowWillClose(_ notification: Notification) {
        let closing = notification.object as? NSWindow
        Task { [weak self, weak closing] in
            if self?.window === closing {
                self?.window = nil
            }
        }
    }
}

extension AppDelegate: NSMenuDelegate {
    func menuWillOpen(_ menu: NSMenu) {
        updateAppearanceMenuItem()
    }
}
