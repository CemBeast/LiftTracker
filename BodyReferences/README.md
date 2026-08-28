# Body references

Source art and the tracer that turns it into the avatar's silhouette.

`WorkoutTracker/Design/BodyOutline.swift` is **generated from these files** — do
not hand-edit it. Regenerate from the repo root:

```
python3 BodyReferences/emit.py
```

Needs `numpy`, `scipy`, `pillow`.

## How it works

`trace.py` extracts the body silhouette from the image (alpha mask where there
is one, otherwise non-white; morphological opening strips the watermark strokes
and label text; largest connected component), walks the outline with a Moore
boundary trace, and cuts the crown→crotch half into four anatomical segments:

```
crown -> fingertip -> armpit -> toe -> crotch
```

Each segment is resampled to a fixed number of points.

`emit.py` then builds **both** endpoints from that one trace:

- **`chassis`** — the traced half with its torso re-profiled onto a real waist.
  The reference is flat-sided from armpit to crotch (33-38 units the whole way),
  and a body with no waist can never read as trained.
- **`developed`** — the chassis with an anatomical growth profile applied, keyed
  on *height* rather than point index so each landmark gets the gain belonging
  to the anatomy actually at that height.

`Jacked.png` is no longer used. Morphing between two photographs meant the
figure changed skeleton as it grew (crotch at 61% of body height in one, 58% in
the other) and the resampler matched a foot against a shin, so ankles grew +177%
— faster than any muscle. One source removes that class of bug by construction.

## Knobs

| Where | What |
|---|---|
| `emit.py` · `TORSO_UNTRAINED` | Target torso half-width by height. This is what gives the chassis a waist at all. |
| `emit.py` · `GAIN_*` | Developed-end multipliers by height. `GAIN_TORSO`'s waist entry is load-bearing: holding it near 1.0 while the lat flares *is* the V-taper. Real hypertrophy moves a limb girth 10-25%; past ~30% the figure reads as swollen. |
| `emit.py` · `ARM_THICK` / `ARM_TAPER` | Arm girth and how far down the arm the outward shift carries. The shift itself is **solved**, not tuned — see below. |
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
- **The arm-to-torso gap is ~4 units wide.** Any lat growth overruns it and the
  silhouette self-intersects, which reads as the arm melting into the body. So
  `emit.py` solves for the smallest outward arm shift that preserves the traced
  gap, then solves the delt gain to land just proud of the arm below it. Tuning
  either by hand only trades a merged armpit for a notch at the shoulder.
- **`legs` used to own the abdomen.** The axis map was index blocks, and four
  points at y 194-235 — above the crotch at y 245 — were tagged `legs`, so
  squats widened your waist. It is keyed on anatomy now.
- **Chest never reaches the silhouette.** In a front view the torso between the
  armpits is behind the arms, so `physique.chest` drives the definition layer
  only. That is anatomically right, not a bug.

## Swapping in new references

Drop in a replacement, point `emit.py` at it, re-run. It needs to be front-on,
full body, feet included, arms relaxed at the sides; the tracer assumes a
roughly symmetric standing pose. Only the *shape* comes from the image — the
untrained/developed range is `emit.py`'s job — so a lean, clearly-lit reference
beats a soft one.
