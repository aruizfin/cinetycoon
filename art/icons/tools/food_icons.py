"""Five more icons in the same style, for the snack menu (PR #23):
hot dog, nachos, wings, cutlery (the snack worker) and a question mark
(an order the bar can't make). Usage: python3 food_icons.py <svg dir>
"""

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import icons as base  # noqa: E402
from icons import G, HL, S, SH, svg  # noqa: E402


def hotdog():
    return [
        G(
            "translate(64 66) scale(0.86) translate(-64 -64) rotate(-24 64 64)",
            # back half of the bun
            S("rect", x=12, y=40, width=104, height=34, rx=17, fill="#E8A24E"),
            # the sausage, longer than the bun
            S("rect", x=4, y=48, width=120, height=24, rx=12, fill="#D9483B"),
            SH("rect", "#B5322A", x=10, y=62, width=108, height=8, rx=4),
            HL("line", opacity=0.7, x1=16, y1=54, x2=52, y2=54, stroke="#FFFFFF", stroke_width=4),
            # mustard
            S("path", sil=False, line=0, fill="none", stroke="#FFD23F", stroke_width=5.5,
              d="M 20 58 Q 27 50 34 58 T 48 58 T 62 58 T 76 58 T 90 58 T 104 58"),
            # front half of the bun
            S("path", d="M 12 66 L 116 66 Q 116 92 92 92 L 36 92 Q 12 92 12 66 Z", fill="#FFC873"),
            SH("path", "#E59A3C", d="M 14 78 Q 20 92 36 92 L 92 92 Q 108 92 114 78 Q 100 86 64 86 Q 28 86 14 78 Z"),
            HL("line", opacity=0.75, x1=28, y1=74, x2=60, y2=74, stroke="#FFFFFF", stroke_width=4.5),
        )
    ]


def nachos():
    chips = [
        ("M 22 76 L 44 22 L 66 76 Z", -6),
        ("M 56 76 L 86 18 L 106 74 Z", 8),
        ("M 38 78 L 64 34 L 86 80 Z", 0),
    ]
    shapes = []
    for d, _ in chips:
        shapes.append(S("path", d=d, fill="#FFC43D"))
    shapes.append(SH("path", "#E89A1C", d="M 64 34 L 86 80 L 74 80 Z"))
    shapes.append(SH("path", "#E89A1C", d="M 86 18 L 106 74 L 96 74 Z"))
    shapes.append(HL("path", opacity=0.7, d="M 44 30 L 50 46 L 40 52 Z"))
    # melted cheese over the chips
    shapes.append(S("path", line=3.5, fill="#FF9F1C",
                    d="M 26 70 Q 34 58 46 64 Q 54 52 66 60 Q 76 50 88 60 Q 98 56 104 68 L 104 78 L 24 78 Z"))
    shapes.append(S("path", sil=False, line=3, fill="#FF9F1C", d="M 50 76 Q 50 90 56 90 Q 62 90 60 76 Z"))
    # the tray
    shapes.append(S("path", d="M 12 74 L 116 74 L 106 112 Q 104 118 98 118 L 30 118 Q 24 118 22 112 Z", fill="#E63950"))
    for x in (36, 60, 84):
        shapes.append(SH("path", "#FFF6EC", d=f"M {x} 74 L {x + 10} 74 L {x + 8} 118 L {x + 2} 118 Z"))
    shapes.append(S("path", sil=False, fill="none", d="M 12 74 L 116 74 L 106 112 Q 104 118 98 118 L 30 118 Q 24 118 22 112 Z"))
    shapes.append(SH("rect", "#000000", opacity=0.15, x=16, y=74, width=96, height=6))
    return shapes


def _drumstick():
    return [
        # the bone, with a knob at the end
        S("rect", x=58, y=62, width=14, height=46, rx=6, fill="#FFF6EC"),
        S("circle", cx=58, cy=110, r=9, fill="#FFF6EC"),
        S("circle", cx=72, cy=112, r=9, fill="#FFF6EC"),
        SH("rect", "#E6D9C6", x=66, y=66, width=5, height=40),
        # the meat
        S("path", fill="#E07A2E", d="M 64 8 Q 98 8 98 42 Q 98 62 76 74 L 54 74 Q 30 62 30 42 Q 30 8 64 8 Z"),
        SH("path", "#C0561A", d="M 98 42 Q 98 62 76 74 L 62 74 Q 86 62 88 40 Q 90 22 80 12 Q 98 18 98 42 Z"),
        HL("ellipse", opacity=0.65, cx=50, cy=28, rx=9, ry=13),
        SH("circle", "#B2481A", cx=74, cy=36, r=3.5),
        SH("circle", "#B2481A", cx=58, cy=52, r=3),
    ]


def wings():
    return [
        G("translate(64 58) scale(0.84) translate(-64 -64) rotate(-26 64 64) translate(-12 0)", *_drumstick()),
        G("translate(64 58) scale(0.84) translate(-64 -64) rotate(24 64 64) translate(14 4)", *_drumstick()),
    ]


def cutlery():
    fork = [
        S("rect", x=58, y=56, width=12, height=66, rx=6, fill="#8A5CFF"),
        SH("rect", "#6A3FE0", x=65, y=60, width=4, height=58, rx=2),
        S("path", fill="#C9D2E8", d="M 45 6 L 52 6 L 52 34 L 57 34 L 57 6 L 64 6 L 64 34 L 69 34 L 69 6 L 76 6 L 76 34 L 81 34 L 81 6 L 83 6 L 83 40 Q 83 58 64 58 Q 45 58 45 40 Z"),
        SH("path", "#99A4C4", d="M 76 40 L 82 40 Q 82 58 64 58 L 64 52 Q 76 52 76 40 Z"),
    ]
    knife = [
        S("rect", x=57, y=62, width=14, height=60, rx=6, fill="#E63950"),
        SH("rect", "#B81E36", x=65, y=66, width=4, height=52, rx=2),
        S("path", fill="#DDE3F2", d="M 58 64 L 58 26 Q 58 6 74 6 L 74 64 Z"),
        SH("path", "#A9B3CF", d="M 66 64 L 66 14 Q 70 8 74 6 L 74 64 Z"),
        HL("line", opacity=0.8, x1=63, y1=24, x2=63, y2=54, stroke="#FFFFFF", stroke_width=3.5),
    ]
    return [
        G("rotate(-32 64 64) translate(-8 0)", *fork),
        G("rotate(32 64 64) translate(8 0)", *knife),
    ]


def question():
    return [
        S("circle", cx=64, cy=64, r=54, fill="#8A5CFF"),
        SH("path", "#6A3FE0", d="M 116 64 A 52 52 0 0 1 30 104 A 56 56 0 0 0 112 44 Q 116 54 116 64 Z"),
        HL("ellipse", opacity=0.45, cx=44, cy=36, rx=16, ry=10, transform="rotate(-30 44 36)"),
        S("text", sil=False, line=0, x=66, y=98, fill="#FFFFFF", stroke="#1E0B33", stroke_width=9,
          paint_order="stroke", font_family="Luckiest Guy", font_size=86, text_anchor="middle", _text="?"),
    ]


NEW = {"hotdog": hotdog, "nachos": nachos, "wings": wings, "cutlery": cutlery, "question": question}

if __name__ == "__main__":
    outdir = sys.argv[1]
    os.makedirs(outdir, exist_ok=True)
    for name, fn in NEW.items():
        with open(os.path.join(outdir, f"{name}.svg"), "w") as f:
            f.write(svg(fn(), out=base.OUT))
    print(" ".join(NEW))
