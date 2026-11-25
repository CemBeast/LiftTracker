# Total Volume screen — design

*2026-11-24 · small change*

## Why

History should show data you can look back on and act on. The Total Volume tile
shows a number but goes nowhere. Tapping it should answer **"what am I training
the most?"**. This screen is also the "favorite lifts" idea; there is no separate
section under Split Mix.

## What it is

The Total Volume tile pushes a new screen: every movement you've logged, ranked,
with a `SETS | REPS | LB | TIME` toggle.

```
TOTAL VOLUME                         ‹
42 sessions · 1,180 sets
┌──────────────────────────────────┐
│ [ SETS ]  REPS    LB     TIME    │
└──────────────────────────────────┘
┌──────────────────────────────────┐
│ 01 TRICEP PUSHDOWN      96    8% │
│    ████████████████████          │
│ 02 BENCH PRESS          88    7% │
│    ██████████████████            │
│ 03 PULL-UP  +WT         71    6% │
│ …                                │
└──────────────────────────────────┘
```

- **Grouped by movement** (Cem's call). Flat, incline and close-grip bench are one
  "Bench Press" row. Tapping a row opens the same drill-down By Exercise uses
  (version list, or sessions when there is only one version).
- **Opens on SETS** each visit (my call: Cem said sets is the useful view). The
  toggle is plain `@State` and is not saved.
- **Row:** rank (`01`), name, value, % of total, and a bar under it. The bar is
  `BP.Color.accent`, not a trace hue, because exercises are not splits. Its length
  is relative to the #1 row, so the leader fills the width (my call: shares of
  1,000+ sets are all small, and full-scale bars would all look the same).
- **Ties** are broken by name, so the order doesn't reshuffle between launches.
- **Header subtitle:** `N sessions · ` + the mode's total (`1,180 sets`, `9,420 reps`,
  `212k lb`, `1h 42m`).
- **A mode with nothing in it is hidden** (my call). Most people never log a hold, so
  TIME only appears once a timed set exists. Likewise LB if nothing weighted exists.
- **Empty state:** same pattern as Split Mix ("No Data Yet").

## The four modes

Every row is an exercise you've logged, and each tab lists only the exercises
that have something to count in it. There are no zero rows and no footnotes
(Cem's call). What's missing is obvious from what the tab counts.

| Mode | Counts |
|------|--------|
| SETS | every set |
| REPS | reps from weighted and bodyweight sets, **including assisted** |
| LB   | weight × reps, plus belt `added × reps` on bodyweight sets |
| TIME | seconds of timed sets (holds), **weight ignored** |

- **Assisted sets count as 0 lb, everywhere in the app** (Cem's call, 2026-11-24).
  An assisted set is a bodyweight set: its sets and reps count, its negative load
  never reaches any lb total. This changes the shared `volume` math in
  `Models.swift`, so Recent, Workout Detail, the calendar and this screen all agree.
  It replaces the earlier rule that assisted load subtracts. The −60 is still
  stored and still shown on the set row, so no data is lost.
- A bodyweight movement that ranks in LB gets a `+WT` tag, so it's clear the number
  is the belt, not your body.
- TIME totals read `4:30` under an hour and `1h 12m` above it.
- **One total everywhere:** each mode's % is a share of the sum of its ranked rows,
  and the History tile's lb number is that same LB sum.

## Approaches

- **Chosen:** add `setCount` and `volume` to `LoggedExercise` (summed over its
  variants' sessions), and rank `vm.workouts.loggedExercises`. This reuses the
  exact grouping By Exercise uses, and rows can push its existing screens.
- **Rejected:** a separate tally for this screen. It would duplicate the "what is
  one movement" logic, and the two screens could drift apart (88 bench sets here,
  86 there).
- **Rejected:** a second "top lifts" list under Split Mix. It would be the same
  list twice.

## Pieces

- `Models/Models.swift`: clamp assisted (`added < 0`) to 0 in `volume`, and add
  `LoggedExercise.setCount`, `.reps`, `.volume`, `.seconds`, `.isBodyweight` (for the
  `+WT` tag). Update the `volume` doc comment, plus any test that expects negative volume.
- `Views/TotalVolumeView.swift`: new screen using `BPHeader`, `BPSegmented`,
  `ExerciseIndexPanel`, `.bpPanel()`, and `BP` tokens only.
- Share the By Exercise row destination (version list vs. sessions) so both screens
  push the same thing.
- `WorkoutHistoryView`: `Route.totalVolume`, tile gets `action`, tile number uses
  the ranked sum.
- Check on iPhone SE and 17 Pro Max: long names wrap or scale, and numbers never
  clip.

## Not in this change

- Time windows (last 30 days, etc.). All time only for now.
- Weekly sets per muscle (Sun–Sat, picked from the calendar). Parked for later.
- Bodyweight-aware volume (profile weight × leverage). Separate feature.
