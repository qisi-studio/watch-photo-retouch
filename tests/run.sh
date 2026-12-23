#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
swiftc -O scripts/retouch_watch.swift -o "$T/retouch" & a=$!
swiftc scripts/make_grid.swift -o "$T/grid" & b=$!
swiftc tests/make_sample.swift -o "$T/sample" & c=$!
swiftc tests/check.swift -o "$T/check" & d=$!
wait $a; wait $b; wait $c; wait $d
"$T/sample" "$T/in.png"
"$T/grid" "$T/in.png" "$T/grid.jpg"
"$T/retouch" "$T/in.png" examples/config.example.json "$T/out"
"$T/check" "$T/grid.jpg" "$T/out"
if [ "${1:-}" = "--keep" ]; then cp "$T/grid.jpg" examples/grid.jpg; cp "$T/out/preview_focused.jpg" examples/focused.jpg; fi
