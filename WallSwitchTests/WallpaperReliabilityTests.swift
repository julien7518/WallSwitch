import XCTest

@testable import WallSwitch

@MainActor
final class WallpaperReliabilityTests: XCTestCase {
    private let imageData = Data(
        base64Encoded:
            "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="
    )!

    private struct Workspace {
        let root: URL
        let library: WallpaperLibrary
        let defaults: UserDefaults
        let suiteName: String
    }

    private func makeWorkspace() throws -> Workspace {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "WallSwitchTests-\(UUID().uuidString)",
                isDirectory: true
            )
        try FileManager.default.createDirectory(
            at: root,
            withIntermediateDirectories: true
        )

        let suiteName = "com.julien.WallSwitchTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let library = WallpaperLibrary(
            directory: root.appendingPathComponent(
                "Wallpapers",
                isDirectory: true
            ),
            defaults: defaults
        )
        return Workspace(
            root: root,
            library: library,
            defaults: defaults,
            suiteName: suiteName
        )
    }

    private func cleanUp(_ workspace: Workspace) {
        workspace.defaults.removePersistentDomain(forName: workspace.suiteName)
        try? FileManager.default.removeItem(at: workspace.root)
    }

    private func writeImage(to url: URL) throws {
        try imageData.write(to: url)
    }

    func testExistingWallpaperIsStoredAndRestored() throws {
        let workspace = try makeWorkspace()
        defer { cleanUp(workspace) }

        let source = workspace.root.appendingPathComponent("sunset.png")
        try writeImage(to: source)

        let stored = try workspace.library.importImage(
            from: source,
            for: .light
        )
        let restored = try XCTUnwrap(
            workspace.library.storedWallpaper(for: .light)
        )

        XCTAssertTrue(FileManager.default.fileExists(atPath: stored.url.path))
        XCTAssertEqual(stored.displayName, "sunset.png")
        XCTAssertEqual(restored.url.lastPathComponent, stored.url.lastPathComponent)
        XCTAssertEqual(restored.displayName, "sunset.png")
        XCTAssertNil(workspace.library.storedWallpaper(for: .dark))
    }

    func testMissingWallpaperIsDetectedAndRecoversWithoutLosingConfiguration()
        throws
    {
        let workspace = try makeWorkspace()
        defer { cleanUp(workspace) }

        let source = workspace.root.appendingPathComponent("sunset.png")
        try writeImage(to: source)
        let stored = try workspace.library.importImage(
            from: source,
            for: .light
        )
        let model = AppModel(
            library: workspace.library,
            light: AppModel.Slot(wallpaper: stored),
            dark: AppModel.Slot(),
            currentMode: .light,
            appliesWallpapers: false
        )
        XCTAssertFalse(model.light.isUnavailable)

        let moved = workspace.root.appendingPathComponent("moved.png")
        try FileManager.default.moveItem(at: stored.url, to: moved)
        model.validateWallpapers()
        XCTAssertTrue(model.light.isUnavailable)
        XCTAssertEqual(model.light.wallpaper, stored)

        try FileManager.default.moveItem(at: moved, to: stored.url)
        model.validateWallpapers()
        XCTAssertFalse(model.light.isUnavailable)
    }

    func testDeletedStoredWallpaperAtLaunchIsUnavailable() throws {
        let workspace = try makeWorkspace()
        defer { cleanUp(workspace) }

        let source = workspace.root.appendingPathComponent("sunset.png")
        try writeImage(to: source)
        let stored = try workspace.library.importImage(
            from: source,
            for: .light
        )
        try FileManager.default.removeItem(at: stored.url)

        XCTAssertNil(workspace.library.storedWallpaper(for: .light))
        XCTAssertTrue(workspace.library.hasWallpaperRecord(for: .light))

        let model = AppModel(
            library: workspace.library,
            currentMode: .light,
            appliesWallpapers: false
        )
        XCTAssertTrue(model.light.isUnavailable)
        XCTAssertNil(model.light.wallpaper)
        XCTAssertTrue(workspace.library.hasWallpaperRecord(for: .light))
    }

    func testImportRejectsMissingAndNonImagePaths() throws {
        let workspace = try makeWorkspace()
        defer { cleanUp(workspace) }

        let missing = workspace.root.appendingPathComponent("missing.png")
        XCTAssertThrowsError(
            try workspace.library.importImage(from: missing, for: .light)
        ) { error in
            XCTAssertEqual(error as? WallpaperLibraryError, .notReadable)
        }

        let directory = workspace.root.appendingPathComponent(
            "folder",
            isDirectory: true
        )
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true
        )
        XCTAssertThrowsError(
            try workspace.library.importImage(from: directory, for: .light)
        ) { error in
            XCTAssertEqual(error as? WallpaperLibraryError, .notReadable)
        }

        let text = workspace.root.appendingPathComponent("notes.txt")
        try Data("not an image".utf8).write(to: text)
        XCTAssertThrowsError(
            try workspace.library.importImage(from: text, for: .dark)
        ) { error in
            XCTAssertEqual(error as? WallpaperLibraryError, .unsupportedImage)
        }
        XCTAssertNil(workspace.library.storedWallpaper(for: .light))
        XCTAssertNil(workspace.library.storedWallpaper(for: .dark))
    }

    func testIncompleteConfigurationFallsBackSafely() throws {
        let workspace = try makeWorkspace()
        defer { cleanUp(workspace) }
        let library = workspace.library

        XCTAssertNil(library.storedWallpaper(for: .light))

        try FileManager.default.createDirectory(
            at: library.directory,
            withIntermediateDirectories: true
        )
        let file = library.directory.appendingPathComponent("Light.png")
        try writeImage(to: file)

        workspace.defaults.set(
            "",
            forKey: AppearanceMode.light.displayNameKey
        )
        let stored = try XCTUnwrap(library.storedWallpaper(for: .light))
        XCTAssertEqual(stored.displayName, "Light.png")

        workspace.defaults.set(
            "Dark.png",
            forKey: AppearanceMode.dark.displayNameKey
        )
        let model = AppModel(
            library: library,
            currentMode: .dark,
            appliesWallpapers: false
        )
        XCTAssertFalse(model.light.isUnavailable)
        XCTAssertTrue(model.dark.isUnavailable)
        XCTAssertNil(model.dark.wallpaper)
    }

    func testStorageAndRemovalFailuresAreReported() throws {
        let workspace = try makeWorkspace()
        defer { cleanUp(workspace) }

        try Data("blocked".utf8).write(to: workspace.library.directory)
        let source = workspace.root.appendingPathComponent("photo.png")
        try writeImage(to: source)

        XCTAssertThrowsError(
            try workspace.library.importImage(from: source, for: .light)
        ) { error in
            XCTAssertEqual(
                error as? WallpaperLibraryError,
                .storageUnavailable
            )
        }
        XCTAssertThrowsError(
            try workspace.library.removeWallpaper(for: .light)
        ) { error in
            XCTAssertEqual(error as? WallpaperLibraryError, .removalFailed)
        }
        XCTAssertNil(workspace.library.storedWallpaper(for: .light))
    }

    func testWallpaperApplierReportsMissingFile() throws {
        let workspace = try makeWorkspace()
        defer { cleanUp(workspace) }

        let missing = workspace.root.appendingPathComponent("missing.png")
        XCTAssertFalse(WallpaperApplier().apply(missing, screens: []))
    }

    func testRemoveClearsWallpaperAndRecord() throws {
        let workspace = try makeWorkspace()
        defer { cleanUp(workspace) }

        let source = workspace.root.appendingPathComponent("sunset.png")
        try writeImage(to: source)
        let stored = try workspace.library.importImage(
            from: source,
            for: .light
        )

        try workspace.library.removeWallpaper(for: .light)

        XCTAssertFalse(FileManager.default.fileExists(atPath: stored.url.path))
        XCTAssertNil(workspace.library.storedWallpaper(for: .light))
        XCTAssertFalse(workspace.library.hasWallpaperRecord(for: .light))
    }
}
