#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
# Merge unittest stderr so callers/pipelines capture Ran N tests / OK
python3 -m unittest discover -s tests -v 2>&1
