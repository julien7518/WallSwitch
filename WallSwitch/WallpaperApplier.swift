import AppKit
import os

@MainActor
enum SystemAppearance {
    private static let logger = Logger(
        subsystem: "com.julien.WallSwitch",
        category: "Appearance"
    )

    /// The system-wide appearance, driven by the user's Light/Dark/Auto setting.
    static var current: AppearanceMode {
        let style = UserDefaults.standard.string(forKey: "AppleInterfaceStyle")
        return style?.caseInsensitiveCompare("Dark") == .orderedSame
            ? .dark : .light
    }

    /// Switches the system-wide appearance. Requires the Automation permission
    /// for System Events, which macOS asks for on first use.
    @discardableResult
    static func set(_ mode: AppearanceMode) -> Bool {
        let darkMode = mode == .dark ? "true" : "false"
        let source = """
            tell application "System Events" to tell appearance preferences to set dark mode to \(darkMode)
            """
        guard let script = NSAppleScript(source: source) else {
            Self.logger.error("Could not create the appearance script.")
            return false
        }
        var error: NSDictionary?
        script.executeAndReturnError(&error)
        if let error {
            let number = error[NSAppleScript.errorNumber] as? Int ?? 0
            let message =
                error[NSAppleScript.errorMessage] as? String
                ?? "Unknown error"
            Self.logger.error(
                "Failed to switch appearance (\(number, privacy: .public)): \(message, privacy: .public)"
            )
            return false
        }
        return true
    }
}

@MainActor
struct WallpaperApplier {
    private let workspace = NSWorkspace.shared

    private static let logger = Logger(
        subsystem: "com.julien.WallSwitch",
        category: "Wallpaper"
    )

    /// Applies `url` to every connected display. Screens that already show the
    /// image are left untouched unless `force` is true.
    @discardableResult
    func apply(
        _ url: URL,
        force: Bool = false,
        screens: [NSScreen] = NSScreen.screens
    ) -> Bool {
        let target = url.resolvingSymlinksInPath().standardizedFileURL
        guard FileManager.default.fileExists(atPath: target.path) else {
            Self.logger.error("Wallpaper file is missing.")
            return false
        }

        var succeeded = true

        for screen in screens {
            if !force,
                let current = workspace.desktopImageURL(for: screen)?
                    .resolvingSymlinksInPath().standardizedFileURL,
                current == target
            {
                continue
            }

            // Preserve the user's existing scaling and clipping choices.
            let options =
                workspace.desktopImageOptions(for: screen)
                ?? [
                    .imageScaling: NSImageScaling.scaleProportionallyUpOrDown
                        .rawValue
                ]

            do {
                try workspace.setDesktopImageURL(
                    url,
                    for: screen,
                    options: options
                )
            } catch {
                Self.logger.error(
                    "Failed to set the wallpaper: \(error.localizedDescription, privacy: .public)"
                )
                succeeded = false
            }
        }

        return succeeded
    }
}
