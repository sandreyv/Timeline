#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
ENV_FILE="$ROOT_DIR/.env"

if [ -f "$ENV_FILE" ]; then
  set -a
  # shellcheck disable=SC1090
  source "$ENV_FILE"
  set +a
fi

if [ -f "$ROOT_DIR/Bridge/timeline_assistant_bridge.py" ]; then
  BRIDGE_SCRIPT="$ROOT_DIR/Bridge/timeline_assistant_bridge.py"
else
  BRIDGE_SCRIPT="$ROOT_DIR/bridge/timeline_assistant_bridge.py"
fi

exec /usr/bin/python3 "$BRIDGE_SCRIPT"
