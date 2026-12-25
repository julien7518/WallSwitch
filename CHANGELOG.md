# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.2.3] - 2026-12-25

### Fixed

- Login-item launches are now correctly detected through the launch event's `keyAELaunchedAsLogInItem` parameter, so the window no longer appears at each login session.

## [0.2.2] - 2026-12-21

### Added

- Native Xcode unit tests covering stored wallpapers, missing files, invalid paths, incomplete configuration and error reporting.

### Changed

- Detects missing or unreadable stored wallpapers at launch, when showing the window, and on appearance changes, showing an “Image unavailable” state while keeping the saved configuration until the user replaces or removes it.
- Reports wallpaper removal and storage failures with localized messages and logs unexpected appearance, wallpaper and storage errors.

### Fixed

- Login launches now start appearance observation and wallpaper reconciliation while the window remains hidden.
- The remove button stays available for wallpapers whose stored file is missing.

## [0.2.1] - 2026-12-18

### Changed

- Redesigned DMG installer with a custom background, Finder icon layout and reusable packaging script.

## [0.2.0] - 2026-12-18

### Added

- Runtime language switching.

## [0.1.0] - 2026-12-17

### Added

- Separate wallpapers for Light and Dark Mode.
- Automatic switching when macOS appearance changes.
- Multi-display support.
- Native SwiftUI interface.
- Menu bar controls and appearance switch action.
- Universal binary for Apple Silicon and Intel Macs.
