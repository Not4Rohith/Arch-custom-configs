#!/usr/bin/env bash
# Rebuild the LD_PRELOAD shim that lets QtWebEngine initialize inside Quickshell.
# Needed by the left sidebar "Portfolio" page. Re-run if it ever breaks after a
# Qt upgrade.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
out="$here/lib/libqsargs.so"
g++ -shared -fPIC -O2 "$here/lib/qsargs-shim.cpp" -o "$out" \
    $(pkg-config --cflags --libs Qt6Core)
echo "built: $out"
