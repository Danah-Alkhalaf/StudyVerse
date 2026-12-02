#!/bin/sh
# Adds "fits" to the parts JSON (see measure_fits.swift).
# Usage: tools/avataaars/run_measure.sh StudyVerse/Avataaars/avataaars-parts.json
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../.." && pwd)
json=${1:?path to avataaars-parts.json}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
{
  echo "import SwiftUI"
  echo "import Foundation"
  sed -n '/^nonisolated enum SVGPathParser {/,$p' "$root/StudyVerse/Avataaars/AvataaarsRenderer.swift"
  cat "$here/measure_fits.swift"
} > "$work/main.swift"
swiftc -O "$work/main.swift" -o "$work/measure"
"$work/measure" "$json"
