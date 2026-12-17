import AppKit
import Observation
import ServiceManagement

@MainActor
@Observable
final class Preferences {
    private enum Key {
        static let didSetupLoginItem = "didInitialLoginItemSetup"
        static let showDockIcon = "showDockIcon"
        static let showMenuBarIcon = "showMenuBarIcon"
    }

    private static let approvalIssue: LocalizedStringResource =
        "Allow WallSwitch in System Settings > General > Login Items."
    private static let moveToApplicationsIssue: LocalizedStringResource =
        "Move WallSwitch to Applications to enable open at login."
    private static let setupFailureIssue: LocalizedStringResource =
        "Couldn't enable open at login."
    private static let disableFailureIssue: LocalizedStringResource =
        "Couldn't disable open at login."

    private(set) var openAtLogin = false
    private(set) var showDockIcon: Bool
    private(set) var showMenuBarIcon: Bool
    private(set) var loginIssue: LocalizedStringResource?

    @ObservationIgnored var onPresenceChange: (() -> Void)?

    private let defaults: UserDefaults
    private let allowsSystemChanges: Bool

    init(
        defaults: UserDefaults = .standard,
        openAtLogin: Bool = false,
        allowsSystemChanges: Bool = true
    ) {
        self.defaults = defaults
        self.allowsSystemChanges = allowsSystemChanges
        self.openAtLogin = openAtLogin
        showDockIcon = defaults.bool(forKey: Key.showDockIcon)
        showMenuBarIcon = defaults.bool(forKey: Key.showMenuBarIcon)
    }

    func activate() {
        loginIssue = nil
        setupLoginItemOnFirstLaunch()
        refreshLoginItemStatus()
        onPresenceChange?()
    }

    /// Reads the live registration state from the system, since the user can
    /// change it at any time in System Settings.
    func refreshLoginItemStatus() {
        let status = SMAppService.mainApp.status
        openAtLogin = status == .enabled || status == .requiresApproval

        switch status {
        case .enabled:
            loginIssue = nil
        case .requiresApproval:
            loginIssue = Self.approvalIssue
        case .notRegistered, .notFound:
            if !Self.isInApplicationsFolder {
                // Only point out the location when the app hasn't been set up
                // yet; don't nag after the user deliberately turned it off.
                loginIssue =
                    defaults.bool(forKey: Key.didSetupLoginItem)
                    ? nil
                    : Self.moveToApplicationsIssue
            } else if loginIssue == Self.approvalIssue
                || loginIssue == Self.moveToApplicationsIssue
            {
                loginIssue = nil
            }
        @unknown default:
            break
        }
    }

    func setOpenAtLogin(_ enabled: Bool) {
        guard enabled != openAtLogin else { return }

        guard allowsSystemChanges else {
            openAtLogin = enabled
            loginIssue = nil
            return
        }

        if enabled && !Self.isInApplicationsFolder {
            refreshLoginItemStatus()
            return
        }

        let service = SMAppService.mainApp
        loginIssue = nil

        if enabled {
            if service.status == .requiresApproval {
                refreshLoginItemStatus()
                return
            }
            do {
                try service.register()
            } catch {
                loginIssue = Self.setupFailureIssue
                return
            }

            let status = service.status
            if status == .enabled {
                openAtLogin = true
                loginIssue = nil
                defaults.set(true, forKey: Key.didSetupLoginItem)
            } else if status == .requiresApproval {
                openAtLogin = true
                loginIssue = Self.approvalIssue
                defaults.set(true, forKey: Key.didSetupLoginItem)
            } else {
                openAtLogin = false
                loginIssue = Self.setupFailureIssue
            }
        } else {
            if service.status == .enabled || service.status == .requiresApproval
            {
                do {
                    try service.unregister()
                } catch {
                    loginIssue = Self.disableFailureIssue
                    return
                }
            }

            openAtLogin = false
            loginIssue = nil
            // Turning the login item off is a user decision; never register it
            // again on our own afterwards.
            defaults.set(true, forKey: Key.didSetupLoginItem)
        }
    }

    func setShowDockIcon(_ enabled: Bool) {
        guard enabled != showDockIcon else { return }
        showDockIcon = enabled
        guard allowsSystemChanges else { return }
        defaults.set(enabled, forKey: Key.showDockIcon)
        onPresenceChange?()
    }

    func setShowMenuBarIcon(_ enabled: Bool) {
        guard enabled != showMenuBarIcon else { return }
        showMenuBarIcon = enabled
        guard allowsSystemChanges else { return }
        defaults.set(enabled, forKey: Key.showMenuBarIcon)
        onPresenceChange?()
    }

    // MARK: - Login item

    /// Registers the app as a login item once on first launch, defaulting to
    /// enabled. The flag is only stored after a successful registration so a
    /// failure is retried on the next launch. Afterwards the switch simply
    /// mirrors `SMAppService.mainApp.status`.
    private func setupLoginItemOnFirstLaunch() {
        guard !defaults.bool(forKey: Key.didSetupLoginItem) else { return }
        guard Self.isInApplicationsFolder else { return }

        let service = SMAppService.mainApp
        if service.status == .enabled || service.status == .requiresApproval {
            defaults.set(true, forKey: Key.didSetupLoginItem)
            return
        }

        do {
            try service.register()
        } catch {
            loginIssue = Self.setupFailureIssue
            return
        }

        let status = service.status
        if status == .enabled || status == .requiresApproval {
            defaults.set(true, forKey: Key.didSetupLoginItem)
        } else {
            loginIssue = Self.setupFailureIssue
        }
    }

    /// Login items only work reliably when the app lives in Applications;
    /// refusing other locations keeps dev builds from registering themselves.
    private static var isInApplicationsFolder: Bool {
        let folder = Bundle.main.bundleURL
            .deletingLastPathComponent()
            .resolvingSymlinksInPath()
            .standardizedFileURL
            .path
        let home = FileManager.default.homeDirectoryForCurrentUser
            .resolvingSymlinksInPath()
            .standardizedFileURL
            .path
        return folder == "/Applications" || folder == home + "/Applications"
    }
}

#if DEBUG
extension Preferences {
    /// A side-effect-free preferences object for SwiftUI previews.
    static func preview(
        openAtLogin: Bool = true,
        showDockIcon: Bool = false,
        showMenuBarIcon: Bool = true,
        loginIssue: LocalizedStringResource? = nil
    ) -> Preferences {
        let defaults = UserDefaults(suiteName: "com.julien.WallSwitch.preview")!
        defaults.set(showDockIcon, forKey: Key.showDockIcon)
        defaults.set(showMenuBarIcon, forKey: Key.showMenuBarIcon)
        let preferences = Preferences(
            defaults: defaults,
            openAtLogin: openAtLogin,
            allowsSystemChanges: false
        )
        preferences.loginIssue = loginIssue
        return preferences
    }
}
#endif
