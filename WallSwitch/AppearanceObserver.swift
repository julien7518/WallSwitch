import AppKit

/// Watches the few system events that can change which wallpaper should be
/// visible. There is no polling and no timer: the app sleeps until one of these
/// notifications arrives.
@MainActor
final class AppearanceObserver {
    private let onChange: () -> Void
    private var tokens: [NSObjectProtocol] = []
    private var isObserving = false

    init(onChange: @escaping @MainActor () -> Void) {
        self.onChange = onChange
    }

    func start() {
        guard !isObserving else { return }
        isObserving = true

        // Posted by the system whenever the Light/Dark/Auto appearance changes.
        // It is the notification every wallpaper utility relies on and is
        // delivered without polling.
        let distributed = DistributedNotificationCenter.default()
        tokens.append(
            distributed.addObserver(
                forName: Notification.Name(
                    "AppleInterfaceThemeChangedNotification"
                ),
                object: nil,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.onChange() }
            }
        )

        let workspace = NSWorkspace.shared.notificationCenter

        // The appearance may have changed while the Mac was asleep.
        tokens.append(
            workspace.addObserver(
                forName: NSWorkspace.didWakeNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.onChange() }
            }
        )

        // Displays added, removed, or reconfigured need the current image.
        tokens.append(
            NotificationCenter.default.addObserver(
                forName: NSApplication.didChangeScreenParametersNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.onChange() }
            }
        )

        // Logging back in (or fast user switching) restores the desktop.
        tokens.append(
            workspace.addObserver(
                forName: NSWorkspace.sessionDidBecomeActiveNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.onChange() }
            }
        )
    }
}
