"""Gamepass icons (D-059) in the Marquee Night style, for Creator Hub.

Roblox shows a pass icon cut to a circle, at 512 x 512 at most, so all that
matters sits inside the circle: a ring of marquee bulbs round a plum
spotlight, then the pass's own picture, drawn with the game's icon kit
(art/icons/tools/icons.py: the same thick plum outline, flat colours and
white shine). Usage, from the repo root:

    python3 art/passes/tools/pass_icons.py art/passes/svg
    node art/icons/tools/export.js art/passes/svg art/passes/png 512
"""

import math
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "icons", "tools"))
import icons as kit  # noqa: E402

SIZE = 512
MID = SIZE / 2
RING = 224  # the bulbs' circle
BULBS = 22
INSIDE = 202  # the spotlight's edge, inside the ring

GOLD_TEXT = (
    '<linearGradient id="goldText" x1="0" y1="0" x2="0" y2="1">'
    '<stop offset="0" stop-color="#FFF4B0"/><stop offset="0.45" stop-color="#FFD23F"/>'
    '<stop offset="1" stop-color="#FFA41F"/></linearGradient>'
)


def background():
    rays = []
    for i in range(16):
        if i % 2:
            continue
        a0 = math.radians(i * 360 / 16 - 90 - 11.25 / 2)
        a1 = math.radians((i + 1) * 360 / 16 - 90 - 11.25 / 2)
        x0, y0 = MID + 400 * math.cos(a0), MID + 400 * math.sin(a0)
        x1, y1 = MID + 400 * math.cos(a1), MID + 400 * math.sin(a1)
        rays.append(f'<path d="M {MID} {MID} L {x0:.1f} {y0:.1f} L {x1:.1f} {y1:.1f} Z"/>')
    bulbs = []
    for i in range(BULBS):
        a = math.radians(i * 360 / BULBS - 90)
        x, y = MID + RING * math.cos(a), MID + RING * math.sin(a)
        bulbs.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="19" fill="#FFE48A" opacity="0.32"/>')
        bulbs.append(
            f'<circle cx="{x:.1f}" cy="{y:.1f}" r="10.5" fill="#FFF6C2" stroke="#FFB01F" stroke-width="4"/>'
        )
        bulbs.append(f'<circle cx="{x - 3:.1f}" cy="{y - 3:.1f}" r="3.2" fill="#FFFFFF"/>')
    return (
        '<rect width="512" height="512" fill="#1E0B33"/>'
        f'<circle cx="{MID}" cy="{MID}" r="{INSIDE}" fill="url(#spot)"/>'
        f'<g clip-path="url(#inside)" fill="#FFFFFF" opacity="0.07">{"".join(rays)}</g>'
        f'<circle cx="{MID}" cy="{MID}" r="{RING}" fill="none" stroke="#24104A" stroke-width="42"/>'
        f'<circle cx="{MID}" cy="{MID}" r="{RING - 21}" fill="none" stroke="#FFB01F" stroke-width="5"/>'
        f'<circle cx="{MID}" cy="{MID}" r="{RING + 21}" fill="none" stroke="#FFB01F" stroke-width="5"/>'
        + "".join(bulbs)
    )


BG_DEFS = (
    '<radialGradient id="spot" cx="0.5" cy="0.4" r="0.62">'
    '<stop offset="0" stop-color="#7C56DC"/><stop offset="0.55" stop-color="#4E2A96"/>'
    '<stop offset="1" stop-color="#2A1459"/></radialGradient>'
    f'<clipPath id="inside"><circle cx="{MID}" cy="{MID}" r="{INSIDE}"/></clipPath>'
)


def place(shapes, cx, cy, scale, turn=0):
    """A 128-grid icon from the kit, its middle at (cx, cy)."""
    move = f"translate({cx:.1f} {cy:.1f}) rotate({turn}) scale({scale}) translate(-64 -64)"
    return kit.G(move, *shapes)


def page(shapes, defs="", over=""):
    sil = kit._emit(shapes, "sil", kit.OUT)
    col = kit._emit(shapes, "col", kit.OUT)
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {SIZE} {SIZE}" width="{SIZE}" height="{SIZE}">'
        f"<defs>{BG_DEFS}{defs}</defs>{background()}"
        f'<g class="sil">{sil}</g><g class="col">{col}</g>{over}</svg>'
    )


def big_text(text, x, y, size, turn=0):
    """Luckiest Guy letters in gold with a fat plum edge and a drop shadow."""
    common = (
        f'x="{x}" y="{y}" font-family="Luckiest Guy" font-size="{size}" text-anchor="middle"'
        f' transform="rotate({turn} {x} {y})"'
    )
    edge = 'stroke="#1E0B33" stroke-linejoin="round" stroke-linecap="round"'
    return (
        f'<text {common} dy="12" fill="#1E0B33" opacity="0.55" stroke="#1E0B33" stroke-width="30"'
        f' stroke-linejoin="round">{text}</text>'
        f'<text {common} fill="#1E0B33" {edge} stroke-width="30">{text}</text>'
        f'<text {common} fill="url(#goldText)">{text}</text>'
    )


# ---------------------------------------------------------------- 2x Cash
def double_cash():
    shapes = [
        place(kit.coin(), 304, 172, 1.75, 14),
        place(kit.coin(), 214, 198, 2.0, -10),
    ]
    return page(shapes, defs=GOLD_TEXT, over=big_text("2X", 262, 388, 176, -7))


# ---------------------------------------------------------------- Star Paint
FINISH_DEFS = (
    '<linearGradient id="foil" x1="0" y1="0" x2="1" y2="1">'
    '<stop offset="0" stop-color="#FFF6C2"/><stop offset="0.35" stop-color="#FFC23A"/>'
    '<stop offset="0.6" stop-color="#FFF0A0"/><stop offset="1" stop-color="#C77A00"/></linearGradient>'
    '<linearGradient id="holo" x1="0" y1="0" x2="1" y2="1">'
    '<stop offset="0" stop-color="#FF7AD9"/><stop offset="0.33" stop-color="#8AF2FF"/>'
    '<stop offset="0.66" stop-color="#C6FF7A"/><stop offset="1" stop-color="#FFE36B"/></linearGradient>'
    '<radialGradient id="neonGlow"><stop offset="0.45" stop-color="#FF3DB8" stop-opacity="0.9"/>'
    '<stop offset="1" stop-color="#FF3DB8" stop-opacity="0"/></radialGradient>'
)


def star_palette():
    """The kit's palette, its paint dots swapped for the four Star finishes,
    and a gold star on its rim."""
    body = (
        "M 64 14 Q 112 14 118 56 Q 122 86 96 90 Q 84 92 86 104 Q 88 118 70 118 "
        "Q 22 118 10 76 Q 2 40 30 22 Q 44 14 64 14 Z"
    )
    shade = (
        "M 118 56 Q 122 86 96 90 Q 84 92 86 104 Q 88 118 70 118 Q 52 118 40 110 "
        "Q 80 112 80 98 Q 78 84 92 82 Q 112 80 118 56 Z"
    )
    return [
        kit.S("path", d=body, fill="#F5C98B"),
        kit.SH("path", "#E3A862", d=shade),
        kit.S("ellipse", cx=74, cy=100, rx=8, ry=7, fill="#5E3B9E", line=3),
        # neon: a hot pink dot in its own glow
        kit.SH("circle", "url(#neonGlow)", cx=40, cy=42, r=21),
        kit.S("circle", cx=40, cy=42, r=12.5, fill="#FF3DB8", line=3.5),
        kit.HL("circle", opacity=0.85, cx=36, cy=38, r=4),
        # foil: gold with a bright streak
        kit.S("circle", cx=70, cy=32, r=12.5, fill="url(#foil)", line=3.5),
        kit.HL("path", opacity=0.9, d="M 61 30 Q 66 22 75 23 Q 68 26 64 33 Z"),
        # glass: pale blue, see-through, two white glints
        kit.S("circle", cx=96, cy=50, r=12.5, fill="#BFEFFF", line=3.5, fill_opacity=0.75),
        kit.HL("line", opacity=0.95, x1=90, y1=45, x2=96, y2=40, stroke="#FFFFFF", stroke_width=3.5),
        kit.HL("line", opacity=0.8, x1=92, y1=55, x2=101, y2=46, stroke="#FFFFFF", stroke_width=2.5),
        # hologram: rainbow
        kit.S("circle", cx=32, cy=74, r=12.5, fill="url(#holo)", line=3.5),
        kit.HL("circle", opacity=0.7, cx=28, cy=70, r=3.5),
        # a gold star on its rim: Star Paint
        kit.S("polygon", points=kit.star_points(101, 95, 21, 9.5), fill="#FFD23F", line=3.5),
        kit.SH("polygon", "#F5A500", points=kit.star_points(103, 98, 12, 5.5)),
        kit.HL("circle", opacity=0.8, cx=96, cy=88, r=3),
    ]


def star_paint():
    shapes = [
        place(star_palette(), 248, 270, 2.6, -8),
        place(kit.sparkle(), 372, 150, 0.72, 0),
        place(kit.sparkle(), 128, 160, 0.48, 0),
    ]
    return page(shapes, defs=FINISH_DEFS)


PASSES = {"double_cash": double_cash, "star_paint": star_paint}


if __name__ == "__main__":
    outdir = sys.argv[1] if len(sys.argv) > 1 else "svg"
    os.makedirs(outdir, exist_ok=True)
    for name, draw in PASSES.items():
        with open(os.path.join(outdir, f"{name}.svg"), "w") as f:
            f.write(draw())
    print(" ".join(PASSES))
