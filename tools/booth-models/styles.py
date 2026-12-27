"""The styles of the two booths (D-043): the same meshes in other colours.

A style is its own picture, painted from the same baked light with some
colours of the palette (kit.py) swapped, so it costs one image and no new
mesh. The painted body's, the bulbs' and the sign's colours are the game's
(src/shared/BoothModels.luau, STYLES).
"""

CHROME = {"gold": (206, 214, 228), "goldDark": (150, 158, 176)}
BRASS = {"gold": (218, 172, 74), "goldDark": (164, 118, 44)}
# Deep indigo with bright trims: a sign at night.
DARK = {
    "gold": (150, 86, 255), "goldDark": (104, 58, 190), "marble": (84, 72, 150), "plum": (28, 22, 52), "cream": (190, 150, 255), "white": (150, 138, 226),
    "face": (32, 24, 58), "butter": (46, 36, 88), "steel": (150, 152, 200), "ink": (18, 14, 34), "mint": (58, 206, 236), "mintDark": (36, 112, 190),
}

# style -> (the picture it is a version of, its colours)
STYLES = {
    # 1950s: mint and chrome, a coral register.
    "ticket_retro": ("A", {**CHROME, "velvet": (210, 58, 66), "velvetDark": (52, 60, 88), "plum": (44, 52, 80), "mint": (238, 104, 90), "mintDark": (176, 58, 56), "orange": (252, 204, 84), "butter": (255, 236, 200)}),
    # An old theatre's box office: brass, dark marble, wood.
    "ticket_glass": ("A", {**BRASS, "marble": (82, 62, 76), "cream": (226, 200, 156), "plum": (34, 20, 32), "velvet": (128, 24, 48), "mint": (50, 118, 98), "mintDark": (28, 78, 66), "orange": (158, 94, 52)}),
    # Purple and gold, all lights.
    "ticket_marquee": ("A", {"gold": (255, 200, 66), "velvet": (112, 48, 176), "velvetDark": (60, 26, 104), "plum": (36, 18, 66), "mint": (236, 62, 120), "mintDark": (164, 30, 82), "orange": (112, 60, 200)}),
    # A sign at night: indigo, a cyan register, a pink TV.
    "ticket_neon": ("A", {**DARK, "velvet": (255, 92, 190), "velvetDark": (70, 26, 92), "orange": (255, 84, 170), "red": (255, 84, 170), "green": (255, 226, 70)}),
    # Bubblegum pink, baby blue and lemon.
    "snack_candy": ("B", {"gold": (255, 226, 140), "goldDark": (240, 190, 90), "velvet": (222, 60, 134), "velvetDark": (190, 60, 120), "plum": (150, 70, 130), "red": (246, 112, 172), "mint": (142, 214, 250), "mintDark": (96, 170, 220), "marble": (255, 246, 250), "cream": (255, 226, 238), "orange": (255, 176, 104), "purple": (178, 140, 246)}),
    # A 50s diner: chrome, red machines on a turquoise bar.
    "snack_diner": ("B", {**CHROME, "velvet": (206, 38, 48), "velvetDark": (120, 22, 34), "plum": (40, 48, 70), "mint": (232, 72, 66), "mintDark": (170, 40, 44), "cream": (238, 246, 244), "purple": (48, 152, 160)}),
    # The same night: a pink popcorn machine, a cyan soda fountain.
    "snack_neon": ("B", {**DARK, "cream": (70, 60, 128), "velvet": (70, 230, 255), "velvetDark": (30, 60, 110), "red": (236, 62, 160), "orange": (255, 150, 70), "purple": (134, 92, 250)}),
}
