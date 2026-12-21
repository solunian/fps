#!/usr/bin/env bash
set -euo pipefail

ARGS=(
  --headless
  --path /app
  --
  --dedicated
  --mode "${FPS_MODE:-competitive}"
  --map "${FPS_MAP:-ascent}"
  --port "${FPS_PORT:-27015}"
  --max-players "${FPS_MAX_PLAYERS:-10}"
  --transport "${FPS_TRANSPORT:-enet}"
  --server-name "${FPS_SERVER_NAME:-FPS Free-Tier Server}"
)

if [ "${FPS_ONLINE:-1}" = "1" ]; then
  ARGS+=(--online)
fi
if [ "${FPS_PUBLIC:-1}" = "0" ]; then
  ARGS+=(--private)
fi
if [ -n "${FPS_PUBLIC_HOST:-}" ]; then
  ARGS+=(--public-host "$FPS_PUBLIC_HOST")
fi
if [ -n "${FPS_WS_URL:-}" ]; then
  ARGS+=(--ws-url "$FPS_WS_URL")
fi
if [ -n "${FPS_REGISTRY_URL:-}" ]; then
  ARGS+=(--registry-url "$FPS_REGISTRY_URL")
fi

echo "Starting FPS dedicated server: ${ARGS[*]}"
exec godot "${ARGS[@]}"
