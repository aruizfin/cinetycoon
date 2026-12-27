"""The ticket booth: 8 x 4 studs, about 9.6 high.

A thin curved counter in front (y -2 to -0.4), room for two workers behind
it, side counters, and a marquee sign over it all. On the counter: the cash
register (its drawer is a piece of its own, so it can slide), the ticket
machine, a roll of tickets and the little TV. The words on the sign, the TV
and the register are drawn by the game.
"""
from kit import *

TOP = 3.5  # the countertop, as the game's Counter part
FRONT, BACK = -2.0, -0.4  # the front counter, front to back
BODY, PROPS, DRAWER, FACE = "Ticket_Body", "Ticket_Props", "Ticket_Drawer", "Ticket_Face"
BULBS = ("Ticket_BulbsA", "Ticket_BulbsB")


def counter(width, y0, y1, corner, body, props, step=0.5, rib=None, second=None, gap=None):
    """The curved front: kick plate, ribs, two gold bands, a pale top.
    `gap`: (x0, x1) left without ribs (the snack bar's candy case)."""
    cy, d = (y0 + y1) / 2, y1 - y0

    def shape(grow, seg=4):
        return [(x, y + cy) for x, y in round_rect(width - 0.5 + grow * 2, d - 0.25 + grow * 2, corner + grow, 0.12, seg)]
    ring("kick", shape(-0.1), shape(-0.4), 0.0, 0.4, "plum", props)
    ring("bandLow", shape(0.17), shape(-0.05), 0.36, 0.56, "gold", props, 0.2)
    ring("bandHigh", shape(0.17), shape(-0.05), 2.84, 3.04, "gold", props, 0.2)
    prism("top", shape(0.27), 3.1, TOP, "marble", props, 0.09, 2, both=True, caps="t")
    return shape


def outline_path(shape, y1, x0=None, x1=None):
    """The counter's outline from its back left corner round the front to its back right."""
    out = shape(0, 6)
    front = out[:14]
    path = [(front[0][0], y1 - 0.14)] + front + [(front[-1][0], y1 - 0.14)]
    if x0 is not None:
        left = [p for p in path if p[0] < x0 - 1e-6 and p[1] <= max(q[1] for q in path)]
        right = [p for p in path if p[0] > x1 + 1e-6]
        yf = min(p[1] for p in path)
        return left + [(x0, yf)], [(x1, yf)] + right
    return path


def register(loc, rot):
    """A chunky old cash register, keys toward its own -y; the drawer slides that way."""
    with Group(loc, rot):
        box("regFoot", (1.8, 1.5, 0.12), (0, 0, 0.06), "gold", PROPS, 0.03, no="b")
        # Low box round the drawer: two sides and a lid.
        box("regLow", (1.7, 1.4, 0.42), (0, 0, 0.33), "mintDark", PROPS, 0.05, no="b")
        side = [(-0.7, 0.54), (0.66, 0.54), (0.66, 1.5), (0.42, 1.64), (0.12, 1.64), (-0.02, 1.2), (-0.66, 0.8)]
        bm = bmesh.new()
        a = [bm.verts.new((-0.8, y, z)) for y, z in side]
        b = [bm.verts.new((0.8, y, z)) for y, z in side]
        bm.faces.new(a)
        bm.faces.new(list(reversed(b)))
        for i in range(len(side)):
            j = (i + 1) % len(side)
            bm.faces.new((a[i], b[i], b[j], a[j]))
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.06, segments=1, affect="EDGES", profile=0.5)
        add("regBody", bm, "mint", PROPS, 50)
        slope = math.atan2(0.4, 0.64)
        for r in range(3):
            for c in range(5):
                v = 0.13 + r * 0.2
                tone = ("cream" if (r + c) % 2 else "gold") if c < 4 else ("green" if r == 0 else "red")
                box("key", (0.2, 0.15, 0.13), (-0.56 + c * 0.28, -0.66 + v * math.cos(slope), 0.8 + v * math.sin(slope) + 0.05), tone, PROPS, rot=(math.degrees(slope), 0, 0), no="b")
        # The price flag on top (its two windows are drawn by the game).
        box("flag", (1.24, 0.34, 0.66), (0, 0.3, 1.92), "gold", PROPS, 0.1)
        for sx in (-1, 1):
            cyl("dial", 0.3, 0.1, 12, "gold", PROPS, (sx * 0.83, 0.2, 1.06), (0, 90 * sx, 0), 0.03, bottom=False)
            cyl("dialIn", 0.13, 0.06, 8, "cream", PROPS, (sx * 0.9, 0.2, 1.06), (0, 90 * sx, 0), bottom=False)
        # The drawer, shut.
        box("drawer", (1.36, 1.1, 0.28), (0, -0.2, 0.3), "gold", DRAWER, 0.03)
        box("drawerIn", (1.2, 0.92, 0.02), (0, -0.2, 0.445), "ink", DRAWER, no="b")
        box("pull", (0.5, 0.1, 0.1), (0, -0.79, 0.3), "cream", DRAWER, 0.03)
        for i in range(3):
            x = -0.4 + i * 0.4
            box("bill", (0.32, 0.56, 0.1), (x, -0.04, 0.5), "green", DRAWER, no="b", rot=(0, 0, (i - 1) * 4))
            box("band", (0.34, 0.14, 0.12), (x, -0.04, 0.5), "cream", DRAWER, no="b", rot=(0, 0, (i - 1) * 4))
        for i in range(4):
            cyl("coin", 0.12, 0.1, 7, "gold", DRAWER, (-0.44 + i * 0.29, -0.52, 0.5), bottom=False)


def tv(loc, rot, scale=1.0):
    """The little TV. Its picture is a flat part the game draws on."""
    with Group(loc, rot, scale):
        plate("tvBox", round_rect(1.9, 1.5, 0.32, seg=3), 0.95, "orange", PROPS, (0, 0.12, 1.02), bevel=0.09)
        plate("tvFrame", round_rect(1.74, 1.34, 0.26, seg=3), 0.2, "cream", PROPS, (0, -0.4, 1.02), bevel=0.05, back=False)
        plate("tvGlass", round_rect(1.24, 1.06, 0.18, seg=3), 0.06, "ink", PROPS, (-0.19, -0.5, 1.02), back=False)
        for i, c in enumerate(("red", "gold")):
            cyl("knob", 0.13, 0.16, 8, c, PROPS, (0.64, -0.54, 1.3 - i * 0.36), (90, 0, 0), 0.03, bottom=False)
        for i in range(3):
            box("slot", (0.28, 0.03, 0.05), (0.64, -0.51, 0.72 - i * 0.11), "ink", PROPS, no="k")
        for sx in (-1, 1):
            cyl("leg", 0.075, 0.34, 6, "gold", PROPS, (sx * 0.6, 0.05, 0.16), (0, -14 * sx, 0), bottom=False)
            tube("aerial", [(0.06 * sx, 0.12, 1.76), (0.64 * sx, 0.12, 2.5)], 0.035, 5, "gold", PROPS)
            ball("tip", 0.1, 7, 5, "red", PROPS, (0.65 * sx, 0.12, 2.52))
        cyl("aerialFoot", 0.22, 0.12, 9, "ink", PROPS, (0, 0.12, 1.8), bevel=0.04, bottom=False)


def ticket_machine(loc):
    with Group(loc):
        box("tmFoot", (1.4, 0.9, 0.12), (0, 0, 0.06), "velvetDark", PROPS, 0.03, no="b")
        box("tmBox", (1.26, 0.76, 0.48), (0, 0, 0.34), "gold", PROPS, 0.09, 2, no="b")
        box("tmSlot", (1.0, 0.18, 0.04), (0, -0.05, 0.585), "ink", PROPS, no="b")
        plate("tmStar", star(0.19), 0.05, "velvet", PROPS, (0, -0.39, 0.33), back=False)
        # The next ticket peeps out of the slot.
        plate("tmNext", [(-0.44, -0.12), (0.44, -0.12), (0.44, 0.1), (-0.44, 0.1)], 0.05, "butter", PROPS, (0, -0.05, 0.66), (-8, 0, 0))


def ticket_roll(loc, rot):
    with Group(loc, rot):
        box("rollFoot", (0.86, 0.66, 0.1), (0, 0, 0.05), "ink", PROPS, 0.03, no="b")
        for sx in (-1, 1):
            box("rollArm", (0.08, 0.2, 0.72), (sx * 0.34, 0, 0.42), "gold", PROPS, no="b")
            cyl("rollSide", 0.45, 0.02, 14, "cream", PROPS, (sx * 0.265, 0, 0.6), (0, 90 * sx, 0), bottom=False)
            cyl("rollIn", 0.27, 0.03, 12, "red", PROPS, (sx * 0.27, 0, 0.6), (0, 90 * sx, 0), bottom=False)
            cyl("rollHub", 0.12, 0.04, 8, "gold", PROPS, (sx * 0.28, 0, 0.6), (0, 90 * sx, 0), bottom=False)
        lathe("roll", [(0.42, -0.26), (0.42, 0.26)], 14, "red", PROPS, (0, 0, 0.6), (0, 90, 0))


def big_ticket(loc, rot, w=2.7, h=1.4):
    with Group(loc, rot):
        plate("ticket", ticket_shape(w, h, 0.2), 0.26, "gold", PROPS, bevel=0.05)
        for back in (False, True):
            with Group(rot=(0, 0, 180 if back else 0)):
                plate("ticketIn", ticket_shape(w * 0.87, h * 0.76, 0.14), 0.04, "butter", PROPS, (0, -0.13, 0), back=False)
                plate("ticketStar", star(0.36), 0.05, "velvet", PROPS, (-w * 0.27, -0.16, 0), back=False)
                for i in range(4):
                    box("tear", (0.05, 0.02, h * 0.1), (-w * 0.09, -0.155, -h * 0.27 + i * h * 0.18), "velvet", PROPS, no="k")
                words("admit", "ADMIT", 0.46, "velvet", PROPS, (w * 0.17, -0.165, 0.2), width=1.05)
                words("one", "ONE", 0.5, "velvet", PROPS, (w * 0.17, -0.165, -0.24), width=1.05)


def crown(w, h, rise=0.5, r=0.4, seg=3, k=0.0):
    """The marquee's outline in (x, z), its bottom at z = 0: a raised middle. `k` pulls it in."""
    hw, cw = w / 2 - k, w / 2 * 0.62 - k * 0.6
    top, high = h - k, h + rise - k
    r = max(0.08, r - k * 0.7)

    def arc(px, pz, a0):
        return [(px + r * math.cos(math.radians(a0 + 90 * i / seg)), pz + r * math.sin(math.radians(a0 + 90 * i / seg))) for i in range(seg + 1)]
    return ([(-hw, k), (hw, k)] + arc(hw - r, top - r, 0) + [(cw + 0.28, top)] + arc(cw - r, high - r, 0)
            + arc(-cw + r, high - r, 90) + [(-cw - 0.28, top)] + arc(-hw + r, top - r, 90))


def marquee_sign(cx, y, z0, w, h, body, props, face, bulb_pieces, step=0.62, thick=0.44):
    """A lit sign: a gold rim, a pale face the game writes on, bulbs all round, and stars on its painted back."""
    plate("signBack", crown(w, h), thick, "velvet", body, (cx, y, z0), bevel=0.06)
    f = y - thick / 2
    plate("signRim", crown(w, h, k=0.1), 0.1, "gold", props, (cx, f - 0.05, z0), bevel=0.04, back=False)
    plate("signFace", crown(w, h, k=0.36), 0.04, "face", face, (cx, f - 0.12, z0), back=False)
    for dx, r in ((0, 0.52), (-0.19 * w, 0.34), (0.19 * w, 0.34)):
        plate("signStar", star(r), 0.08, "gold", props, (cx + dx, y + thick / 2 + 0.03, z0 + h * 0.6), (0, 0, 180), back=False)
    line = [(x, 0, z) for x, z in crown(w, h, k=0.225)]
    bulbs("bulbs", [(cx + p.x, f - 0.1, z0 + p.z) for p in walk(line, step, True, True)], 0.125, bulb_pieces)


def column(x, y, z0, z1, props, r=0.2):
    lathe("column", [(r, z0), (r, z1)], 8, "cream", props, (x, y, 0))
    for z in (z0, z1 - 0.26):
        lathe("cap", [(r * 1.15, z), (r * 1.6, z + 0.07), (r * 1.6, z + 0.19), (r * 1.15, z + 0.26)], 8, "gold", props, (x, y, 0), smooth=30)


def build():
    shape = counter(8.0, FRONT, BACK, 0.7, BODY, PROPS)
    prism("body", shape(0), 0.3, 3.12, "velvet", BODY, caps="")
    ribs("ribs", outline_path(shape, BACK), 0.54, 2.86, BODY, "velvet")
    # Side counters: the workers stand between them.
    for sx in (-1, 1):
        x = sx * 3.45
        box("wing", (0.6, 2.2, 2.8), (x, 0.8, 1.7), "velvet", BODY, no="b")
        box("wingKick", (0.52, 2.12, 0.4), (x, 0.8, 0.2), "plum", PROPS, no="bt")
        box("wingTop", (0.98, 2.42, 0.4), (sx * 3.43, 0.76, 3.285), "marble", PROPS, 0.09, 2, no="b")
        for z in (0.46, 2.94):
            box("wingBand", (0.76, 2.3, 0.2), (x, 0.82, z), "gold", PROPS, 0.04)
        column(x, 0.05, TOP, 6.52, PROPS)
        column(x, 1.68, TOP, 6.52, PROPS)
    # The roof over the workers, the sign on its front edge.
    prism("roof", [(x, y + 0.92) for x, y in round_rect(7.9, 2.16, 0.16, 0.5, 3)], 6.53, 6.86, "velvet", BODY, 0.08, 1, both=True)
    ring("roofBand", [(x, y + 0.92) for x, y in round_rect(8.04, 2.3, 0.18, 0.52, 3)], [(x, y + 0.92) for x, y in round_rect(7.8, 2.06, 0.16, 0.5, 3)], 6.6, 6.76, "gold", PROPS, 0.2)
    marquee_sign(0, -0.08, 6.5, 8.0, 1.62, BODY, PROPS, FACE, BULBS)
    big_ticket((-2.95, -0.56, 8.5), (0, -14, 0))
    # A gold ticket on the counter's front.
    f = FRONT - 0.04
    plate("crest", ticket_shape(2.5, 1.15, 0.2), 0.16, "gold", PROPS, (0, f, 1.7), bevel=0.05, back=False)
    plate("crestIn", ticket_shape(2.2, 0.86, 0.13), 0.04, "butter", PROPS, (0, f - 0.09, 1.7), back=False)
    for x, r in ((0, 0.33), (-0.72, 0.18), (0.72, 0.18)):
        plate("crestStar", star(r), 0.05, "velvet", PROPS, (x, f - 0.12, 1.69), back=False)
    register((-2.6, -1.1, TOP), (0, 0, 46))
    ticket_machine((0.1, -1.3, TOP))
    ticket_roll((-0.9, -0.76, TOP), (0, 0, 24))
    tv((2.55, -1.05, TOP), (0, 0, -14), 0.94)
