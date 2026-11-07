# Body references

Source art for the muscle map (`WorkoutTracker/Design/MuscleMap.swift`).

`Muscle Anatomy Male and Female.JPG` — front and back of a male (left half) and
a female (right half). Muscles are flat dark grey (~#404040) separated by
light-grey lines (~#BBB) on a white ground.

`cut_plates.py` cuts each figure out with the ground knocked out, upsampled 4×,
into `Assets.xcassets/Body<Chart><View>.imageset`. Re-run it from the repo root
after changing the source or the crop:

```
python3 BodyReferences/cut_plates.py
```

Only the male plates are cut so far. The female figures sit at roughly
x 409–545 (front) and 557–694 (back); add them to `PLATES` and a case to
`BodyChart` when the toggle lands.

## Muscle regions

`segment.py` splits each plate into numbered regions — one per drawn muscle —
and `muscle_regions.json` says which `MuscleGroup`(s) each number belongs to
(`[]` = not a trained muscle: head, hands, feet, knees). To check or change an
assignment, render the review sheet, which colours each region by its first
group:

```
python3 BodyReferences/segment.py sheet /tmp/regions.png
```

After editing the JSON, regenerate the app's masks — one template image per
plate and group in `Assets.xcassets/MuscleMasks`, plus the generated
`Design/MuscleMasks.swift` listing which groups each plate has:

```
python3 BodyReferences/segment.py masks
```
