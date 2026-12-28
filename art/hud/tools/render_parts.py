"""Render the stretchable parts: python render_parts.py OUTDIR [names...]"""
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit3d  # noqa: E402
import parts  # noqa: E402

kit3d.patches = False
out, names = sys.argv[1], sys.argv[2:]
os.makedirs(out, exist_ok=True)
for name in names or list(parts.PARTS):
    make, (w, h), tilt, _ = parts.PARTS[name]
    t = time.time()
    kit3d.reset()
    make()
    kit3d.flat_stage(w, h, 100, tilt, samples=40)
    kit3d.shoot(os.path.join(out, name + ".png"))
    print(f"[part] {name} {time.time() - t:.1f}s", flush=True)
