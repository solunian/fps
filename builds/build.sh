#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
VERSION="4.7.2.stable"
TEMPLATE_DIR="$HOME/Library/Application Support/Godot/export_templates/$VERSION"

if [[ ! -x "$GODOT_BIN" ]]; then
  echo "ERROR: Godot binary not found at $GODOT_BIN"
  echo "Set GODOT_BIN=/path/to/Godot and re-run."
  exit 1
fi

echo "Using Godot: $("$GODOT_BIN" --version)"

if [[ ! -d "$TEMPLATE_DIR" ]]; then
  echo "ERROR: Godot export templates not installed at:"
  echo "  $TEMPLATE_DIR"
  echo ""
  echo "Install them via Godot Editor:"
  echo "  Editor -> Manage Export Templates -> Download and Install ($VERSION)"
  echo "Or download Godot_v4.7.2-stable_export_templates.tpz from https://godotengine.org/download"
  echo "and extract the templates/ contents into:"
  echo "  $TEMPLATE_DIR"
  exit 2
fi

mkdir -p "$PROJECT_DIR/builds/windows" "$PROJECT_DIR/builds/macos" "$PROJECT_DIR/builds/web"
rm -f "$PROJECT_DIR/builds/FPS-Windows.zip" "$PROJECT_DIR/builds/FPS-macOS.zip" "$PROJECT_DIR/builds/FPS-Web.zip"

echo "[1/5] Importing project..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --import --quit

echo "[2/5] Exporting Windows x86-64..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --export-release "Windows Desktop" "$PROJECT_DIR/builds/windows/FPS.exe"

echo "[3/5] Exporting macOS (Universal: Apple Silicon + Intel)..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --export-release "macOS" "$PROJECT_DIR/builds/macos/FPS.app"

# Ad-hoc sign macOS bundle if no Developer ID certificate is present
if command -v codesign >/dev/null 2>&1; then
  echo "Ad-hoc signing FPS.app (notarization requires an Apple Developer ID)."
  codesign --force --deep --sign - "$PROJECT_DIR/builds/macos/FPS.app" || true
fi

echo "[4/5] Exporting Web (HTML5/WASM)..."
"$GODOT_BIN" --headless --path "$PROJECT_DIR" --export-release "Web" "$PROJECT_DIR/builds/web/index.html"

echo "[5/5] Packaging ZIP archives..."
(cd "$PROJECT_DIR/builds/windows" && zip -r -q "$PROJECT_DIR/builds/FPS-Windows.zip" .)
(cd "$PROJECT_DIR/builds/macos" && zip -r -q "$PROJECT_DIR/builds/FPS-macOS.zip" FPS.app)
(cd "$PROJECT_DIR/builds/web" && zip -r -q "$PROJECT_DIR/builds/FPS-Web.zip" .)

echo "Done!"
ls -lh "$PROJECT_DIR/builds/FPS-Windows.zip" "$PROJECT_DIR/builds/FPS-macOS.zip" "$PROJECT_DIR/builds/FPS-Web.zip"
