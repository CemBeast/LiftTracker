# Body references

Source art and the tracer that turns it into the avatar's silhouette.

`WorkoutTracker/Design/BodyOutline.swift` is **generated from these files** — do
not hand-edit it. Regenerate from the repo root:

```
python3 BodyReferences/emit.py
```

Needs `numpy`, `scipy`, `pillow`.

## How it works

`trace.py` extracts the body silhouette from each image (alpha mask where there
is one, otherwise non-white; morphological opening strips the watermark strokes
and label text; largest connected component), walks the outline with a Moore
boundary trace, and cuts the crown→crotch half into four anatomical segments:

```
crown -> fingertip -> armpit -> toe -> crotch
```

Each segment is resampled to a fixed number of points. Because both images get
the same counts, the two point lists correspond index-for-index, and the figure
is a **morph between two real bodies** rather than a parametric guess at one.
`emit.py` tags each point with the `PhysiqueAxis` that moves it, so training one
muscle group moves only its part of the outline.

## Knobs

| Where | What |
|---|---|
| `emit.py` · `SCALE_UNTRAINED` / `SCALE_DEVELOPED` | Per-region magnitude. Shape comes from the trace; these only scale x about the centreline. The untrained reference is an écorché of a normal adult, not a soft body, so its shoulders/arms are pulled in and its midsection let out. The developed end is pushed past the reference. |
| `trace.py` · `SEG_N` | Points per segment. Raising the second entry is what fixed the mangled fist. |
| `trace.py` · `smooth_closed(frac=)` | Outline smoothing. Wide enough to round the untrained chart's separated fingers into a mitten. |
| `emit.py` · `REGION` | Which muscle group drives which point range. |

## Gotchas already handled — don't re-break these

- **`Jacked.png` has one leg clipped at the ankle.** Anything that assumes two
  feet on the ground finds a point on the foot instead of the crotch. The crotch
  is read off the mask (highest row with a gap straddling the centreline) and
  the tracer keeps whichever side actually reaches the ground.
- **`Untrained.jpeg` draws separated fingers**, which add so much contour length
  that the hand swamps any search for the armpit. The armpit also comes off the
  mask.
- **Chest never reaches the silhouette.** In a front view the torso between the
  armpits is behind the arms, so `physique.chest` drives the definition layer
  only. That is anatomically right, not a bug.

## Swapping in new references

Drop in replacements, point `emit.py` at them, re-run. Both need to be front-on,
full body, feet included, arms relaxed at the sides. The tracer assumes a
roughly symmetric standing pose.
