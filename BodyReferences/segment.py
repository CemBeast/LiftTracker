"""Split the muscle-map plates into numbered regions, one per drawn muscle.

Run from the repo root:

    python3 BodyReferences/segment.py sheet OUT.png   # numbered review sheet
    python3 BodyReferences/segment.py masks           # app masks + MuscleMasks.swift

Each muscle in the reference is a flat dark-grey shape separated from its
neighbours by a light-grey line, so connected components find them without any
hand tracing. `muscle_regions.json` then says which `MuscleGroup`(s) each
numbered region belongs to.

Numbering is deterministic — same source, same numbers — so the JSON stays
valid across re-runs. Changing the thresholds below renumbers everything;
re-check the sheet against the JSON if you do.
"""

import json
import os
import shutil
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

from cut_plates import PLATES, SCALE, SRC, TOP, BOTTOM, HALF_WIDTH

HERE = os.path.dirname(os.path.abspath(__file__))
REGIONS = os.path.join(HERE, "muscle_regions.json")
MASKS = os.path.join(HERE, "..", "WorkoutTracker", "Assets.xcassets", "MuscleMasks")
SWIFT = os.path.join(HERE, "..", "WorkoutTracker", "Design", "MuscleMasks.swift")

# Seeds are pixels clearly inside a muscle. 130 merges a few neighbours whose
# separator line is faint (the left shin came out as one knee-to-ankle piece);
# 120 keeps them apart.
SEED = 120
# Seeds are then grown out to every pixel this dark, so a region covers its
# whole muscle up to the separator line rather than an eroded core.
FILL = 150
# Masks reach further than the review sheet's fill, into the soft edge of the
# separator line, and fade across it: fully opaque at EDGE_SOLID, gone at
# EDGE_CLEAR. A hard cut at FILL stair-steps once the plate is scaled down.
EDGE_SOLID = 110
EDGE_CLEAR = 175
# Specks smaller than this (in 4x pixels) are JPEG noise, not muscles.
MIN_AREA = 240
# Regions are numbered top to bottom in bands this tall, left to right within
# a band — reading order, so neighbouring numbers sit near each other.
BAND = 40


def plates():
    """Each plate as a greyscale array, cropped exactly as `cut_plates` does."""
    src = Image.open(SRC).convert("L")
    lum = np.asarray(src.resize((src.width * SCALE, src.height * SCALE), Image.LANCZOS)).astype(float)
    for name, (x0, x1) in PLATES.items():
        cx = (x0 + x1) // 2
        yield name, lum[TOP * SCALE:BOTTOM * SCALE, (cx - HALF_WIDTH) * SCALE:(cx + HALF_WIDTH) * SCALE]


def regions(lum):
    """Label image where 0 is not-a-muscle and 1...n are regions in reading order."""
    seeds, _ = ndimage.label(lum < SEED)
    sizes = np.bincount(seeds.ravel())
    small = sizes < MIN_AREA
    small[0] = True
    seeds[small[seeds]] = 0

    # Every muscle pixel takes the label of its nearest seed.
    _, (iy, ix) = ndimage.distance_transform_edt(seeds == 0, return_indices=True)
    grown = np.where(lum < FILL, seeds[iy, ix], 0)

    ids = [i for i in np.unique(seeds) if i]
    centres = ndimage.center_of_mass(np.ones_like(grown), grown, ids)
    ordered = sorted(zip(ids, centres), key=lambda t: (int(t[1][0] // BAND), t[1][1]))

    out = np.zeros_like(grown)
    for number, (i, _) in enumerate(ordered, 1):
        out[grown == i] = number
    return out


def widen(labels, lum, fill):
    """Grow numbered regions out to every pixel darker than `fill`. Growing the
    labels themselves (rather than re-running `regions`) keeps the numbering."""
    _, (iy, ix) = ndimage.distance_transform_edt(labels == 0, return_indices=True)
    return np.where(lum < fill, labels[iy, ix], 0)


def label_point(mask):
    """The point deepest inside a region — the centroid of a curved strip can
    fall outside it."""
    depth = ndimage.distance_transform_edt(mask)
    y, x = np.unravel_index(depth.argmax(), depth.shape)
    return x, y


# Review-sheet colours. These never ship — the sheet is a tool for assigning
# regions, so they only need to be told apart at a glance.
SHEET_COLOURS = {
    "chest": "#e05a5a", "frontDeltoids": "#f0a030", "sideDeltoids": "#f0d040",
    "rearDeltoids": "#b08a30", "biceps": "#40b0f0", "triceps": "#4060e0",
    "forearms": "#70d0d0", "lats": "#9060e0", "lowerBack": "#5a3a8a", "traps": "#d070d0",
    "core": "#60c060", "quads": "#e08060", "hamstrings": "#a04040",
    "glutes": "#e070a0", "adductors": "#a0e070", "abductors": "#60a080",
    "calves": "#8080c0",
}


def sheet(out_path):
    assignments = json.load(open(REGIONS)) if os.path.exists(REGIONS) else {}
    zoom = 2
    font = ImageFont.truetype("/System/Library/Fonts/Menlo.ttc", 24)
    title_font = ImageFont.truetype("/System/Library/Fonts/Menlo.ttc", 40)
    panels = []

    for name, lum in plates():
        labels = regions(lum)
        groups = assignments.get(name, {})
        rgb = np.dstack([lum] * 3).astype(np.uint8)
        for number in range(1, labels.max() + 1):
            names = groups.get(str(number), [])
            if names:
                hexes = SHEET_COLOURS[names[0]].lstrip("#")
                rgb[labels == number] = [int(hexes[k:k + 2], 16) for k in (0, 2, 4)]

        big = Image.fromarray(rgb).resize((rgb.shape[1] * zoom, rgb.shape[0] * zoom), Image.NEAREST)
        draw = ImageDraw.Draw(big)
        for number in range(1, labels.max() + 1):
            x, y = label_point(labels == number)
            draw.text((x * zoom, y * zoom), str(number), fill="white", font=font, anchor="mm",
                      stroke_width=4, stroke_fill="black")
        draw.text((20, 20), name.replace("BodyMale", "").upper(), fill="black", font=title_font)
        panels.append(big)
        print(name, labels.max(), "regions")

    legend_w = 520
    w = sum(p.width for p in panels) + legend_w
    h = max(p.height for p in panels)
    canvas = Image.new("RGB", (w, h), "white")
    x = 0
    for p in panels:
        canvas.paste(p, (x, 0))
        x += p.width
    draw = ImageDraw.Draw(canvas)
    y = 60
    for group, colour in SHEET_COLOURS.items():
        draw.rectangle((x + 30, y, x + 80, y + 40), fill=colour)
        draw.text((x + 100, y + 20), group, fill="black", font=title_font, anchor="lm")
        y += 64
    draw.rectangle((x + 30, y, x + 80, y + 40), fill="#404040")
    draw.text((x + 100, y + 20), "(none)", fill="black", font=title_font, anchor="lm")
    canvas.save(out_path)


def masks():
    """One template-image mask per (plate, group), plus the Swift table of
    which groups each plate has a mask for — so the app never asks for an
    image that doesn't exist (no back-view chest, no front-view lats)."""
    assignments = json.load(open(REGIONS))
    shutil.rmtree(MASKS, ignore_errors=True)
    os.makedirs(MASKS)
    write_json(os.path.join(MASKS, "Contents.json"), {"info": {"author": "xcode", "version": 1}})

    table = {}
    for plate, lum in plates():
        wide = widen(regions(lum), lum, EDGE_CLEAR)
        alpha = np.clip((EDGE_CLEAR - lum) / (EDGE_CLEAR - EDGE_SOLID), 0, 1)

        by_group = {}
        for number, groups in assignments[plate].items():
            for group in groups:
                by_group.setdefault(group, []).append(int(number))

        table[plate] = []
        for group, numbers_in_group in by_group.items():
            inside = np.isin(wide, numbers_in_group)
            a = np.where(inside, alpha, 0) * 255
            rgba = np.dstack([np.full_like(a, 255)] * 3 + [a]).astype(np.uint8)

            name = f"{plate}-{group}"
            folder = os.path.join(MASKS, f"{name}.imageset")
            os.makedirs(folder)
            Image.fromarray(rgba, "RGBA").save(os.path.join(folder, f"{name}.png"), optimize=True)
            write_json(os.path.join(folder, "Contents.json"), {
                "images": [{"filename": f"{name}.png", "idiom": "universal"}],
                "info": {"author": "xcode", "version": 1},
                "properties": {"template-rendering-intent": "template"},
            })
            table[plate].append(group)
        print(plate, len(table[plate]), "masks")

    swift_order = [g for g in SHEET_COLOURS]
    entries = "\n".join(
        f'        "{plate}": [{", ".join("." + g for g in sorted(groups, key=swift_order.index))}],'
        for plate, groups in table.items())
    with open(SWIFT, "w") as f:
        f.write(f"""//
//  MuscleMasks.swift
//  WorkoutTracker
//
//  GENERATED — do not hand-edit. Run `python3 BodyReferences/segment.py masks`.
//
//  Which muscle groups have a mask on each plate, from
//  BodyReferences/muscle_regions.json. Masks are template images named
//  `<plate>-<group>` in Assets.xcassets/MuscleMasks.
//

enum MuscleMasks {{
    static let groups: [String: [MuscleGroup]] = [
{entries}
    ]
}}
""")


def write_json(path, value):
    with open(path, "w") as f:
        json.dump(value, f, indent=2)


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "sheet":
        sheet(sys.argv[2])
    elif len(sys.argv) == 2 and sys.argv[1] == "masks":
        masks()
    else:
        sys.exit(__doc__)
