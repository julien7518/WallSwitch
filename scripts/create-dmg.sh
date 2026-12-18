#!/usr/bin/env bash
# Build a polished, Finder-configured WallSwitch installer DMG.
#
# Usage: scripts/create-dmg.sh [options]
# Run with --help for details.

set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/.." && pwd)"

# DMG window and icon layout. Distances are in Finder points.
# The background artwork must match these dimensions at 2x resolution.
WINDOW_WIDTH=660
WINDOW_HEIGHT=420
WINDOW_LEFT=120
WINDOW_TOP=120
ICON_SIZE=128
TEXT_SIZE=13
APP_ICON_X=180
APP_ICON_Y=198
APPLICATIONS_ICON_X=480
APPLICATIONS_ICON_Y=198

DEFAULT_APP="$REPO_ROOT/build/Build/Products/Release/WallSwitch.app"
DEFAULT_BACKGROUND="$REPO_ROOT/docs/assets/background.png"

APP_PATH="$DEFAULT_APP"
OUTPUT_PATH=""
BACKGROUND_PATH="$DEFAULT_BACKGROUND"
VOLUME_NAME="WallSwitch"
EXPECTED_VERSION=""

usage() {
  cat <<'EOF'
Usage: scripts/create-dmg.sh [options]

Create a compressed WallSwitch installer DMG with a custom background and
Finder icon layout. The default app comes from the Release build directory.

Options:
  --app PATH          Built WallSwitch.app bundle
                      (default: build/Build/Products/Release/WallSwitch.app)
  --output PATH       Output DMG path (default: dist/WallSwitch-<version>-macOS.dmg)
  --background PATH   Background PNG, expected at 2x window dimensions
                      (default: docs/assets/background.png)
  --volume-name NAME  Mounted volume name (default: WallSwitch)
  --version VERSION   Expected CFBundleShortVersionString; fails on mismatch
  -h, --help          Show this help

Layout constants (window size, icon positions, icon size) live at the top of
this script. See docs/packaging.md for details.
EOF
}

log() {
  printf 'create-dmg: %s\n' "$*" >&2
}

die() {
  printf 'create-dmg: error: %s\n' "$*" >&2
  exit 1
}

require_value() {
  [[ $# -ge 2 && -n "$2" ]] || die "missing value for $1"
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --app)
      require_value "$@"
      APP_PATH="$2"
      shift 2
      ;;
    --output)
      require_value "$@"
      OUTPUT_PATH="$2"
      shift 2
      ;;
    --background)
      require_value "$@"
      BACKGROUND_PATH="$2"
      shift 2
      ;;
    --volume-name)
      require_value "$@"
      VOLUME_NAME="$2"
      shift 2
      ;;
    --version)
      require_value "$@"
      EXPECTED_VERSION="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      die "unknown option: $1 (try --help)"
      ;;
  esac
done

for tool in diskutil sips tiffutil osascript ditto lipo SetFile /usr/libexec/PlistBuddy; do
  command -v "$tool" >/dev/null 2>&1 || die "required tool not found: $tool"
done

[[ -d "$APP_PATH" ]] || die "app bundle not found: $APP_PATH"
[[ -f "$BACKGROUND_PATH" ]] || die "background image not found: $BACKGROUND_PATH"

APP_NAME="$(basename "$APP_PATH")"
[[ "$APP_NAME" == "WallSwitch.app" ]] || die "expected app bundle named WallSwitch.app, got $APP_NAME"

APP_PLIST="$APP_PATH/Contents/Info.plist"
[[ -f "$APP_PLIST" ]] || die "missing Info.plist in $APP_PATH"

plist_read() {
  /usr/libexec/PlistBuddy -c "Print :$1" "$APP_PLIST" 2>/dev/null
}

validate_app_bundle() {
  local bundle_path="$1"
  local plist="$bundle_path/Contents/Info.plist"
  local executable
  local architectures

  [[ -d "$bundle_path" ]] || die "app bundle missing from DMG: $bundle_path"
  [[ -f "$plist" ]] || die "missing Info.plist in $bundle_path"

  local bundle_id bundle_version minimum_os is_ui_element executable_name
  bundle_id="$(/usr/libexec/PlistBuddy -c "Print :CFBundleIdentifier" "$plist" 2>/dev/null)"
  bundle_version="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$plist" 2>/dev/null)"
  minimum_os="$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" "$plist" 2>/dev/null)"
  is_ui_element="$(/usr/libexec/PlistBuddy -c "Print :LSUIElement" "$plist" 2>/dev/null)"
  executable_name="$(/usr/libexec/PlistBuddy -c "Print :CFBundleExecutable" "$plist" 2>/dev/null)"

  [[ "$bundle_id" == "com.julien.WallSwitch" ]] || die "unexpected bundle identifier: $bundle_id"
  [[ "$bundle_version" == "$APP_VERSION" ]] || \
    die "version mismatch: DMG bundle has $bundle_version, expected $APP_VERSION"
  if [[ -n "$EXPECTED_VERSION" && "$bundle_version" != "$EXPECTED_VERSION" ]]; then
    die "version mismatch: DMG bundle has $bundle_version, expected $EXPECTED_VERSION"
  fi
  [[ "$minimum_os" == "14.0" ]] || die "unexpected minimum macOS version: $minimum_os"
  [[ "$is_ui_element" == "true" ]] || die "LSUIElement must be true for a menu bar app"
  executable="$bundle_path/Contents/MacOS/$executable_name"
  [[ -x "$executable" ]] || die "executable missing or not executable: $executable"

  architectures="$(lipo -archs "$executable")"
  for arch in arm64 x86_64; do
    grep -qw "$arch" <<<"$architectures" || \
      die "missing architecture $arch (found: $architectures)"
  done
}

BUNDLE_ID="$(plist_read CFBundleIdentifier)"
APP_VERSION="$(plist_read CFBundleShortVersionString)"
MINIMUM_OS="$(plist_read LSMinimumSystemVersion)"
LSUI_ELEMENT="$(plist_read LSUIElement)"
EXECUTABLE_NAME="$(plist_read CFBundleExecutable)"
EXECUTABLE="$APP_PATH/Contents/MacOS/$EXECUTABLE_NAME"

[[ "$BUNDLE_ID" == "com.julien.WallSwitch" ]] || die "unexpected bundle identifier: $BUNDLE_ID"
[[ -n "$APP_VERSION" ]] || die "could not read CFBundleShortVersionString from app bundle"
if [[ -n "$EXPECTED_VERSION" && "$APP_VERSION" != "$EXPECTED_VERSION" ]]; then
  die "version mismatch: bundle has $APP_VERSION, expected $EXPECTED_VERSION"
fi
[[ "$MINIMUM_OS" == "14.0" ]] || die "unexpected minimum macOS version: $MINIMUM_OS"
[[ "$LSUI_ELEMENT" == "true" ]] || die "LSUIElement must be true for a menu bar app"
[[ -x "$EXECUTABLE" ]] || die "executable missing or not executable: $EXECUTABLE"
ARCHITECTURES="$(lipo -archs "$EXECUTABLE")"
for arch in arm64 x86_64; do
  grep -qw "$arch" <<<"$ARCHITECTURES" || \
    die "missing architecture $arch (found: $ARCHITECTURES)"
done

if [[ -z "$OUTPUT_PATH" ]]; then
  OUTPUT_PATH="$REPO_ROOT/dist/WallSwitch-${APP_VERSION}-macOS.dmg"
fi
OUTPUT_DIR="$(cd -- "$(dirname -- "$OUTPUT_PATH")" 2>/dev/null && pwd || true)"
if [[ -z "$OUTPUT_DIR" ]]; then
  mkdir -p "$(dirname -- "$OUTPUT_PATH")"
  OUTPUT_DIR="$(cd -- "$(dirname -- "$OUTPUT_PATH")" && pwd)"
fi
OUTPUT_PATH="$OUTPUT_DIR/$(basename -- "$OUTPUT_PATH")"

BACKGROUND_WIDTH="$(sips -g pixelWidth "$BACKGROUND_PATH" 2>/dev/null | awk '/pixelWidth/ { print $2 }')"
BACKGROUND_HEIGHT="$(sips -g pixelHeight "$BACKGROUND_PATH" 2>/dev/null | awk '/pixelHeight/ { print $2 }')"
EXPECTED_BACKGROUND_WIDTH=$((WINDOW_WIDTH * 2))
EXPECTED_BACKGROUND_HEIGHT=$((WINDOW_HEIGHT * 2))
if [[ "$BACKGROUND_WIDTH" != "$EXPECTED_BACKGROUND_WIDTH" || "$BACKGROUND_HEIGHT" != "$EXPECTED_BACKGROUND_HEIGHT" ]]; then
  die "background must be ${EXPECTED_BACKGROUND_WIDTH}x${EXPECTED_BACKGROUND_HEIGHT}px (2x ${WINDOW_WIDTH}x${WINDOW_HEIGHT}pt); got ${BACKGROUND_WIDTH:-unknown}x${BACKGROUND_HEIGHT:-unknown}"
fi

WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/wallswitch-dmg.XXXXXX")"
WORK_IMAGE="$WORK_DIR/WallSwitch-rw.dmg"
MOUNT_DIR="/Volumes/$VOLUME_NAME"
RESTORE_DIR="$WORK_DIR/restore"
VERIFY_DIR="$WORK_DIR/verify"
STAGING_BG_1X="$WORK_DIR/background-1x.png"
FINDER_METADATA="$WORK_DIR/DS_Store"
OUTPUT_TMP="$OUTPUT_DIR/.$(basename -- "$OUTPUT_PATH").tmp.$$.dmg"
WORK_MOUNTED=0
RESTORE_MOUNTED=0
VERIFY_MOUNTED=0

detach_mount() {
  local mount_point="$1"
  local attempt
  [[ -n "$mount_point" && -d "$mount_point" ]] || return 0
  for attempt in 1 2 3 4 5; do
    if diskutil eject "$mount_point" >/dev/null 2>&1; then
      return 0
    fi
    sleep 1
  done
  diskutil unmount force "$mount_point" >/dev/null 2>&1 || true
  diskutil eject "$mount_point" >/dev/null 2>&1 || true
  return 0
}

cleanup() {
  local status=$?
  trap - EXIT INT TERM HUP
  set +e
  if [[ "$VERIFY_MOUNTED" -eq 1 ]]; then
    detach_mount "$VERIFY_DIR"
  fi
  if [[ "$WORK_MOUNTED" -eq 1 ]]; then
    detach_mount "$MOUNT_DIR"
  fi
  if [[ "$RESTORE_MOUNTED" -eq 1 ]]; then
    detach_mount "$RESTORE_DIR"
  fi
  if [[ -n "${WORK_DIR:-}" && -d "$WORK_DIR" ]]; then
    rm -rf "$WORK_DIR"
  fi
  if [[ -n "${OUTPUT_TMP:-}" && -e "$OUTPUT_TMP" ]]; then
    rm -f "$OUTPUT_TMP"
  fi
  exit "$status"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

APP_KB="$(du -sk "$APP_PATH" | awk '{ print $1 }')"
BACKGROUND_KB="$(du -sk "$BACKGROUND_PATH" | awk '{ print $1 }')"
NEEDED_MB=$(( (APP_KB + BACKGROUND_KB + 1023) / 1024 + 24 ))
IMAGE_SIZE_MB=$(( ((NEEDED_MB + 15) / 16) * 16 ))
if [[ "$IMAGE_SIZE_MB" -lt 32 ]]; then
  IMAGE_SIZE_MB=32
fi

log "creating writable ${IMAGE_SIZE_MB}MB staging image"
diskutil image create blank \
  --format RAW \
  --fs APFS \
  --size "${IMAGE_SIZE_MB}m" \
  --volumeName "$VOLUME_NAME" \
  "$WORK_IMAGE" >/dev/null

[[ ! -e "$MOUNT_DIR" ]] || die "mount point already exists: $MOUNT_DIR (unmount it or use --volume-name)"
log "mounting staging image"
WORK_MOUNTED=1
diskutil image attach "$WORK_IMAGE" >/dev/null
[[ -d "$MOUNT_DIR" ]] || die "staging image did not mount at $MOUNT_DIR"

log "populating installer volume"
ditto "$APP_PATH" "$MOUNT_DIR/$APP_NAME"
ln -s /Applications "$MOUNT_DIR/Applications"

BACKGROUND_DIR="$MOUNT_DIR/.background"
mkdir -p "$BACKGROUND_DIR"
cp "$BACKGROUND_PATH" "$WORK_DIR/background@2x.png"
sips -z "$WINDOW_HEIGHT" "$WINDOW_WIDTH" "$WORK_DIR/background@2x.png" --out "$STAGING_BG_1X" >/dev/null
if ! TIFF_OUTPUT="$(tiffutil -cathidpicheck "$STAGING_BG_1X" "$WORK_DIR/background@2x.png" \
  -out "$BACKGROUND_DIR/background.tiff" 2>&1)"; then
  die "failed to build background.tiff: $TIFF_OUTPUT"
fi

log "configuring Finder window layout"
finder_configured=0
for attempt in 1 2 3; do
  if osascript - \
    "$VOLUME_NAME" \
    "$APP_NAME" \
    "$WINDOW_LEFT" "$WINDOW_TOP" "$WINDOW_WIDTH" "$WINDOW_HEIGHT" \
    "$ICON_SIZE" "$TEXT_SIZE" \
    "$APP_ICON_X" "$APP_ICON_Y" \
    "$APPLICATIONS_ICON_X" "$APPLICATIONS_ICON_Y" <<'APPLESCRIPT'
on run argv
  set volumeName to item 1 of argv
  set appName to item 2 of argv
  set windowLeft to (item 3 of argv) as integer
  set windowTop to (item 4 of argv) as integer
  set windowWidth to (item 5 of argv) as integer
  set windowHeight to (item 6 of argv) as integer
  set iconSize to (item 7 of argv) as integer
  set textSize to (item 8 of argv) as integer
  set appX to (item 9 of argv) as integer
  set appY to (item 10 of argv) as integer
  set applicationsX to (item 11 of argv) as integer
  set applicationsY to (item 12 of argv) as integer

  tell application "Finder"
    tell disk volumeName
      open
      delay 0.5
      set containerWindow to container window
      set current view of containerWindow to icon view
      set toolbar visible of containerWindow to false
      set statusbar visible of containerWindow to false
      try
        set pathbar visible of containerWindow to false
      end try
      try
        set sidebar width of containerWindow to 0
      end try
      set bounds of containerWindow to {windowLeft, windowTop, windowLeft + windowWidth, windowTop + windowHeight}
      set viewOptions to the icon view options of containerWindow
      set arrangement of viewOptions to not arranged
      set icon size of viewOptions to iconSize
      set text size of viewOptions to textSize
      set background picture of viewOptions to file ".background:background.tiff"
      set position of item appName of it to {appX, appY}
      set position of item "Applications" of it to {applicationsX, applicationsY}
      update
      delay 1
      close containerWindow
      delay 2
    end tell
  end tell
end run
APPLESCRIPT
  then
    finder_configured=1
    break
  fi
  sleep 1
done
[[ "$finder_configured" -eq 1 ]] || die "could not configure Finder window layout (is Finder available?)"

# Give Finder time to flush .DS_Store before the staging image is detached.
for attempt in 1 2 3 4 5; do
  if [[ -f "$MOUNT_DIR/.DS_Store" ]] && grep -aq "background.tiff" "$MOUNT_DIR/.DS_Store"; then
    break
  fi
  sleep 1
done
if [[ ! -f "$MOUNT_DIR/.DS_Store" ]] || ! grep -aq "background.tiff" "$MOUNT_DIR/.DS_Store"; then
  die "Finder did not persist the window layout to .DS_Store"
fi

# Finder rewrites .DS_Store with defaults while the volume is being detached.
# Keep a copy of the configured metadata and restore it afterwards.
cp "$MOUNT_DIR/.DS_Store" "$FINDER_METADATA"
[[ -s "$FINDER_METADATA" ]] || die "could not save Finder metadata"

sync
log "detaching staging image"
diskutil eject "$MOUNT_DIR" >/dev/null
WORK_MOUNTED=0

log "restoring Finder metadata"
mkdir -p "$RESTORE_DIR"
RESTORE_MOUNTED=1
diskutil image attach --mountPoint "$RESTORE_DIR" "$WORK_IMAGE" >/dev/null
cp "$FINDER_METADATA" "$RESTORE_DIR/.DS_Store"

APP_ICON="$APP_PATH/Contents/Resources/AppIcon.icns"
if [[ -f "$APP_ICON" ]]; then
  cp "$APP_ICON" "$RESTORE_DIR/.VolumeIcon.icns"
  SetFile -a C "$RESTORE_DIR"
fi

sync
diskutil eject "$RESTORE_DIR" >/dev/null
RESTORE_MOUNTED=0

log "converting to compressed UDZO image"
rm -f "$OUTPUT_TMP"
diskutil image create from \
  --format UDZO \
  --volumeName "$VOLUME_NAME" \
  "$WORK_IMAGE" \
  "$OUTPUT_TMP" >/dev/null

log "verifying final DMG"
mkdir -p "$VERIFY_DIR"
VERIFY_MOUNTED=1
diskutil image attach --readOnly --mountPoint "$VERIFY_DIR" "$OUTPUT_TMP" >/dev/null

validate_app_bundle "$VERIFY_DIR/$APP_NAME"
[[ -L "$VERIFY_DIR/Applications" ]] || die "DMG is missing the Applications symlink"
[[ "$(readlink "$VERIFY_DIR/Applications")" == "/Applications" ]] || \
  die "DMG Applications symlink has an unexpected target"
[[ -s "$VERIFY_DIR/.background/background.tiff" ]] || die "DMG is missing its background image"
[[ -s "$VERIFY_DIR/.DS_Store" ]] || die "DMG is missing Finder metadata (.DS_Store)"
grep -aq "background.tiff" "$VERIFY_DIR/.DS_Store" || \
  die "DMG Finder metadata does not reference its background image"

diskutil eject "$VERIFY_DIR" >/dev/null
VERIFY_MOUNTED=0

mv -f "$OUTPUT_TMP" "$OUTPUT_PATH"
printf 'Created %s\n' "$OUTPUT_PATH"
