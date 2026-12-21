import AppKit
import Observation
import UniformTypeIdentifiers
import os

@MainActor
@Observable
final class AppModel {
    struct Slot {
        var wallpaper: StoredWallpaper?
        var importError: LocalizedStringResource?
        var isUnavailable = false
        var isBusy = false
        /// Incremented whenever the stored file is replaced, so views can
        /// reload the preview even when the file URL stays the same.
        var revision = 0
    }

    private(set) var light: Slot
    private(set) var dark: Slot
    private(set) var currentMode: AppearanceMode
    private(set) var applyIssue: LocalizedStringResource?

    private let library: WallpaperLibrary
    private let applier: WallpaperApplier
    private let appliesWallpapers: Bool
    private var observer: AppearanceObserver?
    private var hasStarted = false

    private static let logger = Logger(
        subsystem: "com.julien.WallSwitch",
        category: "AppModel"
    )

    init(
        library: WallpaperLibrary = WallpaperLibrary(),
        light: Slot? = nil,
        dark: Slot? = nil,
        currentMode: AppearanceMode? = nil,
        appliesWallpapers: Bool = true
    ) {
        self.library = library
        self.applier = WallpaperApplier()
        self.light = light ?? Self.initialSlot(for: .light, library: library)
        self.dark = dark ?? Self.initialSlot(for: .dark, library: library)
        self.currentMode = currentMode ?? SystemAppearance.current
        self.appliesWallpapers = appliesWallpapers
    }

    private static func initialSlot(
        for mode: AppearanceMode,
        library: WallpaperLibrary
    ) -> Slot {
        if let wallpaper = library.storedWallpaper(for: mode) {
            return Slot(wallpaper: wallpaper)
        }
        let unavailable = library.hasWallpaperRecord(for: mode)
        if unavailable {
            logger.error(
                "Stored \(mode.rawValue, privacy: .public) wallpaper is unavailable."
            )
        }
        return Slot(isUnavailable: unavailable)
    }

    /// Starts watching the system. Safe to call more than once.
    func start() {
        guard appliesWallpapers else { return }
        guard !hasStarted else { return }
        hasStarted = true

        observer = AppearanceObserver { [weak self] in
            self?.reconcile()
        }
        observer?.start()

        reconcile()
    }

    /// Makes the desktop match the current appearance. Called on launch, on
    /// appearance changes, on wake, on login, and when displays change.
    func reconcile() {
        let mode = SystemAppearance.current
        currentMode = mode
        validateWallpapers()
        let current = slot(for: mode)
        guard let wallpaper = current.wallpaper, !current.isUnavailable else {
            applyIssue = nil
            return
        }
        apply(wallpaper, force: false)
    }

    /// Checks that both configured wallpaper files are still present and
    /// readable. Keeps the stored configuration untouched so the user can
    /// pick a replacement for an unavailable slot.
    func validateWallpapers() {
        validate(.light)
        validate(.dark)
    }

    private func validate(_ mode: AppearanceMode) {
        let current = slot(for: mode)
        let isAvailable: Bool
        if let wallpaper = current.wallpaper {
            isAvailable = Self.isAvailable(wallpaper.url)
        } else {
            isAvailable = !library.hasWallpaperRecord(for: mode)
        }

        let unavailable = !isAvailable
        guard current.isUnavailable != unavailable else { return }
        update(mode) { $0.isUnavailable = unavailable }
        if unavailable {
            Self.logger.error(
                "Stored \(mode.rawValue, privacy: .public) wallpaper is unavailable."
            )
        }
    }

    private nonisolated static func isAvailable(_ url: URL) -> Bool {
        guard
            let values = try? url.resourceValues(forKeys: [
                .isRegularFileKey, .isReadableKey,
            ])
        else {
            return false
        }
        return values.isRegularFile == true && values.isReadable != false
    }

    func chooseImage(for mode: AppearanceMode) {
        guard !slot(for: mode).isBusy else { return }

        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.canCreateDirectories = false
        let locale = AppLanguage.currentLocale
        let modeTitle = mode.title(in: locale)
        panel.prompt = String(localized: "Choose", locale: locale)
        panel.message = String(
            localized: "Choose an image for \(modeTitle).",
            locale: locale
        )

        guard panel.runModal() == .OK, let url = panel.url else { return }
        importImage(url, for: mode)
    }

    func removeImage(for mode: AppearanceMode) {
        guard !slot(for: mode).isBusy else { return }

        do {
            try library.removeWallpaper(for: mode)
        } catch {
            update(mode) {
                $0.importError =
                    (error as? WallpaperLibraryError)?.message
                    ?? WallpaperLibraryError.removalFailed.message
            }
            return
        }
        applyIssue = nil
        update(mode) {
            $0.wallpaper = nil
            $0.importError = nil
            $0.isUnavailable = false
        }
    }

    private func importImage(_ url: URL, for mode: AppearanceMode) {
        update(mode) {
            $0.isBusy = true
            $0.importError = nil
        }

        let library = self.library
        Task {
            let result: Result<StoredWallpaper, Error> = await Task.detached(
                priority: .userInitiated
            ) {
                Result { try library.importImage(from: url, for: mode) }
            }.value

            update(mode) { $0.isBusy = false }

            switch result {
            case .success(let stored):
                update(mode) {
                    $0.wallpaper = stored
                    $0.isUnavailable = false
                    $0.revision += 1
                }
                if SystemAppearance.current == mode {
                    apply(stored, force: true)
                }
            case .failure(let error):
                update(mode) {
                    $0.importError =
                        (error as? WallpaperLibraryError)?.message
                        ?? WallpaperLibraryError.storageUnavailable.message
                }
            }
        }
    }

    private func apply(_ wallpaper: StoredWallpaper, force: Bool) {
        guard appliesWallpapers else {
            applyIssue = nil
            return
        }
        if applier.apply(wallpaper.url, force: force) {
            applyIssue = nil
        } else {
            applyIssue = "The wallpaper couldn't be changed."
        }
    }

    private func slot(for mode: AppearanceMode) -> Slot {
        mode == .light ? light : dark
    }

    private func update(_ mode: AppearanceMode, _ change: (inout Slot) -> Void)
    {
        var value = slot(for: mode)
        change(&value)
        switch mode {
        case .light: light = value
        case .dark: dark = value
        }
    }
}

#if DEBUG
extension AppModel {
    /// A side-effect-free model for SwiftUI previews.
    static func preview(
        light: Slot? = nil,
        dark: Slot? = nil,
        currentMode: AppearanceMode = .light,
        applyIssue: LocalizedStringResource? = nil
    ) -> AppModel {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WallSwitchPreviewLibrary", isDirectory: true)
        let model = AppModel(
            library: WallpaperLibrary(directory: directory),
            light: light ?? Slot(),
            dark: dark ?? Slot(),
            currentMode: currentMode,
            appliesWallpapers: false
        )
        model.applyIssue = applyIssue
        return model
    }
}
#endif
