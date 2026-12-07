"""Original cartoon icon set for the cinema tycoon UI.

Every icon is drawn on a 128 x 128 grid in one style: flat colour parts with
a thin dark line between them, a thick dark outline round the whole
silhouette, a white highlight on the top left and a darker shade on the
bottom right. Shapes are listed once and drawn twice: first all of them as a
fat dark silhouette (the outline), then in colour.
"""

import math
import os
import sys

OUT = "#1E0B33"  # outline colour (dark plum)
SIL = 13  # silhouette stroke width: outline ~6.5 px outside the shapes
LINE = 4.5  # line between parts


def star_points(cx, cy, r_out, r_in, n=5, rot=-90):
    pts = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        a = math.radians(rot + i * 180 / n)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return " ".join(f"{x:.1f},{y:.1f}" for x, y in pts)


def S(tag, sil=True, line=LINE, **attrs):
    """A shape: tag, whether it is part of the silhouette, its inner line."""
    return {"tag": tag, "sil": sil, "line": line, "attrs": attrs}


def G(transform, *shapes):
    return {"group": transform, "shapes": list(shapes)}


def HL(tag, opacity=0.55, **attrs):
    """A highlight: white, no line, not in the silhouette."""
    attrs.setdefault("fill", "#FFFFFF")
    attrs["opacity"] = opacity
    return S(tag, sil=False, line=0, **attrs)


def SH(tag, color, **attrs):
    """A flat shade or detail: no line, not in the silhouette."""
    attrs["fill"] = color
    return S(tag, sil=False, line=0, **attrs)


def _attr_text(attrs):
    parts = []
    for key, value in attrs.items():
        name = key.replace("_", "-")
        parts.append(f'{name}="{value}"')
    return " ".join(parts)


def _emit(items, mode, out):
    lines = []
    for item in items:
        if "group" in item:
            inner = _emit(item["shapes"], mode, out)
            if inner.strip():
                lines.append(f'<g transform="{item["group"]}">{inner}</g>')
            continue
        attrs = dict(item["attrs"])
        if mode == "sil":
            if not item["sil"]:
                continue
            attrs.pop("opacity", None)
            attrs.pop("stroke_dasharray", None)
            fill = attrs.get("fill", "none")
            attrs["fill"] = out if fill != "none" else "none"
            attrs["stroke"] = out
            width = float(attrs.get("stroke_width", 0)) if fill == "none" else 0
            attrs["stroke_width"] = f"{SIL + width:.1f}"
            attrs["stroke_linejoin"] = "round"
            attrs["stroke_linecap"] = "round"
        else:
            if item["line"] and "stroke" not in attrs:
                attrs["stroke"] = out
                attrs["stroke_width"] = item["line"]
                attrs["stroke_linejoin"] = "round"
                attrs["stroke_linecap"] = "round"
            elif "stroke" in attrs:
                attrs.setdefault("stroke_linejoin", "round")
                attrs.setdefault("stroke_linecap", "round")
        text = attrs.pop("_text", None)
        if text is not None:
            lines.append(f'<{item["tag"]} {_attr_text(attrs)}>{text}</{item["tag"]}>')
        else:
            lines.append(f'<{item["tag"]} {_attr_text(attrs)}/>')
    return "\n".join(lines)


def svg(shapes, out=OUT, defs=""):
    sil = _emit(shapes, "sil", out)
    col = _emit(shapes, "col", out)
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128" width="128" height="128">'
        f"<defs>{defs}</defs>"
        f'<g class="sil">{sil}</g><g class="col">{col}</g></svg>'
    )


ICONS = {}
DEFS = {}


def icon(name, defs=""):
    def wrap(fn):
        ICONS[name] = fn
        DEFS[name] = defs
        return fn

    return wrap


# ---------------------------------------------------------------- coin
@icon("coin")
def coin():
    return [
        S("circle", cx=64, cy=64, r=50, fill="#FFB31F"),
        SH("path", "#E58A00", d="M 104 46 A 44 44 0 0 1 46 104 A 50 50 0 0 0 104 46 Z"),
        S("circle", cx=64, cy=64, r=37, fill="#FFD23F", line=4),
        SH("path", "#F5B400", d="M 92 52 A 30 30 0 0 1 52 92 A 37 37 0 0 0 92 52 Z"),
        # dollar sign: an S path plus a bar
        S(
            "path",
            fill="none",
            stroke="#B86200",
            stroke_width=10,
            sil=False,
            d="M 78 49 C 72 42 52 42 51 53 C 50 64 78 61 78 74 C 78 86 56 87 49 79",
        ),
        S("line", sil=False, stroke="#B86200", stroke_width=9, x1=64, y1=36, x2=64, y2=92),
        HL("path", opacity=0.7, d="M 26 58 A 38 38 0 0 1 58 26 L 58 33 A 31 31 0 0 0 33 58 Z"),
    ]


# ---------------------------------------------------------------- ticket
TICKET = (
    "M 22 34 H 106 A 8 8 0 0 1 114 42 V 55 A 9 9 0 0 0 114 73 V 86 "
    "A 8 8 0 0 1 106 94 H 22 A 8 8 0 0 1 14 86 V 73 A 9 9 0 0 0 14 55 V 42 "
    "A 8 8 0 0 1 22 34 Z"
)


@icon("ticket", defs=f'<clipPath id="tk"><path d="{TICKET}"/></clipPath>')
def ticket():
    return [
        G(
            "rotate(-16 64 64)",
            S("path", d=TICKET, fill="#FFC23A"),
            SH("rect", "#F29B12", x=0, y=78, width=128, height=30, clip_path="url(#tk)"),
            S(
                "line",
                sil=False,
                x1=88,
                y1=40,
                x2=88,
                y2=88,
                stroke=OUT,
                stroke_width=3.5,
                stroke_dasharray="5 7",
                opacity=0.55,
            ),
            S("polygon", points=star_points(52, 64, 17, 7.5), fill="#FF4D6D", line=3.5),
            HL("line", opacity=0.75, x1=26, y1=42, x2=74, y2=42, stroke="#FFFFFF", stroke_width=5),
        )
    ]


# ---------------------------------------------------------------- popcorn
def _bucket():
    top_l, top_r, bot_l, bot_r, y_top, y_bot = 24, 104, 38, 90, 58, 116
    n = 5
    shapes = [
        S("path", d=f"M {top_l} {y_top} L {top_r} {y_top} L {bot_r} {y_bot} L {bot_l} {y_bot} Z", fill="#FFF6EC")
    ]
    for i in range(n):
        if i % 2 == 0:
            continue
        tl = top_l + (top_r - top_l) * i / n
        tr = top_l + (top_r - top_l) * (i + 1) / n
        bl = bot_l + (bot_r - bot_l) * i / n
        br = bot_l + (bot_r - bot_l) * (i + 1) / n
        shapes.append(SH("path", "#FF3B4E", d=f"M {tl:.1f} {y_top} L {tr:.1f} {y_top} L {br:.1f} {y_bot} L {bl:.1f} {y_bot} Z"))
    for i in (0, 2, 4):
        tl = top_l + (top_r - top_l) * i / n
        tr = top_l + (top_r - top_l) * (i + 1) / n
        bl = bot_l + (bot_r - bot_l) * i / n
        br = bot_l + (bot_r - bot_l) * (i + 1) / n
        if i == 0:
            shapes.append(SH("path", "#FF3B4E", d=f"M {tl:.1f} {y_top} L {tr:.1f} {y_top} L {br:.1f} {y_bot} L {bl:.1f} {y_bot} Z"))
        if i == 4:
            shapes.append(SH("path", "#FF3B4E", d=f"M {tl:.1f} {y_top} L {tr:.1f} {y_top} L {br:.1f} {y_bot} L {bl:.1f} {y_bot} Z"))
    # outline over the stripes
    shapes.append(
        S(
            "path",
            sil=False,
            fill="none",
            d=f"M {top_l} {y_top} L {top_r} {y_top} L {bot_r} {y_bot} L {bot_l} {y_bot} Z",
        )
    )
    # shade on the right
    shapes.append(SH("path", "#000000", opacity=0.14, d=f"M 92 {y_top} L {top_r} {y_top} L {bot_r} {y_bot} L 82 {y_bot} Z"))
    # rim
    shapes.append(S("rect", x=20, y=52, width=88, height=12, rx=6, fill="#FF3B4E"))
    shapes.append(HL("line", opacity=0.6, x1=28, y1=56, x2=70, y2=56, stroke="#FFFFFF", stroke_width=3.5))
    return shapes


@icon("popcorn")
def popcorn():
    puffs = [(34, 50, 13), (52, 40, 14), (72, 38, 15), (92, 48, 13), (44, 30, 12), (64, 24, 13), (84, 30, 12)]
    shapes = []
    for x, y, r in puffs:
        shapes.append(S("circle", cx=x, cy=y, r=r, fill="#FFF1C9"))
        shapes.append(SH("circle", "#FFD34E", cx=x + r * 0.35, cy=y + r * 0.3, r=r * 0.45))
        shapes.append(HL("circle", opacity=0.8, cx=x - r * 0.35, cy=y - r * 0.35, r=r * 0.28))
    return shapes + _bucket()


# ---------------------------------------------------------------- hammer
@icon("hammer")
def hammer():
    return [
        G(
            "rotate(38 64 64)",
            S("rect", x=56, y=42, width=17, height=76, rx=8, fill="#D88E4E"),
            SH("rect", "#B86E34", x=66, y=46, width=5, height=50),
            S("rect", x=53, y=88, width=23, height=34, rx=10, fill="#FF5A4E"),
            SH("rect", "#D63A36", x=66, y=92, width=7, height=26, rx=3),
            S("path", d="M 24 26 Q 24 18 32 18 L 96 18 Q 104 18 104 26 L 104 46 Q 104 54 96 54 L 32 54 Q 24 54 24 46 Z", fill="#AEB9D3"),
            SH("rect", "#7F8CAD", x=24, y=42, width=80, height=12, rx=6),
            S("rect", x=88, y=14, width=22, height=44, rx=7, fill="#8E9BBB"),
            HL("line", opacity=0.8, x1=32, y1=26, x2=80, y2=26, stroke="#FFFFFF", stroke_width=5),
        )
    ]


# ---------------------------------------------------------------- star (upgrades)
@icon("star")
def star():
    return [
        S("polygon", points=star_points(60, 62, 52, 25), fill="#FFD23F"),
        SH("polygon", "#F5A500", points=star_points(60, 62, 52, 25), clip_path="url(#starshade)"),
        HL("polygon", opacity=0.6, points=star_points(52, 54, 20, 9)),
        S("circle", cx=98, cy=98, r=22, fill="#3DDC5A"),
        SH("path", "#25B048", d="M 117 90 A 20 20 0 0 1 90 117 A 22 22 0 0 0 117 90 Z"),
        S("path", fill="#FFFFFF", line=3.5, d="M 98 82 L 111 97 L 103 97 L 103 112 L 93 112 L 93 97 L 85 97 Z"),
    ]


DEFS["star"] = '<clipPath id="starshade"><rect x="60" y="62" width="70" height="70"/></clipPath>'


# ---------------------------------------------------------------- shop bag
@icon("shop")
def shop():
    return [
        S("path", fill="none", stroke_width=9, sil=True, d="M 44 50 L 44 38 Q 44 18 64 18 Q 84 18 84 38 L 84 50"),
        S("path", fill="none", stroke="#FFC23A", stroke_width=4, sil=False, d="M 44 50 L 44 38 Q 44 18 64 18 Q 84 18 84 38 L 84 50"),
        S("path", d="M 26 44 L 102 44 L 108 112 Q 108 118 102 118 L 26 118 Q 20 118 20 112 Z", fill="#8A5CFF"),
        SH("path", "#6A3FE0", d="M 84 44 L 102 44 L 108 112 Q 108 118 102 118 L 88 118 Z"),
        SH("rect", "#6A3FE0", x=24, y=44, width=80, height=9),
        S("polygon", points=star_points(62, 82, 19, 8.5), fill="#FFD23F", line=3.5),
        HL("line", opacity=0.6, x1=31, y1=62, x2=31, y2=100, stroke="#FFFFFF", stroke_width=5),
    ]


# ---------------------------------------------------------------- close X
@icon("close")
def close():
    return [
        S("rect", line=0, x=18, y=51, width=92, height=26, rx=13, fill="#FFFFFF", transform="rotate(45 64 64)"),
        S("rect", line=0, x=18, y=51, width=92, height=26, rx=13, fill="#FFFFFF", transform="rotate(-45 64 64)"),
    ]


# ---------------------------------------------------------------- cash register
@icon("register")
def register():
    return [
        S("rect", x=70, y=10, width=40, height=32, rx=7, fill="#2A1846"),
        S("path", sil=False, fill="none", stroke="#5CFF7F", stroke_width=4.5, d="M 97 20 C 94 16 84 16 84 22 C 84 28 97 26 97 32 C 97 38 86 39 83 34"),
        S("line", sil=False, stroke="#5CFF7F", stroke_width=4, x1=90, y1=14, x2=90, y2=39),
        S("rect", x=84, y=40, width=12, height=14, fill="#7C86A8"),
        S("path", d="M 26 52 L 102 52 L 110 92 L 18 92 Z", fill="#4F8BFF"),
        SH("path", "#356BE0", d="M 86 52 L 102 52 L 110 92 L 90 92 Z"),
        S("circle", cx=40, cy=64, r=5, fill="#FFFFFF", line=3),
        S("circle", cx=56, cy=64, r=5, fill="#FFFFFF", line=3),
        S("circle", cx=72, cy=64, r=5, fill="#FFFFFF", line=3),
        S("circle", cx=36, cy=80, r=5, fill="#FFFFFF", line=3),
        S("circle", cx=52, cy=80, r=5, fill="#FFD23F", line=3),
        S("circle", cx=68, cy=80, r=5, fill="#FFFFFF", line=3),
        S("rect", x=12, y=90, width=104, height=26, rx=6, fill="#3D63D9"),
        S("rect", x=50, y=99, width=28, height=8, rx=4, fill="#1E0B33", line=0),
        HL("line", opacity=0.55, x1=32, y1=57, x2=70, y2=57, stroke="#FFFFFF", stroke_width=4),
    ]


# ---------------------------------------------------------------- soda cup
@icon("soda")
def soda():
    return [
        G(
            "rotate(14 72 30)",
            S("rect", x=68, y=4, width=11, height=40, rx=5, fill="#FFFFFF"),
            SH("rect", "#FF3B4E", x=68, y=10, width=11, height=7),
            SH("rect", "#FF3B4E", x=68, y=24, width=11, height=7),
        ),
        S("path", d="M 32 40 L 96 40 L 88 120 Q 87 124 82 124 L 46 124 Q 41 124 40 120 Z", fill="#FF3B4E"),
        S("path", sil=False, d="M 35 70 Q 50 62 64 70 Q 78 78 93 70 L 90 96 Q 76 104 64 96 Q 52 88 38 96 Z", fill="#FFF6EC", line=3.5),
        SH("path", "#000000", opacity=0.15, d="M 80 40 L 96 40 L 88 120 Q 87 124 82 124 L 76 124 Z"),
        S("rect", x=26, y=30, width=76, height=14, rx=7, fill="#F2F4FF"),
        SH("rect", "#C9CEE6", x=26, y=38, width=76, height=6, rx=3),
        HL("line", opacity=0.6, x1=44, y1=50, x2=46, y2=110, stroke="#FFFFFF", stroke_width=5),
    ]


# ---------------------------------------------------------------- broom
@icon("broom")
def broom():
    return [
        G(
            "rotate(-36 64 64)",
            S("rect", x=58, y=0, width=13, height=72, rx=6, fill="#D88E4E"),
            SH("rect", "#B86E34", x=66, y=4, width=4, height=64),
            S("path", d="M 44 76 L 84 76 L 100 124 Q 64 132 28 124 Z", fill="#FFC93C"),
            SH("path", "#F2A100", d="M 70 76 L 84 76 L 100 124 Q 88 127 78 128 Z"),
            S("line", sil=False, x1=56, y1=84, x2=50, y2=122, stroke=OUT, stroke_width=3, opacity=0.5),
            S("line", sil=False, x1=64, y1=84, x2=64, y2=124, stroke=OUT, stroke_width=3, opacity=0.5),
            S("line", sil=False, x1=72, y1=84, x2=78, y2=122, stroke=OUT, stroke_width=3, opacity=0.5),
            S("rect", x=40, y=66, width=48, height=14, rx=5, fill="#FF5A4E"),
        ),
        S("path", fill="#FFFFFF", line=3, d="M 100 14 L 104 26 L 116 30 L 104 34 L 100 46 L 96 34 L 84 30 L 96 26 Z"),
        S("path", fill="#FFFFFF", line=3, d="M 108 56 L 110 62 L 116 64 L 110 66 L 108 72 L 106 66 L 100 64 L 106 62 Z"),
    ]


# ---------------------------------------------------------------- arrow (pointer)
@icon("arrow")
def arrow():
    return [
        S("path", d="M 46 14 L 82 14 Q 86 14 86 18 L 86 62 L 108 62 Q 114 62 110 68 L 68 116 Q 64 120 60 116 L 18 68 Q 14 62 20 62 L 42 62 L 42 18 Q 42 14 46 14 Z", fill="#FFD23F"),
        SH("path", "#F5A500", d="M 74 14 L 82 14 Q 86 14 86 18 L 86 62 L 108 62 Q 114 62 110 68 L 68 116 Q 64 120 60 116 L 58 113 L 102 66 L 74 66 Z"),
        HL("line", opacity=0.75, x1=52, y1=24, x2=52, y2=60, stroke="#FFFFFF", stroke_width=6),
    ]


# ---------------------------------------------------------------- pin
@icon("pin")
def pin():
    return [
        S("path", d="M 64 120 Q 58 106 40 86 Q 26 70 26 52 Q 26 16 64 14 Q 102 16 102 52 Q 102 70 88 86 Q 70 106 64 120 Z", fill="#FF4D6D"),
        SH("path", "#D92E50", d="M 64 120 Q 70 106 88 86 Q 102 70 102 52 Q 102 34 92 25 Q 96 36 94 52 Q 92 72 76 92 Z"),
        S("circle", cx=64, cy=50, r=15, fill="#FFFFFF"),
        HL("path", opacity=0.6, d="M 36 50 Q 38 28 58 24 Q 44 32 42 52 Z"),
    ]


# ---------------------------------------------------------------- box
@icon("box")
def box():
    return [
        S("path", d="M 20 46 L 64 28 L 108 46 L 64 64 Z", fill="#F2B56B"),
        S("path", d="M 20 46 L 64 64 L 64 116 L 20 98 Z", fill="#E09A4F"),
        S("path", d="M 108 46 L 64 64 L 64 116 L 108 98 Z", fill="#C97E37"),
        S("path", sil=False, d="M 42 37 L 86 55 L 86 66 L 42 48 Z", fill="#FFE1A8", line=3),
        S("path", sil=False, d="M 86 55 L 86 66 L 98 61 L 98 50 Z", fill="#F2C680", line=3),
    ]


# ---------------------------------------------------------------- seat
@icon("seat")
def seat():
    return [
        S("rect", x=32, y=14, width=64, height=66, rx=16, fill="#E63950"),
        SH("rect", "#C42740", x=70, y=18, width=22, height=58, rx=10),
        S("rect", sil=False, x=44, y=24, width=40, height=44, rx=10, fill="#FF5A6E", line=3.5),
        S("rect", x=22, y=70, width=84, height=26, rx=11, fill="#FF5A6E"),
        SH("rect", "#E63950", x=22, y=84, width=84, height=12, rx=6),
        S("rect", x=10, y=56, width=20, height=50, rx=8, fill="#5A3E8E"),
        S("rect", x=98, y=56, width=20, height=50, rx=8, fill="#5A3E8E"),
        S("rect", x=30, y=96, width=12, height=20, rx=4, fill="#3A2A5E"),
        S("rect", x=86, y=96, width=12, height=20, rx=4, fill="#3A2A5E"),
        HL("line", opacity=0.6, x1=50, y1=30, x2=70, y2=30, stroke="#FFFFFF", stroke_width=5),
    ]


# ---------------------------------------------------------------- screen
@icon("screen")
def screen():
    return [
        S("rect", x=6, y=16, width=116, height=78, rx=8, fill="#2B2F45"),
        S("rect", sil=False, x=16, y=24, width=96, height=62, rx=4, fill="#8FDBFF", line=3.5),
        SH("path", "#64C3F2", d="M 70 24 L 112 24 L 112 86 L 40 86 Z"),
        S("path", sil=False, fill="#FFFFFF", line=4, d="M 54 40 L 82 55 L 54 70 Z"),
        S("path", d="M 6 16 L 30 16 Q 26 50 14 98 L 6 98 Z", fill="#E63950"),
        S("path", d="M 122 16 L 98 16 Q 102 50 114 98 L 122 98 Z", fill="#E63950"),
        S("rect", x=4, y=8, width=120, height=14, rx=6, fill="#C42740"),
        S("rect", x=40, y=98, width=48, height=10, rx=4, fill="#5A3E8E"),
        S("rect", x=58, y=92, width=12, height=10, fill="#5A3E8E"),
    ]


# ---------------------------------------------------------------- bricks
@icon("bricks")
def bricks():
    shapes = [S("rect", x=10, y=22, width=108, height=86, rx=6, fill="#B8482A")]
    rows = [22, 43.5, 65, 86.5]
    for r, y in enumerate(rows):
        offset = 0 if r % 2 == 0 else -18
        x = 10 + offset
        while x < 118:
            w = 36
            x0, x1 = max(x, 10), min(x + w, 118)
            if x1 - x0 > 4:
                shapes.append(
                    S(
                        "rect",
                        sil=False,
                        x=x0 + 2,
                        y=y + 2,
                        width=x1 - x0 - 4,
                        height=21.5 - 4,
                        rx=3,
                        fill="#F0683F" if (r + int(x)) % 3 else "#E85A35",
                        line=0,
                    )
                )
                shapes.append(HL("rect", opacity=0.35, x=x0 + 4, y=y + 4, width=max(x1 - x0 - 16, 2), height=4, rx=2))
            x += w
    shapes.append(S("rect", sil=False, x=10, y=22, width=108, height=86, rx=6, fill="none"))
    return shapes


# ---------------------------------------------------------------- floor tiles
@icon("tiles")
def tiles():
    top, right, bottom, left = (64, 34), (120, 64), (64, 94), (8, 64)

    def mid(a, b):
        return ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)

    c = (64, 64)
    tr, rb, bl, lt = mid(top, right), mid(right, bottom), mid(bottom, left), mid(left, top)

    def quad(a, b, cc, d, fill):
        return S("path", sil=False, line=3, fill=fill, d=f"M {a[0]} {a[1]} L {b[0]} {b[1]} L {cc[0]} {cc[1]} L {d[0]} {d[1]} Z")

    return [
        S("path", d=f"M {left[0]} {left[1]} L {bottom[0]} {bottom[1]} L {right[0]} {right[1]} L 120 76 L 64 106 L 8 76 Z", fill="#7A5AC8"),
        SH("path", "#5A3E8E", d="M 64 94 L 120 64 L 120 76 L 64 106 Z"),
        S("path", d=f"M {top[0]} {top[1]} L {right[0]} {right[1]} L {bottom[0]} {bottom[1]} L {left[0]} {left[1]} Z", fill="#FFF3D6"),
        quad(top, tr, c, lt, "#FFF3D6"),
        quad(tr, right, rb, c, "#FFB84D"),
        quad(c, rb, bottom, bl, "#FFF3D6"),
        quad(lt, c, bl, left, "#FFB84D"),
        HL("path", opacity=0.5, d="M 64 40 L 80 48 L 64 56 L 48 48 Z"),
    ]


# ---------------------------------------------------------------- plant
@icon("plant")
def plant():
    def leaf(cx, cy, rx, ry, rot, fill="#46C96B"):
        return S("ellipse", cx=cx, cy=cy, rx=rx, ry=ry, fill=fill, transform=f"rotate({rot} {cx} {cy})")

    return [
        leaf(42, 44, 12, 28, -38),
        leaf(86, 44, 12, 28, 38),
        leaf(64, 30, 13, 30, 0, "#5BDB7E"),
        leaf(34, 64, 10, 22, -70, "#3AB85E"),
        leaf(94, 64, 10, 22, 70, "#3AB85E"),
        S("line", sil=False, x1=64, y1=12, x2=64, y2=60, stroke="#2E9A4E", stroke_width=3),
        S("path", d="M 34 72 L 94 72 L 86 118 Q 85 122 80 122 L 48 122 Q 43 122 42 118 Z", fill="#E87A4F"),
        SH("path", "#C95C34", d="M 74 72 L 94 72 L 86 118 Q 85 122 80 122 L 70 122 Z"),
        S("rect", x=28, y=66, width=72, height=14, rx=6, fill="#FF9466"),
        HL("line", opacity=0.6, x1=46, y1=88, x2=49, y2=112, stroke="#FFFFFF", stroke_width=5),
    ]


# ---------------------------------------------------------------- palette (paint)
@icon("palette")
def palette():
    body = "M 64 14 Q 112 14 118 56 Q 122 86 96 90 Q 84 92 86 104 Q 88 118 70 118 Q 22 118 10 76 Q 2 40 30 22 Q 44 14 64 14 Z"
    return [
        S("path", d=body, fill="#F5C98B"),
        SH("path", "#E3A862", d="M 118 56 Q 122 86 96 90 Q 84 92 86 104 Q 88 118 70 118 Q 52 118 40 110 Q 80 112 80 98 Q 78 84 92 82 Q 112 80 118 56 Z"),
        S("ellipse", cx=74, cy=100, rx=8, ry=7, fill="#5E3B9E", line=3),
        S("circle", cx=40, cy=40, r=11, fill="#FF3B4E", line=3.5),
        S("circle", cx=68, cy=32, r=11, fill="#FFD23F", line=3.5),
        S("circle", cx=94, cy=46, r=11, fill="#3DA9FF", line=3.5),
        S("circle", cx=30, cy=70, r=11, fill="#3DDC5A", line=3.5),
        S("circle", cx=52, cy=92, r=9, fill="#B05CFF", line=3.5),
        HL("circle", opacity=0.7, cx=37, cy=37, r=3.5),
        HL("circle", opacity=0.7, cx=65, cy=29, r=3.5),
        HL("circle", opacity=0.7, cx=91, cy=43, r=3.5),
        HL("circle", opacity=0.7, cx=27, cy=67, r=3.5),
    ]


# ---------------------------------------------------------------- bell (counters)
@icon("bell")
def bell():
    return [
        S("rect", x=58, y=14, width=12, height=14, rx=4, fill="#FFD23F"),
        S("path", d="M 20 90 Q 20 38 64 34 Q 108 38 108 90 Z", fill="#FFD23F"),
        SH("path", "#F5A500", d="M 82 38 Q 108 46 108 90 L 90 90 Q 92 56 82 38 Z"),
        HL("path", opacity=0.65, d="M 34 80 Q 34 54 54 46 Q 44 60 44 80 Z"),
        S("rect", x=8, y=88, width=112, height=16, rx=7, fill="#8A5CFF"),
        S("rect", x=16, y=102, width=96, height=14, rx=5, fill="#6A3FE0"),
    ]


# ---------------------------------------------------------------- turn arrows
def _turn(mirror):
    shapes = [
        S("path", fill="none", stroke_width=14, sil=True, d="M 98 70 A 36 36 0 1 1 74 34"),
        S("path", fill="none", stroke="#FFFFFF", stroke_width=12, sil=False, d="M 98 70 A 36 36 0 1 1 74 34"),
        S("path", d="M 68 14 L 98 36 L 66 54 Z", fill="#FFFFFF"),
    ]
    if mirror:
        return [G("translate(128 0) scale(-1 1)", *shapes)]
    return shapes


@icon("turnLeft")
def turn_left():
    return _turn(True)


@icon("turnRight")
def turn_right():
    return _turn(False)


# ---------------------------------------------------------------- undo
@icon("undo")
def undo():
    # A hook arrow back to the left, in the turn arrows' white (build mode's
    # UNDO, D-031).
    tail = "M 46 48 H 78 A 26 26 0 0 1 78 100 H 58"
    return [
        S("path", fill="none", stroke_width=14, sil=True, d=tail),
        S("path", fill="none", stroke="#FFFFFF", stroke_width=12, sil=False, d=tail),
        S("path", d="M 14 48 L 50 20 L 50 76 Z", fill="#FFFFFF"),
    ]


# ---------------------------------------------------------------- check
@icon("check")
def check():
    return [
        S("path", d="M 14 66 L 30 50 L 52 72 L 98 22 L 114 38 L 52 102 Z", fill="#3DDC5A"),
        SH("path", "#25B048", d="M 52 102 L 114 38 L 108 32 L 52 92 Z"),
        HL("path", opacity=0.6, d="M 22 66 L 30 58 L 52 80 L 52 86 Z"),
    ]


# ---------------------------------------------------------------- lock
@icon("lock")
def lock():
    return [
        S("path", fill="none", stroke_width=12, sil=True, d="M 40 60 L 40 44 Q 40 18 64 18 Q 88 18 88 44 L 88 60"),
        S("path", fill="none", stroke="#C7CEE3", stroke_width=10, sil=False, d="M 40 60 L 40 44 Q 40 18 64 18 Q 88 18 88 44 L 88 60"),
        S("rect", x=22, y=56, width=84, height=62, rx=12, fill="#FFC23A"),
        SH("rect", "#F29B12", x=80, y=60, width=22, height=54, rx=8),
        S("circle", cx=64, cy=80, r=9, fill=OUT, line=0),
        S("rect", x=60, y=82, width=8, height=18, rx=3, fill=OUT, line=0),
        HL("line", opacity=0.6, x1=32, y1=66, x2=32, y2=106, stroke="#FFFFFF", stroke_width=5),
    ]


# ---------------------------------------------------------------- sparkle
@icon("sparkle")
def sparkle():
    return [
        S("path", fill="#FFFFFF", d="M 64 8 Q 70 52 120 64 Q 70 76 64 120 Q 58 76 8 64 Q 58 52 64 8 Z"),
        SH("path", "#FFE48A", d="M 64 30 Q 68 58 98 64 Q 68 70 64 98 Q 60 70 30 64 Q 60 58 64 30 Z"),
    ]


# ---------------------------------------------------------------- gear (settings, later)
@icon("gear")
def gear():
    teeth = []
    for i in range(8):
        teeth.append(S("rect", x=56, y=8, width=16, height=24, rx=4, fill="#AEB9D3", transform=f"rotate({i * 45} 64 64)"))
    return teeth + [
        S("circle", cx=64, cy=64, r=40, fill="#AEB9D3"),
        SH("path", "#7F8CAD", d="M 100 50 A 38 38 0 0 1 50 100 A 40 40 0 0 0 100 50 Z"),
        S("circle", cx=64, cy=64, r=16, fill="#2A1846"),
        HL("path", opacity=0.6, d="M 30 60 A 34 34 0 0 1 60 30 L 60 37 A 27 27 0 0 0 37 60 Z"),
    ]


def render_all(outdir, out=OUT):
    os.makedirs(outdir, exist_ok=True)
    for name, fn in ICONS.items():
        shapes = fn()
        text = svg(shapes, out=out, defs=DEFS.get(name, ""))
        with open(os.path.join(outdir, f"{name}.svg"), "w") as f:
            f.write(text)
    return list(ICONS)




# ================================================================ catalog items
def _seat_shapes(body="#E63950", cushion="#FF5A6E", arm="#5A3E8E", leg="#3A2A5E", shade="#C42740", hl=True):
    shapes = [
        S("rect", x=32, y=14, width=64, height=66, rx=16, fill=body),
        SH("rect", shade, x=70, y=18, width=22, height=58, rx=10),
        S("rect", sil=False, x=44, y=24, width=40, height=44, rx=10, fill=cushion, line=3.5),
        S("rect", x=22, y=70, width=84, height=26, rx=11, fill=cushion),
        SH("rect", body, x=22, y=84, width=84, height=12, rx=6),
        S("rect", x=10, y=56, width=20, height=50, rx=8, fill=arm),
        S("rect", x=98, y=56, width=20, height=50, rx=8, fill=arm),
        S("rect", x=30, y=96, width=12, height=20, rx=4, fill=leg),
        S("rect", x=86, y=96, width=12, height=20, rx=4, fill=leg),
    ]
    if hl:
        shapes.append(HL("line", opacity=0.6, x1=50, y1=30, x2=70, y2=30, stroke="#FFFFFF", stroke_width=5))
    return shapes


def _seats(n, scale, y, gap=0):
    width = 128 * scale
    total = n * width - (n - 1) * (20 * scale) + gap
    x0 = (128 - total) / 2
    groups = []
    for i in range(n):
        x = x0 + i * (width - 20 * scale)
        groups.append(G(f"translate({x:.1f} {y:.1f}) scale({scale})", *_seat_shapes()))
    return groups


def _badge(text, cx=104, cy=104, r=20):
    return [
        S("circle", cx=cx, cy=cy, r=r, fill="#FFD23F"),
        SH("path", "#F5A500", d=f"M {cx + r * 0.9:.1f} {cy - r * 0.4:.1f} A {r} {r} 0 0 1 {cx - r * 0.4:.1f} {cy + r * 0.9:.1f} A {r * 1.05:.1f} {r * 1.05:.1f} 0 0 0 {cx + r * 0.9:.1f} {cy - r * 0.4:.1f} Z"),
        S("text", sil=False, line=0, x=cx, y=cy + r * 0.52, fill="#1E0B33", font_family="Luckiest Guy", font_size=r * 1.45, text_anchor="middle", _text=text),
    ]


@icon("seat_pair")
def seat_pair():
    return _seats(2, 0.56, 30)


def _seat_diagonal(n):
    groups = []
    for i in range(n):
        t = i / max(n - 1, 1)
        scale = 0.42 + 0.2 * t
        x = 62 - 58 * t
        y = 6 + 44 * t
        groups.append(G(f"translate({x:.1f} {y:.1f}) scale({scale:.2f})", *_seat_shapes()))
    return groups


@icon("seat_row")
def seat_row():
    return _seat_diagonal(3) + _badge("4")


@icon("seat_row_6")
def seat_row_6():
    return _seat_diagonal(3) + _badge("6")


@icon("loveseat")
def loveseat():
    heart = "M 64 46 C 56 34 40 34 40 48 C 40 58 52 64 64 74 C 76 64 88 58 88 48 C 88 34 72 34 64 46 Z"
    return [
        S("rect", x=14, y=22, width=100, height=62, rx=20, fill="#E63950"),
        SH("rect", "#C42740", x=84, y=26, width=26, height=54, rx=12),
        S("path", sil=False, d=heart, fill="#FF8FA3", line=3.5),
        HL("circle", opacity=0.7, cx=50, cy=45, r=4),
        S("rect", x=8, y=74, width=112, height=26, rx=11, fill="#FF5A6E"),
        SH("rect", "#E63950", x=8, y=88, width=112, height=12, rx=6),
        S("rect", x=2, y=60, width=18, height=48, rx=8, fill="#5A3E8E"),
        S("rect", x=108, y=60, width=18, height=48, rx=8, fill="#5A3E8E"),
        S("rect", x=24, y=100, width=12, height=16, rx=4, fill="#3A2A5E"),
        S("rect", x=92, y=100, width=12, height=16, rx=4, fill="#3A2A5E"),
    ]


@icon("sofa")
def sofa():
    return [
        S("rect", x=10, y=34, width=108, height=46, rx=16, fill="#3BB8A0"),
        SH("rect", "#2A9A85", x=86, y=38, width=28, height=40, rx=12),
        S("rect", sil=False, x=22, y=44, width=40, height=30, rx=10, fill="#5AD6BD", line=3.5),
        S("rect", sil=False, x=66, y=44, width=40, height=30, rx=10, fill="#5AD6BD", line=3.5),
        S("rect", x=14, y=70, width=100, height=26, rx=10, fill="#5AD6BD"),
        SH("rect", "#3BB8A0", x=14, y=84, width=100, height=12, rx=6),
        S("rect", x=2, y=54, width=22, height=50, rx=10, fill="#3BB8A0"),
        S("rect", x=104, y=54, width=22, height=50, rx=10, fill="#3BB8A0"),
        S("rect", x=18, y=102, width=10, height=14, rx=3, fill="#7A4B2A"),
        S("rect", x=100, y=102, width=10, height=14, rx=3, fill="#7A4B2A"),
        HL("line", opacity=0.6, x1=30, y1=50, x2=46, y2=50, stroke="#FFFFFF", stroke_width=4),
        HL("line", opacity=0.6, x1=74, y1=50, x2=90, y2=50, stroke="#FFFFFF", stroke_width=4),
    ]


@icon("recliner")
def recliner():
    crown = "M 40 24 L 46 6 L 56 16 L 64 2 L 72 16 L 82 6 L 88 24 Z"
    return [G("translate(0 8)", *_seat_shapes(body="#7B4BE0", cushion="#9C72FF", arm="#FFC23A", leg="#3A2A5E", shade="#5E34C2")),
            S("path", d=crown, fill="#FFD23F", line=3.5),
            HL("circle", opacity=0.8, cx=64, cy=12, r=2.5)]


@icon("beanbag")
def beanbag():
    blob = "M 22 104 Q 6 98 12 76 Q 20 46 44 30 Q 64 18 84 30 Q 108 46 116 76 Q 122 98 106 104 Q 64 116 22 104 Z"
    return [
        S("path", d=blob, fill="#E8803F"),
        SH("path", "#C9642A", d="M 84 30 Q 108 46 116 76 Q 122 98 106 104 Q 90 108 74 109 Q 100 96 98 72 Q 96 48 84 30 Z"),
        S("path", sil=False, fill="none", d="M 34 78 Q 64 92 96 76", line=3.5),
        HL("path", opacity=0.55, d="M 30 70 Q 36 48 52 38 Q 44 54 40 72 Z"),
    ]



# ================================================================ more catalog items
def _brick_wall(x, y, w, h, base="#B8482A", light="#F0683F", alt="#E85A35", rows=None):
    shapes = [S("rect", x=x, y=y, width=w, height=h, rx=6, fill=base)]
    rows = rows or max(1, round(h / 21.5))
    rh = h / rows
    for r in range(rows):
        ry = y + r * rh
        offset = 0 if r % 2 == 0 else -18
        bx = x + offset
        while bx < x + w:
            x0, x1 = max(bx, x), min(bx + 36, x + w)
            if x1 - x0 > 4:
                shapes.append(S("rect", sil=False, line=0, x=x0 + 2, y=ry + 2, width=x1 - x0 - 4, height=rh - 4, rx=3,
                                fill=light if (r + int(bx)) % 3 else alt))
                shapes.append(HL("rect", opacity=0.35, x=x0 + 4, y=ry + 4, width=max(x1 - x0 - 16, 2), height=4, rx=2))
            bx += 36
    shapes.append(S("rect", sil=False, x=x, y=y, width=w, height=h, rx=6, fill="none"))
    return shapes


@icon("wall_short")
def wall_short():
    return _brick_wall(32, 22, 64, 86)


@icon("wall_half")
def wall_half():
    return _brick_wall(10, 62, 108, 46, rows=2)


@icon("pillar")
def pillar():
    return [
        S("rect", x=30, y=104, width=68, height=16, rx=5, fill="#E9DFC6"),
        S("rect", x=38, y=28, width=52, height=78, fill="#FFF6E0"),
        SH("rect", "#E3D6B4", x=74, y=28, width=16, height=78),
        S("line", sil=False, x1=52, y1=34, x2=52, y2=100, stroke=OUT, stroke_width=3, opacity=0.35),
        S("line", sil=False, x1=64, y1=34, x2=64, y2=100, stroke=OUT, stroke_width=3, opacity=0.35),
        S("line", sil=False, x1=76, y1=34, x2=76, y2=100, stroke=OUT, stroke_width=3, opacity=0.35),
        S("rect", x=26, y=14, width=76, height=18, rx=5, fill="#E9DFC6"),
        S("rect", x=34, y=8, width=60, height=10, rx=4, fill="#FFD23F"),
        HL("line", opacity=0.7, x1=44, y1=40, x2=44, y2=96, stroke="#FFFFFF", stroke_width=4),
    ]


def _doorway(opening):
    x0 = 64 - opening / 2
    return [
        S("rect", x=8, y=18, width=112, height=96, rx=6, fill="#8A5CFF"),
        SH("rect", "#6A3FE0", x=8, y=88, width=112, height=26, rx=6),
        S("path", sil=False, d=f"M {x0} 114 L {x0} 44 Q {x0} 36 {x0 + 8} 36 L {x0 + opening - 8} 36 Q {x0 + opening} 36 {x0 + opening} 44 L {x0 + opening} 114 Z", fill="#2A1846", line=4),
        SH("path", "#FFD23F", opacity=0.9, d=f"M {x0 + 6} 114 L {x0 + opening - 6} 114 L {x0 + opening - 14} 100 L {x0 + 14} 100 Z"),
        HL("line", opacity=0.5, x1=16, y1=26, x2=16, y2=80, stroke="#FFFFFF", stroke_width=4),
    ]


@icon("doorway")
def doorway():
    return _doorway(40)


@icon("doorway_wide")
def doorway_wide():
    return _doorway(72)


@icon("curtain")
def curtain():
    return [
        S("rect", x=8, y=14, width=112, height=100, rx=6, fill="#2A1846"),
        SH("path", "#FFD23F", opacity=0.85, d="M 40 114 L 88 114 L 80 100 L 48 100 Z"),
        S("path", d="M 10 22 L 52 22 Q 50 60 40 74 Q 50 92 46 114 L 10 114 Z", fill="#E63950"),
        S("path", d="M 118 22 L 76 22 Q 78 60 88 74 Q 78 92 82 114 L 118 114 Z", fill="#E63950"),
        S("line", sil=False, x1=22, y1=30, x2=22, y2=110, stroke="#C42740", stroke_width=4),
        S("line", sil=False, x1=106, y1=30, x2=106, y2=110, stroke="#C42740", stroke_width=4),
        S("circle", cx=42, cy=74, r=6, fill="#FFD23F", line=3),
        S("circle", cx=86, cy=74, r=6, fill="#FFD23F", line=3),
        S("path", d="M 4 10 L 124 10 L 124 26 Q 104 36 84 26 Q 64 36 44 26 Q 24 36 4 26 Z", fill="#C42740"),
        S("rect", x=4, y=6, width=120, height=8, rx=4, fill="#FFD23F"),
    ]


@icon("window_wall")
def window_wall():
    return _brick_wall(8, 18, 112, 92, rows=4) + [
        S("rect", x=34, y=34, width=60, height=50, rx=6, fill="#8FDBFF"),
        SH("path", "#64C3F2", d="M 70 34 L 94 34 L 94 84 L 52 84 Z"),
        S("line", sil=False, x1=64, y1=36, x2=64, y2=82, stroke=OUT, stroke_width=4),
        S("line", sil=False, x1=36, y1=59, x2=92, y2=59, stroke=OUT, stroke_width=4),
        HL("line", opacity=0.8, x1=42, y1=42, x2=54, y2=42, stroke="#FFFFFF", stroke_width=4),
        S("rect", x=28, y=84, width=72, height=10, rx=4, fill="#FFF6E0"),
    ]


@icon("glass_wall")
def glass_wall():
    return [
        S("rect", x=12, y=14, width=104, height=96, rx=8, fill="#BDEBFF"),
        SH("path", "#8FDBFF", d="M 70 14 L 116 14 L 116 110 L 30 110 Z", opacity=0.8),
        HL("line", opacity=0.9, x1=26, y1=50, x2=50, y2=26, stroke="#FFFFFF", stroke_width=6),
        HL("line", opacity=0.9, x1=30, y1=70, x2=70, y2=30, stroke="#FFFFFF", stroke_width=4),
        HL("line", opacity=0.7, x1=78, y1=98, x2=100, y2=76, stroke="#FFFFFF", stroke_width=4),
        S("rect", x=8, y=108, width=112, height=12, rx=4, fill="#AEB9D3"),
        S("rect", sil=False, x=12, y=14, width=104, height=96, rx=8, fill="none"),
    ]


@icon("rope")
def rope():
    def post(cx):
        return [
            S("rect", x=cx - 18, y=104, width=36, height=12, rx=5, fill="#E5A92E"),
            S("rect", x=cx - 6, y=36, width=12, height=72, rx=4, fill="#FFD23F"),
            SH("rect", "#E5A92E", x=cx + 1, y=40, width=5, height=64),
            S("circle", cx=cx, cy=30, r=10, fill="#FFD23F"),
            HL("circle", opacity=0.8, cx=cx - 3, cy=27, r=3),
        ]
    return post(22) + post(106) + [
        S("path", fill="none", stroke_width=10, d="M 26 42 Q 64 84 102 42"),
        S("path", sil=False, fill="none", stroke="#E63950", stroke_width=8, d="M 26 42 Q 64 84 102 42"),
        S("path", sil=False, fill="none", stroke="#FF8FA3", stroke_width=2.5, d="M 34 50 Q 64 76 94 50", opacity=0.8),
    ]


def _floor(fill_a, fill_b, n, pattern="checker", detail=None):
    top, right, bottom, left = (64, 34), (120, 64), (64, 94), (8, 64)

    def lerp(a, b, t):
        return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)

    def point(u, v):
        # u along left->top edge direction (top-left side), v along left->bottom
        a = lerp(left, top, u)
        return (a[0] + (bottom[0] - left[0]) * v, a[1] + (bottom[1] - left[1]) * v)

    shapes = [
        S("path", d=f"M {left[0]} {left[1]} L {bottom[0]} {bottom[1]} L {right[0]} {right[1]} L 120 76 L 64 106 L 8 76 Z", fill="#5A3E8E"),
        S("path", d=f"M {top[0]} {top[1]} L {right[0]} {right[1]} L {bottom[0]} {bottom[1]} L {left[0]} {left[1]} Z", fill=fill_a),
    ]
    for i in range(n):
        for j in range(n):
            if pattern == "checker" and (i + j) % 2 == 0:
                continue
            if pattern == "planks" and j % 2 == 0:
                continue
            if pattern == "solid":
                continue
            p0, p1, p2, p3 = point(i / n, j / n), point((i + 1) / n, j / n), point((i + 1) / n, (j + 1) / n), point(i / n, (j + 1) / n)
            shapes.append(S("path", sil=False, line=0, fill=fill_b,
                            d=f"M {p0[0]:.1f} {p0[1]:.1f} L {p1[0]:.1f} {p1[1]:.1f} L {p2[0]:.1f} {p2[1]:.1f} L {p3[0]:.1f} {p3[1]:.1f} Z"))
    if pattern in ("checker", "planks"):
        for k in range(1, n):
            a, b = point(k / n, 0), point(k / n, 1)
            shapes.append(S("line", sil=False, x1=a[0], y1=a[1], x2=b[0], y2=b[1], stroke=OUT, stroke_width=2, opacity=0.35))
            if pattern == "checker":
                a, b = point(0, k / n), point(1, k / n)
                shapes.append(S("line", sil=False, x1=a[0], y1=a[1], x2=b[0], y2=b[1], stroke=OUT, stroke_width=2, opacity=0.35))
    if detail:
        shapes += detail
    shapes.append(S("path", sil=False, fill="none", d=f"M {top[0]} {top[1]} L {right[0]} {right[1]} L {bottom[0]} {bottom[1]} L {left[0]} {left[1]} Z"))
    shapes.append(HL("path", opacity=0.35, d="M 64 38 L 84 48 L 64 58 L 44 48 Z"))
    return shapes


CARPET_BORDER = [S("path", sil=False, fill="none", stroke="#FFD23F", stroke_width=4, d="M 64 42 L 105 64 L 64 86 L 23 64 Z")]


@icon("carpet")
def carpet():
    return _floor("#E63950", "#E63950", 1, "solid", CARPET_BORDER)


@icon("carpet_big")
def carpet_big():
    return _floor("#E63950", "#E63950", 1, "solid", CARPET_BORDER) + _badge("XL", 106, 30, 19)


@icon("floor_wood")
def floor_wood():
    return _floor("#D88E4E", "#C27A3C", 4, "planks")


@icon("floor_wood_big")
def floor_wood_big():
    return _floor("#D88E4E", "#C27A3C", 8, "planks") + _badge("XL", 106, 30, 19)


@icon("floor_tiles")
def floor_tiles():
    return _floor("#FFF3D6", "#FFB84D", 2, "checker")


@icon("floor_tiles_big")
def floor_tiles_big():
    return _floor("#FFF3D6", "#FFB84D", 4, "checker") + _badge("XL", 106, 30, 19)


@icon("poster")
def poster():
    return [
        S("rect", x=24, y=8, width=80, height=112, rx=8, fill="#FFC23A"),
        S("rect", sil=False, x=32, y=16, width=64, height=96, rx=4, fill="#5B37D6", line=4),
        SH("path", "#8A5CFF", d="M 32 16 L 96 16 L 96 60 Q 64 74 32 60 Z"),
        S("polygon", sil=False, points=star_points(64, 50, 18, 8), fill="#FFD23F", line=3.5),
        S("rect", sil=False, x=40, y=80, width=48, height=8, rx=4, fill="#FFFFFF", line=0),
        S("rect", sil=False, x=46, y=94, width=36, height=6, rx=3, fill="#FFFFFF", line=0, opacity=0.7),
        HL("line", opacity=0.6, x1=30, y1=20, x2=30, y2=60, stroke="#FFFFFF", stroke_width=3),
    ]


@icon("bin")
def bin_icon():
    return [
        S("path", d="M 30 40 L 98 40 L 90 116 Q 89 120 84 120 L 44 120 Q 39 120 38 116 Z", fill="#3DBFA8"),
        SH("path", "#2A9A85", d="M 78 40 L 98 40 L 90 116 Q 89 120 84 120 L 74 120 Z"),
        S("line", sil=False, x1=52, y1=52, x2=54, y2=108, stroke=OUT, stroke_width=3.5, opacity=0.5),
        S("line", sil=False, x1=76, y1=52, x2=74, y2=108, stroke=OUT, stroke_width=3.5, opacity=0.5),
        S("rect", x=22, y=28, width=84, height=16, rx=7, fill="#5AD6BD"),
        S("rect", x=52, y=16, width=24, height=14, rx=5, fill="#5AD6BD"),
        HL("line", opacity=0.6, x1=40, y1=50, x2=44, y2=104, stroke="#FFFFFF", stroke_width=4),
    ]


@icon("lamp")
def lamp():
    return [
        S("rect", x=36, y=110, width=56, height=10, rx=5, fill="#5A3E8E"),
        S("rect", x=59, y=46, width=10, height=66, rx=4, fill="#FFD23F"),
        SH("rect", "#E5A92E", x=64, y=50, width=4, height=58),
        S("path", d="M 42 12 L 86 12 L 98 52 L 30 52 Z", fill="#FF5A6E"),
        SH("path", "#E63950", d="M 72 12 L 86 12 L 98 52 L 82 52 Z"),
        S("line", sil=False, x1=38, y1=24, x2=90, y2=24, stroke="#FFD23F", stroke_width=4),
        HL("line", opacity=0.6, x1=48, y1=18, x2=42, y2=44, stroke="#FFFFFF", stroke_width=4),
        S("path", fill="#FFF3A8", line=3, d="M 20 60 L 30 64 L 22 70 Z"),
        S("path", fill="#FFF3A8", line=3, d="M 108 60 L 98 64 L 106 70 Z"),
        S("path", fill="#FFF3A8", line=3, d="M 40 66 L 46 70 L 38 78 Z"),
        S("path", fill="#FFF3A8", line=3, d="M 88 66 L 82 70 L 90 78 Z"),
    ]


@icon("now_showing")
def now_showing():
    shapes = [
        S("rect", x=24, y=86, width=10, height=34, rx=3, fill="#5A3E8E"),
        S("rect", x=94, y=86, width=10, height=34, rx=3, fill="#5A3E8E"),
        S("rect", x=6, y=16, width=116, height=74, rx=12, fill="#FF5C70"),
        SH("rect", "#C91F3E", x=6, y=60, width=116, height=30, rx=12),
        S("rect", sil=False, x=20, y=30, width=88, height=46, rx=6, fill="#2A1846", line=3.5),
        S("text", sil=False, line=0, x=64, y=61, fill="#FFD23F", font_family="Luckiest Guy", font_size=23, text_anchor="middle", _text="NOW"),
    ]
    for i in range(8):
        bx = 14 + i * 14.3
        shapes.append(S("circle", sil=False, cx=bx, cy=23, r=3.2, fill="#FFF6C2", line=2))
        shapes.append(S("circle", sil=False, cx=bx, cy=83, r=3.2, fill="#FFF6C2", line=2))
    return shapes


def _booth(awning_a, awning_b, emblem):
    shapes = [
        S("rect", x=18, y=58, width=92, height=56, rx=6, fill="#FFF6EC"),
        SH("rect", "#E8DCCB", x=86, y=58, width=24, height=56, rx=6),
        S("rect", x=12, y=94, width=104, height=22, rx=6, fill=awning_a),
        S("rect", x=22, y=40, width=8, height=56, fill="#5A3E8E"),
        S("rect", x=98, y=40, width=8, height=56, fill="#5A3E8E"),
    ]
    aw = "M 8 24 L 120 24 L 120 44 Q 106 54 92 44 Q 78 54 64 44 Q 50 54 36 44 Q 22 54 8 44 Z"
    shapes.append(S("path", d=aw, fill=awning_a))
    for i in range(4):
        x0 = 8 + i * 28 + 14
        shapes.append(SH("path", awning_b, d=f"M {x0} 24 L {x0 + 14} 24 L {x0 + 14} 46 Q {x0 + 7} 50 {x0} 46 Z"))
    shapes.append(S("path", sil=False, fill="none", d=aw))
    shapes.append(S("rect", x=4, y=16, width=120, height=10, rx=5, fill="#5A3E8E"))
    shapes.append(G("translate(40 54) scale(0.38)", *emblem))
    return shapes


@icon("ticket_booth")
def ticket_booth():
    return _booth("#E63950", "#FFF6EC", ticket())


@icon("snack_bar")
def snack_bar():
    return _booth("#FFC23A", "#FFF6EC", popcorn())


@icon("giant_popcorn")
def giant_popcorn():
    return popcorn() + _badge("XL", 106, 106, 19)


def _reel(cx, cy, r):
    """A silver film reel with three holes and a gold hub."""
    out = [
        S("circle", cx=cx, cy=cy, r=r, fill="#C7CEE3"),
        SH(
            "path",
            "#9AA3C2",
            d=f"M {cx + r * 0.7:.1f} {cy - r * 0.7:.1f} A {r} {r} 0 0 1 {cx - r * 0.7:.1f} {cy + r * 0.7:.1f} L {cx} {cy} Z",
        ),
    ]
    for dx, dy in ((0, -0.5), (0.43, 0.25), (-0.43, 0.25)):
        out.append(S("circle", sil=False, cx=cx + dx * r, cy=cy + dy * r, r=r * 0.2, fill=OUT, line=0))
    out.append(S("circle", sil=False, cx=cx, cy=cy, r=r * 0.17, fill="#FFD23F", line=3))
    return out


@icon("projector")
def projector():
    # The Projector build item (D-033): two reels on a slate body, a gold lens.
    return _reel(34, 38, 21) + _reel(76, 32, 23) + [
        S("rect", x=20, y=100, width=52, height=16, rx=5, fill="#2B2F45"),
        S("rect", x=8, y=56, width=82, height=48, rx=11, fill="#46507A"),
        SH("rect", "#343C5E", x=64, y=58, width=24, height=44, rx=9),
        SH("rect", "#343C5E", x=18, y=76, width=30, height=5, rx=2.5),
        SH("rect", "#343C5E", x=18, y=86, width=30, height=5, rx=2.5),
        HL("rect", opacity=0.45, x=14, y=61, width=40, height=6, rx=3),
        S("rect", x=86, y=66, width=18, height=30, rx=6, fill="#2B2F45"),
        S("circle", cx=106, cy=81, r=14, fill="#FFD23F"),
        S("circle", sil=False, cx=106, cy=81, r=7, fill="#FFF6C2", line=3),
    ]



# ---------------------------------------------------------------- room tool
@icon("room")
def room():
    # The Room card (D-031 slice 2): four walls and a door, seen from above.
    walls = (
        "M 48 120 L 8 120 L 8 8 L 120 8 L 120 120 L 80 120 L 80 102 "
        "L 102 102 L 102 26 L 26 26 L 26 102 L 48 102 Z"
    )
    shapes = [
        # The floor, wood planks, running out through the door gap.
        S("rect", x=26, y=26, width=76, height=94, fill="#D88E4E"),
        SH("rect", "#C27A3C", x=45, y=26, width=19, height=94),
        SH("rect", "#C27A3C", x=83, y=26, width=19, height=94),
        # The walls' shadow on the floor (top and left).
        SH("rect", "#9E5F2A", opacity=0.55, x=26, y=26, width=76, height=7),
        SH("rect", "#9E5F2A", opacity=0.55, x=26, y=26, width=7, height=76),
        S("path", d=walls, fill="#E85A35"),
        # Darker walls on the right and bottom, as on every icon.
        SH("path", "#B8482A", d="M 102 26 L 120 8 L 120 120 L 80 120 L 80 102 L 102 102 Z"),
    ]
    # Block joints along each wall.
    for x in (36, 64, 92):
        shapes.append(S("line", sil=False, x1=x, y1=10, x2=x, y2=24, stroke=OUT, stroke_width=3, opacity=0.35))
    for y in (36, 64, 92):
        shapes.append(S("line", sil=False, x1=10, y1=y, x2=24, y2=y, stroke=OUT, stroke_width=3, opacity=0.35))
        shapes.append(S("line", sil=False, x1=104, y1=y, x2=118, y2=y, stroke=OUT, stroke_width=3, opacity=0.35))
    shapes += [
        S("line", sil=False, x1=28, y1=104, x2=28, y2=118, stroke=OUT, stroke_width=3, opacity=0.35),
        S("line", sil=False, x1=100, y1=104, x2=100, y2=118, stroke=OUT, stroke_width=3, opacity=0.35),
        # The walls' outline again, over the shade.
        S("path", sil=False, d=walls, fill="none"),
        # The door: a gold leaf swung into the room, and its swing.
        S("path", sil=False, fill="none", stroke="#FFF6C2", stroke_width=3, stroke_dasharray="5 5",
          d="M 78 101 A 30 30 0 0 0 52 72"),
        S("rect", sil=False, x=47, y=70, width=8, height=32, rx=3, fill="#FFD23F", line=3.5),
        HL("line", opacity=0.7, x1=14, y1=14, x2=60, y2=14, stroke="#FFFFFF", stroke_width=4),
        HL("line", opacity=0.7, x1=14, y1=14, x2=14, y2=60, stroke="#FFFFFF", stroke_width=4),
    ]
    return shapes


# ---------------------------------------------------------------- stairs
@icon("stairs")
def stairs():
    # The Stairs build item (floors): five wooden steps up to the right and a
    # gold handrail.
    body = "M 10 116 L 10 99 L 30 99 L 30 82 L 50 82 L 50 65 L 70 65 L 70 48 L 90 48 L 90 31 L 118 31 L 118 116 Z"
    shapes = [
        # The handrail's posts and rail, behind the steps' outline.
        S("line", x1=20, y1=69, x2=20, y2=99, stroke="#FFD23F", stroke_width=6),
        S("line", x1=52, y1=41, x2=52, y2=65, stroke="#FFD23F", stroke_width=6),
        S("line", x1=80, y1=18, x2=80, y2=48, stroke="#FFD23F", stroke_width=6),
        S("path", d=body, fill="#C27A3C"),
        SH("path", "#9E5F2A", d="M 10 104 L 118 104 L 118 116 L 10 116 Z"),
        SH("path", "#9E5F2A", d="M 104 31 L 118 31 L 118 116 L 104 116 Z"),
    ]
    # Each step's tread: a lighter board with a shine.
    for x0, x1, y in ((10, 30, 99), (30, 50, 82), (50, 70, 65), (70, 90, 48), (90, 118, 31)):
        shapes.append(S("rect", sil=False, x=x0, y=y, width=x1 - x0, height=8, fill="#F0A960", line=3))
        shapes.append(HL("line", opacity=0.6, x1=x0 + 4, y1=y + 3, x2=x1 - 6, y2=y + 3, stroke="#FFFFFF", stroke_width=2.5))
    shapes += [
        S("path", sil=False, d=body, fill="none"),
        # The rail, on top.
        S("line", x1=14, y1=74, x2=86, y2=13, stroke="#FFD23F", stroke_width=8),
    ]
    return shapes


# ---------------------------------------------------------------- staff
@icon("staff")
def staff():
    # The Staff menu (D-041): a cinema usher's head, in a red cap with a gold
    # band and button, over a red bow tie.
    return [
        # The bow tie, behind the chin.
        S("path", d="M 64 106 L 34 92 Q 28 106 34 120 Z", fill="#E5334B"),
        S("path", d="M 64 106 L 94 92 Q 100 106 94 120 Z", fill="#E5334B"),
        SH("path", "#B81E3A", d="M 94 92 Q 100 106 94 120 L 84 115 Q 88 106 84 97 Z"),
        S("rect", x=56, y=98, width=16, height=16, rx=5, fill="#FF6378"),
        # The face.
        S("rect", x=30, y=34, width=68, height=60, rx=16, fill="#FFD23F"),
        SH("path", "#F5B400", d="M 82 34 L 82 34 Q 98 34 98 50 L 98 78 Q 98 94 82 94 L 76 94 Q 88 90 88 74 L 88 50 Q 88 38 82 34 Z"),
        S("ellipse", sil=False, line=0, cx=50, cy=62, rx=5, ry=7, fill="#1E0B33"),
        S("ellipse", sil=False, line=0, cx=76, cy=62, rx=5, ry=7, fill="#1E0B33"),
        S("path", sil=False, line=0, fill="none", stroke="#1E0B33", stroke_width=5, stroke_linecap="round", d="M 50 78 Q 63 88 76 78"),
        # The cap, its gold band and button.
        S("rect", x=34, y=10, width=60, height=30, rx=8, fill="#E5334B"),
        SH("rect", "#B81E3A", x=78, y=10, width=16, height=30, rx=6),
        S("rect", sil=False, x=34, y=30, width=60, height=10, rx=3, fill="#FFD23F", line=3.5),
        S("circle", sil=False, cx=64, cy=10, r=6, fill="#FFD23F", line=3.5),
        HL("rect", opacity=0.55, x=40, y=15, width=30, height=6, rx=3),
        HL("rect", opacity=0.5, x=37, y=40, width=8, height=30, rx=4),
    ]


if __name__ == "__main__":
    outdir = sys.argv[1] if len(sys.argv) > 1 else "icons"
    names = render_all(outdir)
    print(" ".join(names))
