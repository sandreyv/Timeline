#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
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
      export SDKROOT="$sdk"
      return 0
    fi
  done < <(printf '%s\n' "${candidates[@]:-}" | sort -t. -k1,1nr -k2,2nr)

  rm -rf "$probe_dir"
  echo "No installed SDK can build SwiftUI code." >&2
  return 1
}

if [[ -z "${SDKROOT:-}" ]]; then
  choose_swiftui_sdk
fi

DEVELOPER_DIR_PATH="$(xcode-select -p 2>/dev/null || echo /Library/Developer/CommandLineTools)"
EXTRA_ARGS=()
if [[ -d "$DEVELOPER_DIR_PATH/usr/lib/swift/host/plugins/testing" ]]; then
  EXTRA_ARGS+=(-Xswiftc -plugin-path -Xswiftc "$DEVELOPER_DIR_PATH/usr/lib/swift/host/plugins/testing")
fi

exec swift test "${EXTRA_ARGS[@]}" "$@"
