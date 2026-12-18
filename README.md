 <p align="center">
  <img src="docs/assets/icon.png" width="96" alt="WallSwitch icon">
</p>

<h1 align="center">WallSwitch</h1>

<p align="center">
  A simple macOS app to automatically switch wallpapers between Light and Dark Mode.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14.0%2B-black?style=flat-square&logo=apple&logoColor=white" alt="macOS 14.0+">
  <img src="https://img.shields.io/badge/SwiftUI-native-F05138?style=flat-square&logo=swift&logoColor=white" alt="SwiftUI">
  <img src="https://img.shields.io/badge/License-GPL--3.0-blue?style=flat-square" alt="GPL-3.0">
</p>

<p align="center">
  <img src="docs/assets/screenshot.png" width="680" alt="WallSwitch screenshot">
</p>

## Features

- Separate wallpapers for Light and Dark Mode.
- Automatic switching when macOS appearance changes.
- Multi-display support.
- Native SwiftUI interface.
- No external dependencies.

## Installation

1. Download the latest `WallSwitch-X.Y.Z-macOS.dmg` from [Releases](https://github.com/julien7518/WallSwitch/releases/latest).
2. Open the DMG.
3. Drag `WallSwitch.app` into the `Applications` folder.
4. Open WallSwitch from `Applications`.

_WallSwitch is not notarized. On first launch, macOS Gatekeeper may block the app. Right-click (or Control-click) `WallSwitch.app` in `Applications`, choose **Open**, then confirm **Open** in the dialog. This is only required the first time._

## Benchmark

- Idle CPU usage : 0.0%
- Peak CPU Usage : 0.5%
- Memory : 35.6 Mb

Measured on MacBook Pro M4 Pro, MacOS 27.3

## Development

Requires macOS and Xcode.

```bash
git clone https://github.com/julien7518/WallSwitch.git
cd WallSwitch
open WallSwitch.xcodeproj
```

To build the installer DMG locally or customize the window layout and background, see [docs/packaging.md](docs/packaging.md).

## Contributing

Contributions and bug reports are welcome.

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[GNU General Public License v3.0](LICENSE).
