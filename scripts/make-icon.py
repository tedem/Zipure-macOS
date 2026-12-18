#!/usr/bin/env python3
#
#  make-icon.py
#  Zipure
#
#  Copyright © 2026 tedem. Licensed under the MIT License.
#
#  Builds Zipure's Liquid Glass app icon as an Icon Composer document
#  (Zipure/Resources/AppIcon.icon): flat SVG layers plus icon.json. macOS adds the glass,
#  light, depth and the light, dark, clear and tinted appearances at runtime.
#
#  Concept: a glass zipper opens and releases a burst of pure light; dust drifts away.
#  "Clean, protected, essential."
#
#  Usage:   python3 scripts/make-icon.py
#  Preview: scripts/preview-icon.sh
#  The .icon document can also be opened and fine-tuned in Icon Composer (Xcode ▸ Open
#  Developer Tool ▸ Icon Composer).
#

import json
import math
import os
import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ICON = os.path.join(ROOT, "Zipure", "Resources", "AppIcon.icon")
ASSETS = os.path.join(ICON, "Assets")
SIZE = 1024


def svg(name, body):
    with open(os.path.join(ASSETS, name), "w") as f:
        f.write(
            f'<svg xmlns="http://www.w3.org/2000/svg" width="{SIZE}" height="{SIZE}" '
            f'viewBox="0 0 {SIZE} {SIZE}">\n{body}\n</svg>\n'
        )


def sparkle(cx, cy, r, k=0.14):
    """A four-pointed star with softly curved sides."""
    c = r * k
    return (
        f"M{cx},{cy - r} Q{cx + c},{cy - c} {cx + r},{cy} "
        f"Q{cx + c},{cy + c} {cx},{cy + r} "
        f"Q{cx - c},{cy + c} {cx - r},{cy} "
        f"Q{cx - c},{cy - c} {cx},{cy - r} Z"
    )


# MARK: - Geometry

SLIDER = (512, 610)
APEX = (512, 548)  # where the two rows of teeth meet, just above the slider
TOPS = [(270, 168), (754, 168)]  # the open ends of the zipper
CLOSED_END = 900  # the closed part of the zipper runs down to here


def row(top, inward):
    """Tape and teeth for one side of the opened zipper."""
    ax, ay = APEX
    tx, ty = top
    dx, dy = tx - ax, ty - ay
    length = math.hypot(dx, dy)
    ux, uy = dx / length, dy / length  # along the row, towards the open end
    nx, ny = -uy * inward, ux * inward  # across the row, towards the opening
    if nx * (512 - ax) + ny * (300 - ay) < 0:
        nx, ny = -nx, -ny
    angle = math.degrees(math.atan2(uy, ux))

    tape = (
        f'<line x1="{ax}" y1="{ay}" x2="{tx}" y2="{ty}" stroke="#FFFFFF" '
        f'stroke-width="58" stroke-linecap="round"/>'
    )

    teeth = []
    count = 7
    for i in range(count):
        t = 0.2 + i * (0.79 / (count - 1))
        # Teeth sit on the inner edge of the tape and point into the opening.
        cx = ax + dx * t + nx * 30
        cy = ay + dy * t + ny * 30
        w, h = 34, 62
        teeth.append(
            f'<rect x="{cx - w / 2:.1f}" y="{cy - h / 2:.1f}" width="{w}" height="{h}" '
            f'rx="12" transform="rotate({angle:.2f} {cx:.1f} {cy:.1f})" fill="#FFFFFF"/>'
        )
    return tape, "\n".join(teeth)


def build():
    if os.path.exists(ICON):
        shutil.rmtree(ICON)
    os.makedirs(ASSETS)

    left_tape, left_teeth = row(TOPS[0], 1)
    right_tape, right_teeth = row(TOPS[1], -1)

    # Below the slider the zipper is closed: both tapes side by side, teeth interlocked.
    closed_tape = (
        f'<line x1="512" y1="{APEX[1]}" x2="512" y2="{CLOSED_END}" stroke="#FFFFFF" '
        f'stroke-width="120" stroke-linecap="round"/>'
    )
    closed_teeth = []
    y, side = 690, -1
    while y <= CLOSED_END - 20:
        closed_teeth.append(
            f'<rect x="{512 - 38 + side * 12}" y="{y}" width="76" height="24" rx="10" fill="#FFFFFF"/>'
        )
        y += 34
        side = -side

    # Zipper tape: the fabric strips, open above the slider and closed below it.
    svg("tape.svg", f"{left_tape}\n{right_tape}\n{closed_tape}")
    # Teeth: chunky, bold, readable at small sizes.
    svg("teeth.svg", "\n".join([left_teeth, right_teeth, *closed_teeth]))

    # The slider, where the open and closed parts of the zipper meet.
    sx, sy = SLIDER
    svg(
        "slider.svg",
        f'<rect x="{sx - 96}" y="{sy - 62}" width="192" height="124" rx="54" fill="#FFFFFF"/>',
    )
    # The burst of light released by the zipper, with one warm golden accent.
    svg("light.svg", f'<path d="{sparkle(512, 292, 100, k=0.2)}" fill="#FFFFFF"/>')
    svg("gold.svg", f'<path d="{sparkle(818, 262, 54)}" fill="#FFD36B"/>')

    # Dust drifting away from the opening, getting smaller as it fades.
    dust = [
        (282, 300, 15), (250, 392, 11), (226, 470, 7),
        (752, 356, 13), (790, 430, 9), (812, 500, 6),
        (392, 214, 9), (612, 122, 7),
    ]
    svg(
        "dust.svg",
        "\n".join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="#FFFFFF"/>' for x, y, r in dust),
    )

    def layer(name, image, glass=True, fill=None, opacity=None):
        item = {"image-name": image, "name": name, "glass": glass}
        if fill:
            item["fill"] = fill
        if opacity is not None:
            item["opacity"] = opacity
        return item

    def solid(color):
        return {"solid": color}

    white = "extended-srgb:1.00000,1.00000,1.00000,1.00000"
    tape = "extended-srgb:0.30000,0.86000,0.94000,0.55000"
    gold = "extended-srgb:1.00000,0.80000,0.32000,1.00000"

    document = {
        # Midnight indigo into electric teal; deeper at night.
        "fill-specializations": [
            {
                "value": {
                    "linear-gradient": [
                        "display-p3:0.13000,0.10000,0.42000,1.00000",
                        "display-p3:0.02000,0.62000,0.74000,1.00000",
                    ],
                    "orientation": {"start": {"x": 0.5, "y": 0.0}, "stop": {"x": 0.5, "y": 1.0}},
                }
            },
            {
                "appearance": "dark",
                "value": {
                    "linear-gradient": [
                        "display-p3:0.06000,0.05000,0.20000,1.00000",
                        "display-p3:0.00000,0.30000,0.38000,1.00000",
                    ],
                    "orientation": {"start": {"x": 0.5, "y": 0.0}, "stop": {"x": 0.5, "y": 1.0}},
                },
            },
        ],
        # Front to back.
        "groups": [
            {
                "name": "Slider",
                "layers": [
                    layer("Slider", "slider.svg", fill=solid(white)),
                ],
                "shadow": {"kind": "neutral", "opacity": 0.5},
                "translucency": {"enabled": True, "value": 0.3},
                "lighting": "combined",
                "specular": True,
            },
            {
                "name": "Light",
                "layers": [
                    layer("Gold", "gold.svg", fill=solid(gold)),
                    layer("Light", "light.svg", fill=solid(white)),
                ],
                "shadow": {"kind": "layer-color", "opacity": 0.55},
                "translucency": {"enabled": True, "value": 0.1},
                "lighting": "individual",
                "specular": True,
            },
            {
                "name": "Zipper",
                "layers": [
                    layer("Teeth", "teeth.svg", fill=solid(white)),
                    layer("Tape", "tape.svg", fill=solid(tape)),
                ],
                "shadow": {"kind": "neutral", "opacity": 0.4},
                "translucency": {"enabled": True, "value": 0.35},
                "lighting": "combined",
                "specular": True,
            },
            {
                "name": "Dust",
                "layers": [layer("Dust", "dust.svg", glass=False, fill=solid(white), opacity=0.6)],
                "shadow": {"kind": "none", "opacity": 0},
                "translucency": {"enabled": False, "value": 0},
                "specular": False,
            },
        ],
        "supported-platforms": {"squares": ["macOS"]},
    }

    with open(os.path.join(ICON, "icon.json"), "w") as f:
        json.dump(document, f, indent=2)
        f.write("\n")
    print(f"wrote {os.path.relpath(ICON, ROOT)}")


if __name__ == "__main__":
    build()
