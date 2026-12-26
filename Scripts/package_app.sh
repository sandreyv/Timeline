#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="$ROOT_DIR/build"
APP_DIR="$BUILD_DIR/Timeline.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"
INSTALL=0
DEST_APP_DIR="/Applications/Timeline.app"

for arg in "$@"; do
  case "$arg" in
    --install)
      INSTALL=1
      ;;
    --help|-h)
      echo "Usage: Scripts/package_app.sh [--install]"
      exit 0
      ;;
    *)
      echo "Unknown argument: $arg" >&2
      exit 2
      ;;
  esac
done

cd "$ROOT_DIR"

swiftui_sdk_works() {
  local probe_dir="$1" sdk="$2"
  if [[ -n "$sdk" ]]; then
    swiftc -sdk "$sdk" -typecheck "$probe_dir/probe.swift" >/dev/null 2>&1
  else
    swiftc -typecheck "$probe_dir/probe.swift" >/dev/null 2>&1
  fi
}

choose_swiftui_sdk() {
  local probe_dir sdk version
  probe_dir="$(mktemp -d)"
  cat > "$probe_dir/probe.swift" <<'SWIFT'
import SwiftUI

struct Probe: View {
    @State private var isOn = false
    var body: some View { Toggle("Probe", isOn: $isOn) }
}
SWIFT

  if swiftui_sdk_works "$probe_dir" ""; then
    rm -rf "$probe_dir"
    return 0
  fi

  local developer_dir
  developer_dir="$(xcode-select -p 2>/dev/null || echo /Library/Developer/CommandLineTools)"
  local candidates=()
  for sdk in "$developer_dir"/SDKs/MacOSX[0-9]*.sdk "$developer_dir"/Platforms/MacOSX.platform/Developer/SDKs/MacOSX[0-9]*.sdk; do
    [[ -d "$sdk" ]] || continue
    version="$(basename "$sdk" .sdk)"
    version="${version#MacOSX}"
    candidates+=("$version $sdk")
  done

  while read -r version sdk; do
    [[ -n "${sdk:-}" ]] || continue
    if swiftui_sdk_works "$probe_dir" "$sdk"; then
      rm -rf "$probe_dir"
      echo "Default SDK cannot build SwiftUI code (no SwiftUIMacros plugin). Using $sdk" >&2
      export SDKROOT="$sdk"
      return 0
    fi
  done < <(printf '%s\n' "${candidates[@]:-}" | sort -t. -k1,1nr -k2,2nr)

  rm -rf "$probe_dir"
  echo "No installed SDK can build SwiftUI code. Install Xcode or a compatible Command Line Tools SDK." >&2
  return 1
}

if [[ -z "${SDKROOT:-}" ]]; then
  choose_swiftui_sdk
fi

swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"
if [[ ! -x "$BIN_DIR/Timeline" ]]; then
  echo "Built Timeline binary not found at $BIN_DIR/Timeline" >&2
  exit 1
fi

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"
cp "$BIN_DIR/Timeline" "$MACOS_DIR/Timeline"
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
if [[ -f "$ROOT_DIR/Resources/TimelineIcon.icns" ]]; then
  cp "$ROOT_DIR/Resources/TimelineIcon.icns" "$RESOURCES_DIR/TimelineIcon.icns"
fi
chmod +x "$MACOS_DIR/Timeline"

choose_codesign_identity() {
  if [[ -n "${CODESIGN_IDENTITY:-}" ]]; then
    printf '%s' "$CODESIGN_IDENTITY"
    return 0
  fi

  local identities candidate
  identities="$(security find-identity -v -p codesigning 2>/dev/null || true)"
  for candidate in "Timeline Local Code Signing"; do
    if printf '%s\n' "$identities" | grep -F "\"$candidate\"" >/dev/null 2>&1; then
      printf '%s' "$candidate"
      return 0
    fi
  done

  printf '%s' "-"
}

SIGN_IDENTITY="$(choose_codesign_identity)"
codesign --force --deep --sign "$SIGN_IDENTITY" "$APP_DIR" >/dev/null
codesign --verify --deep --strict "$APP_DIR"

if [[ "$INSTALL" -eq 1 ]]; then
  pkill -x Timeline 2>/dev/null || true
  sleep 1
  rsync -a --delete "$APP_DIR/" "$DEST_APP_DIR/"
  codesign --force --deep --sign "$SIGN_IDENTITY" "$DEST_APP_DIR" >/dev/null
  codesign --verify --deep --strict "$DEST_APP_DIR"
  echo "$DEST_APP_DIR"
  exit 0
fi

echo "$APP_DIR"
