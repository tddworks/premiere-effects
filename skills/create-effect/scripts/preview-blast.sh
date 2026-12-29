#!/bin/sh
# Render nine moments of a blast on the Mac's GPU, without the app.
# To preview another script, change the marked lines in preview-blast.swift.
# Usage: preview-blast.sh <output.png>
set -eu
[ $# -eq 1 ] || { echo "usage: preview-blast.sh <output.png>" >&2; exit 64; }
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here" && git rev-parse --show-toplevel)
elements="$root/Sources/PremiereEffects/Elements"
build=$(mktemp -d)
trap 'rm -rf "$build"' EXIT
cp "$here/preview-blast.swift" "$build/main.swift"
swiftc -O -swift-version 6 "$build/main.swift" "$elements/Fluid/FluidSimulation.swift" \
    "$elements/Explosion/Blast.swift" -o "$build/preview"
"$build/preview" "$elements/Fluid/Fluid.metal" "$1"
