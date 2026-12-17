import AppKit

@MainActor
enum SystemAppearance {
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
        guard let script = NSAppleScript(source: source) else { return false }
        var error: NSDictionary?
        script.executeAndReturnError(&error)
        return error == nil
    }
}

@MainActor
struct WallpaperApplier {
    private let workspace = NSWorkspace.shared

    /// Applies `url` to every connected display. Screens that already show the
    /// image are left untouched unless `force` is true.
    @discardableResult
    func apply(
        _ url: URL,
        force: Bool = false,
        screens: [NSScreen] = NSScreen.screens
    ) -> Bool {
        let target = url.resolvingSymlinksInPath().standardizedFileURL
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
                succeeded = false
            }
        }

        return succeeded
    }
}
