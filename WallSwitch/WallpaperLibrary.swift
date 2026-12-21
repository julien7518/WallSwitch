import Foundation
import ImageIO
import os
import UniformTypeIdentifiers

enum AppearanceMode: String, CaseIterable, Identifiable, Sendable {
    case light
    case dark

    nonisolated var id: String { rawValue }

    nonisolated var title: LocalizedStringResource {
        switch self {
        case .light: "Light Mode"
        case .dark: "Dark Mode"
        }
    }

    nonisolated func title(in locale: Locale) -> String {
        var resource = title
        resource.locale = locale
        return String(localized: resource)
    }

    nonisolated var filePrefix: String {
        switch self {
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    nonisolated var displayNameKey: String {
        "wallpaper.\(rawValue).displayName"
    }
}

nonisolated struct StoredWallpaper: Equatable, Sendable {
    let url: URL
    let displayName: String
}

nonisolated enum WallpaperLibraryError: Error, Equatable {
    case notReadable
    case unsupportedImage
    case storageUnavailable
    case removalFailed

    var message: LocalizedStringResource {
        switch self {
        case .notReadable:
            "The file can't be read."
        case .unsupportedImage:
            "This image format isn't supported."
        case .storageUnavailable:
            "The image couldn't be saved."
        case .removalFailed:
            "The image couldn't be removed."
        }
    }
}

/// Owns the two wallpaper files.
///
/// Selected images are copied into the app's container so the wallpaper never
/// depends on a file that can be moved, deleted, or made inaccessible later.
/// The files on disk are the source of truth; `UserDefaults` only stores the
/// original file name for display.
nonisolated struct WallpaperLibrary: Sendable {
    let directory: URL
    // UserDefaults is documented as thread-safe but is not marked Sendable.
    nonisolated(unsafe) private let defaults: UserDefaults

    private static let logger = Logger(
        subsystem: "com.julien.WallSwitch",
        category: "WallpaperLibrary"
    )

    init() {
        let support: URL
        do {
            support = try FileManager.default.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )
        } catch {
            Self.logger.error(
                "Application Support is unavailable: \(error.localizedDescription, privacy: .public)"
            )
            support = FileManager.default.temporaryDirectory
        }
        directory = support.appendingPathComponent(
            "Wallpapers",
            isDirectory: true
        )
        defaults = .standard
    }

    init(directory: URL, defaults: UserDefaults = .standard) {
        self.directory = directory
        self.defaults = defaults
    }

    nonisolated func storedWallpaper(for mode: AppearanceMode)
        -> StoredWallpaper?
    {
        guard let url = storedFile(for: mode) else { return nil }
        let storedName = defaults.string(forKey: mode.displayNameKey)
        let name =
            storedName.flatMap { $0.isEmpty ? nil : $0 }
            ?? url.lastPathComponent
        return StoredWallpaper(url: url, displayName: name)
    }

    /// Whether a display name was saved for this slot. Together with a missing
    /// stored file, this identifies an incomplete or broken configuration.
    nonisolated func hasWallpaperRecord(for mode: AppearanceMode) -> Bool {
        guard let name = defaults.string(forKey: mode.displayNameKey) else {
            return false
        }
        return !name.isEmpty
    }

    nonisolated func importImage(from source: URL, for mode: AppearanceMode)
        throws -> StoredWallpaper
    {
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }

        guard
            let values = try? source.resourceValues(forKeys: [
                .isRegularFileKey, .isReadableKey,
            ]),
            values.isRegularFile == true,
            values.isReadable != false
        else {
            throw WallpaperLibraryError.notReadable
        }

        try Self.validateImage(at: source)

        let fileManager = FileManager.default
        do {
            try fileManager.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
        } catch {
            Self.logger.error(
                "Failed to create the wallpapers directory: \(error.localizedDescription, privacy: .public)"
            )
            throw WallpaperLibraryError.storageUnavailable
        }

        let fileName = "\(mode.filePrefix).\(Self.fileExtension(for: source))"
        let destination = directory.appendingPathComponent(fileName)
        let temporary = directory.appendingPathComponent(
            ".import-\(UUID().uuidString)"
        )

        do {
            try fileManager.copyItem(at: source, to: temporary)
            if fileManager.fileExists(atPath: destination.path) {
                _ = try fileManager.replaceItemAt(
                    destination,
                    withItemAt: temporary
                )
            } else {
                try fileManager.moveItem(at: temporary, to: destination)
            }
            // The copied file may carry the source's older modification date;
            // keep the newest copy as the one discovered by `storedFile`.
            try? fileManager.setAttributes(
                [.modificationDate: Date()],
                ofItemAtPath: destination.path
            )
        } catch {
            try? fileManager.removeItem(at: temporary)
            Self.logger.error(
                "Failed to save the \(mode.rawValue, privacy: .public) wallpaper: \(error.localizedDescription, privacy: .public)"
            )
            throw WallpaperLibraryError.storageUnavailable
        }

        // Remove a previous copy that had a different extension.
        if let files = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil
        ) {
            for file in files
            where file.lastPathComponent.hasPrefix(mode.filePrefix + ".")
                && file.lastPathComponent != fileName
            {
                do {
                    try fileManager.removeItem(at: file)
                } catch {
                    Self.logger.error(
                        "Failed to remove an outdated wallpaper copy: \(error.localizedDescription, privacy: .public)"
                    )
                }
            }
        }

        defaults.set(
            source.lastPathComponent,
            forKey: mode.displayNameKey
        )
        return StoredWallpaper(
            url: destination,
            displayName: source.lastPathComponent
        )
    }

    nonisolated func removeWallpaper(for mode: AppearanceMode) throws {
        let fileManager = FileManager.default
        if fileManager.fileExists(atPath: directory.path) {
            let files: [URL]
            do {
                files = try fileManager.contentsOfDirectory(
                    at: directory,
                    includingPropertiesForKeys: nil
                )
            } catch {
                Self.logger.error(
                    "Failed to list the wallpapers directory: \(error.localizedDescription, privacy: .public)"
                )
                throw WallpaperLibraryError.removalFailed
            }

            let prefix = mode.filePrefix + "."
            for file in files
            where file.lastPathComponent.hasPrefix(prefix) {
                do {
                    try fileManager.removeItem(at: file)
                } catch {
                    Self.logger.error(
                        "Failed to remove the \(mode.rawValue, privacy: .public) wallpaper: \(error.localizedDescription, privacy: .public)"
                    )
                    throw WallpaperLibraryError.removalFailed
                }
            }
        }
        defaults.removeObject(forKey: mode.displayNameKey)
    }

    private nonisolated func storedFile(for mode: AppearanceMode) -> URL? {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: directory.path) else {
            return nil
        }

        let files: [URL]
        do {
            files = try fileManager.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: [
                    .contentModificationDateKey, .isRegularFileKey,
                ],
                options: [.skipsHiddenFiles]
            )
        } catch {
            Self.logger.error(
                "Failed to list the wallpapers directory: \(error.localizedDescription, privacy: .public)"
            )
            return nil
        }

        let prefix = mode.filePrefix + "."
        return
            files
            .filter { file in
                guard file.lastPathComponent.hasPrefix(prefix) else {
                    return false
                }
                return
                    (try? file.resourceValues(forKeys: [.isRegularFileKey])
                        .isRegularFile) == true
            }
            .max { lhs, rhs in
                modificationDate(of: lhs) < modificationDate(of: rhs)
            }
    }

    private nonisolated func modificationDate(of url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey])
            .contentModificationDate) ?? .distantPast
    }

    private nonisolated static func validateImage(at url: URL) throws {
        guard
            let source = CGImageSourceCreateWithURL(
                url as CFURL,
                [kCGImageSourceShouldCache: false] as CFDictionary
            ), CGImageSourceGetCount(source) > 0
        else {
            throw WallpaperLibraryError.unsupportedImage
        }

        // Decoding a tiny thumbnail catches files that have a valid header but
        // cannot actually be rendered.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 64,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard
            CGImageSourceCreateThumbnailAtIndex(
                source,
                0,
                options as CFDictionary
            ) != nil
        else {
            throw WallpaperLibraryError.unsupportedImage
        }
    }

    private nonisolated static func fileExtension(for url: URL) -> String {
        if let source = CGImageSourceCreateWithURL(url as CFURL, nil),
            let type = CGImageSourceGetType(source),
            let uniformType = UTType(type as String),
            let preferred = uniformType.preferredFilenameExtension
        {
            return preferred
        }
        let existing = url.pathExtension.lowercased()
        return existing.isEmpty ? "img" : existing
    }
}
