#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-/home/box/.local/bin/godot}"
OUT="$ROOT/godot/export/web"
mkdir -p "$OUT"
"$GODOT" --headless --path "$ROOT/godot" --import || true
"$GODOT" --headless --path "$ROOT/godot" --export-release "Web" "$OUT/index.html"
ls -la "$OUT"
