#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-/home/box/.local/bin/godot}"
OUT="$ROOT/godot/export/web"
mkdir -p "$OUT"
"$GODOT" --headless --path "$ROOT/godot" --import || true
"$GODOT" --headless --path "$ROOT/godot" --export-release "Web" "$OUT/index.html"
# Win7 Chrome font fallback on the actual student shell (/ serves this file)
python3 - "$OUT/index.html" <<'PY'
import re
import sys
from pathlib import Path
p = Path(sys.argv[1])
t = p.read_text(encoding="utf-8")
needle = "font-family: 'Noto Sans', 'Droid Sans', Arial, sans-serif;"
repl = "font-family: 'Microsoft YaHei', 'SimHei', 'Noto Sans SC', 'Source Han Sans SC', 'Noto Sans', 'Droid Sans', Arial, sans-serif;"
if needle in t:
    t = t.replace(needle, repl)
if "Microsoft YaHei" not in t:
    t = t.replace(
        "</style>",
        "body, #status-notice { font-family: 'Microsoft YaHei', 'SimHei', 'Noto Sans SC', sans-serif !important; }\n\t\t</style>",
        1,
    )
p.write_text(t, encoding="utf-8")
m = re.search(r'"index\.pck":(\d+)', t)
w = re.search(r'"index\.wasm":(\d+)', t)
print("patched fonts in", p)
print("fileSizes pck", m.group(1) if m else None, "wasm", w.group(1) if w else None)
assert "Microsoft YaHei" in t and "SimHei" in t
PY
ls -la "$OUT"
