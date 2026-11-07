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
