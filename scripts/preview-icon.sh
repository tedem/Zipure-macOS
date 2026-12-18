#!/bin/zsh
#
#  preview-icon.sh — renders AppIcon.icon in every macOS appearance with Icon Composer's ictool.
#
#  Copyright © 2026 tedem. Licensed under the MIT License.
#
#  Usage: scripts/preview-icon.sh [output folder]   (default: build/icon-preview)
#
set -euo pipefail

ROOT=${0:A:h:h}
ICON=$ROOT/Zipure/Resources/AppIcon.icon
OUT=${1:-$ROOT/build/icon-preview}
ICTOOL="$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool"

mkdir -p "$OUT"
for rendition in Default Dark ClearLight ClearDark TintedLight TintedDark; do
    extra=()
    [[ $rendition == Tinted* ]] && extra=(--tint-color 0.55 --tint-strength 0.8)
    "$ICTOOL" "$ICON" --export-image --output-file "$OUT/$rendition.png" \
        --platform macOS --rendition "$rendition" \
        --width 512 --height 512 --scale 2 "${extra[@]}"
    print "wrote $OUT/$rendition.png"
done
