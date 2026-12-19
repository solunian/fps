#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
MODE="${1:-competitive}"
MAP="${2:-warehouse}"
PORT="${3:-27015}"
MAX_PLAYERS="${4:-4}"

echo "Starting FPS dedicated headless server: mode=$MODE map=$MAP port=$PORT max_players=$MAX_PLAYERS"
exec "$GODOT_BIN" --headless --path "$PROJECT_DIR" -- --dedicated --mode "$MODE" --map "$MAP" --port "$PORT" --max-players "$MAX_PLAYERS"
