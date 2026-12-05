#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export G6L11_HOST="${G6L11_HOST:-127.0.0.1}"
export G6L11_PORT="${G6L11_PORT:-0}"
export G6L11_TEST_MODE="${G6L11_TEST_MODE:-1}"
export G6L11_DATA_DIR="${G6L11_DATA_DIR:-$(mktemp -d /tmp/g6l11-data-XXXXXX)}"
cd "$ROOT"
echo "DATA_DIR=$G6L11_DATA_DIR (isolated). Not classroom-ready."
exec python3 server.py
