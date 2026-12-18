import Foundation
import ImageIO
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

nonisolated enum WallpaperLibraryError: Error {
    case notReadable
    case unsupportedImage
    case storageUnavailable

    var message: LocalizedStringResource {
        switch self {
        case .notReadable:
            "The file can't be read."
        case .unsupportedImage:
            "This image format isn't supported."
        case .storageUnavailable:
            "The image couldn't be saved."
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

    init() {
        let support =
            (try? FileManager.default.url(
                for: .applicationSupportDirectory,
                in: .userDomainMask,
                appropriateFor: nil,
                create: true
            )) ?? FileManager.default.temporaryDirectory
        directory = support.appendingPathComponent(
            "Wallpapers",
            isDirectory: true
        )
    }

    init(directory: URL) {
        self.directory = directory
    }

    nonisolated func storedWallpaper(for mode: AppearanceMode)
        -> StoredWallpaper?
    {
        guard let url = storedFile(for: mode) else { return nil }
        let name =
            UserDefaults.standard.string(forKey: mode.displayNameKey)
            ?? url.lastPathComponent
        return StoredWallpaper(url: url, displayName: name)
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
        } catch {
            try? fileManager.removeItem(at: temporary)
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
                try? fileManager.removeItem(at: file)
            }
        }

        UserDefaults.standard.set(
            source.lastPathComponent,
            forKey: mode.displayNameKey
        )
        return StoredWallpaper(
            url: destination,
            displayName: source.lastPathComponent
        )
    }

    nonisolated func removeWallpaper(for mode: AppearanceMode) {
        let fileManager = FileManager.default
        if let files = try? fileManager.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil
        ) {
            for file in files
            where file.lastPathComponent.hasPrefix(mode.filePrefix + ".") {
                try? fileManager.removeItem(at: file)
            }
        }
        UserDefaults.standard.removeObject(forKey: mode.displayNameKey)
    }

    private nonisolated func storedFile(for mode: AppearanceMode) -> URL? {
        guard
            let files = try? FileManager.default.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: [.contentModificationDateKey],
                options: [.skipsHiddenFiles]
            )
        else {
            return nil
        }

        let prefix = mode.filePrefix + "."
        return
            files
            .filter { $0.lastPathComponent.hasPrefix(prefix) }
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
