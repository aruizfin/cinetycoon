"""Render the props: python render.py OUTDIR [--res 512] [--samples 48] [names...]
Then finish() gives each the plum outline that the key art's creatures have."""
import argparse
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit3d  # noqa: E402
import props  # noqa: E402
import props_more  # noqa: E402

ALL = {**props.PROPS, **props_more.MORE}

ap = argparse.ArgumentParser()
ap.add_argument("out")
ap.add_argument("names", nargs="*")
ap.add_argument("--res", type=int, default=512)
ap.add_argument("--samples", type=int, default=48)
a = ap.parse_args()
os.makedirs(a.out, exist_ok=True)
for name in a.names or list(ALL):
    make, view = ALL[name]
    t = time.time()
    kit3d.reset()
    kit3d._kernels.clear()
    make()
    kit3d.stage(res=a.res, samples=a.samples, **view)
    kit3d.shoot(os.path.join(a.out, name + ".png"))
    print(f"[prop] {name} {time.time() - t:.1f}s", flush=True)
