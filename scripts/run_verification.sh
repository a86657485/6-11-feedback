#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
mkdir -p docs/evidence
OUT="docs/evidence/run_verification_$(date +%Y%m%d_%H%M%S).txt"
# unittest writes to stderr by default; merge into the evidence tee (2>&1)
{
  echo "G6L11 verification (L1 logic + L2 HTTP + L3 refresh fields + static audit)"
  echo "classroomReady=false; L5 GUI and L6 Win7 NOT run"
  echo "==== unittest ===="
  python3 -m unittest discover -s tests -v 2>&1
  echo "==== static_audit ===="
  python3 scripts/static_audit.py 2>&1
  echo "==== export sizes (if present) ===="
  ls -la godot/export/web 2>/dev/null || echo "no export yet"
} 2>&1 | tee "$OUT"
echo "Wrote $OUT"
