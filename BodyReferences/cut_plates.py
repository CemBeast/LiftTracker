"""Cut the muscle-map plates out of the anatomy reference.

Run from the repo root:

    python3 BodyReferences/cut_plates.py

Writes `WorkoutTracker/Assets.xcassets/Body<Chart><View>.imageset/`. Needs
`numpy`, `scipy`, `pillow`.
"""

import json
import os

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "Muscle Anatomy Male and Female.JPG")
ASSETS = os.path.join(HERE, "..", "WorkoutTracker", "Assets.xcassets")

# Upsample before knocking out the ground. The reference is 720x360, so each
# figure is ~160px wide; thresholding at that size leaves stair-stepped edges
# that show at Pro Max scale. Lanczos first, then the alpha comes out smooth.
SCALE = 4

# The figures' outer line is ~#B9B9B9 on a white ground. Ground is any light
# pixel connected to the border, so the light lines *inside* the body (the
# separators between muscles) are kept.
GROUND = 225
LINE_GREY = 185.0

# Horizontal extent of each figure in the source, and the shared vertical band.
# Every plate is the same size so front and back line up side by side.
PLATES = {
    "BodyMaleFront": (25, 181),
    "BodyMaleBack": (193, 348),
}
HALF_WIDTH = 82
TOP, BOTTOM = 20, 340


def knock_out_ground(src):
    up = src.resize((src.width * SCALE, src.height * SCALE), Image.LANCZOS)
    lum = np.asarray(up).astype(float)

    labels, _ = ndimage.label(lum > GROUND)
    edges = np.concatenate([labels[0], labels[-1], labels[:, 0], labels[:, -1]])
    outside = np.isin(labels, list(set(np.unique(edges)) - {0}))

    # The anti-aliased rim: un-mix it from white so it blends into the navy
    # instead of leaving a pale halo.
    rim = ndimage.binary_dilation(outside, iterations=SCALE) & ~outside & (lum > LINE_GREY)
    grey = lum.copy()
    alpha = np.ones_like(lum)
    alpha[outside] = 0
    alpha[rim] = (255 - lum[rim]) / (255 - LINE_GREY)
    grey[rim] = LINE_GREY

    rgba = np.dstack([grey, grey, grey, alpha * 255]).clip(0, 255).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def main():
    cut = knock_out_ground(Image.open(SRC).convert("L"))

    for name, (x0, x1) in PLATES.items():
        cx = (x0 + x1) // 2
        box = tuple(v * SCALE for v in (cx - HALF_WIDTH, TOP, cx + HALF_WIDTH, BOTTOM))

        folder = os.path.join(ASSETS, f"{name}.imageset")
        os.makedirs(folder, exist_ok=True)
        cut.crop(box).save(os.path.join(folder, f"{name}.png"), optimize=True)
        with open(os.path.join(folder, "Contents.json"), "w") as f:
            json.dump({"images": [{"filename": f"{name}.png", "idiom": "universal"}],
                       "info": {"author": "xcode", "version": 1}}, f, indent=2)
        print("wrote", name)


if __name__ == "__main__":
    main()
