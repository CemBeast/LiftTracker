# Rep Records screen — design

*2026-11-24 · small change*

## Why

Progress needs a target. For any lift, the most useful number in the gym is
"what's the most I've done at this weight, and what did I do last time?" — it
turns history into something to beat today. This replaces the scrapped
"average reps per weight" idea: a best is a target, an average isn't.

First of three insights picked from the trainer brainstorm. Next in line:
**neglected muscles**, then **weekly sets per muscle**.

## What it is

On the per-variant sessions screen (By Exercise → lift → `ExerciseSessionsView`),
a button **above the progress chart** pushes a new screen listing every load
you've used on that lift with your best and last effort at it.

```
‹ BARBELL BENCH PRESS
  REP RECORDS · 5 weights
  ─────────────────────────────────
  WEIGHT     BEST    LAST    AGE
  225 lb        3       2    3W
  205 lb        6       6    1W
  185 lb        8       7    2MO
  175 lb        7       7    3MO    ← dimmed: beaten by 185 × 8
  135 lb       12      10    5MO
```

- **Button label:** `REP RECORDS` for weighted and bodyweight lifts,
  `HOLD RECORDS` for timed ones. Screen title is the lift's name.
- **Columns:** `WEIGHT` · `BEST` (record) · `LAST` (best set at that load in the
  most recent session that used it) · `AGE` (how long the record has stood).
  No calendar dates in the BEST/LAST columns — the user found stacked dates odd.
- **AGE format:** one unit, rounded to the nearest, always a short number:
  `TODAY` → `1D`–`6D` → `1W`–`4W` → `1MO`–`11MO` → `1Y`, `2Y`…
  (weeks from 7 days, months from 30, years when months would round to 12).

## What counts

Every performed set of the variant, grouped by its load:

| Lift kind  | Row key                                   | Best / last measured in |
|------------|-------------------------------------------|-------------------------|
| Weighted   | weight (`225 lb`)                         | reps                    |
| Bodyweight | `BW`, `+45 lb`, `−40 lb` (signed added)   | reps                    |
| Timed      | `BW`, `+25 lb` … (signed added; weighted dead hangs) | seconds, shown `m:ss` |

- Rows sorted **heaviest first** by signed load, so assistance ranks like the
  chart's: −40 above −60.
- Loads group only on exact equality — 135 and 137.5 are separate rows.
- Warm-ups count (they can't be told apart); they mostly end up dimmed.
- Blank / not-performed sets are ignored (`wasPerformed`).
- Mixed load styles on one variant (legacy data): the dominant style wins,
  as in `LiftProgress`.

## The trainer touch: dimmed rows

A row is **dimmed** when some heavier load has an equal or greater best —
you've done more with more, so it's no longer a real limit. Dimmed rows stay
visible (still history); bright rows are your actual limits. Same rule for
bodyweight and timed.

## Approaches

1. **Separate pushed screen from a button above the chart** — *picked* (user's
   call). Keeps the chart screen uncluttered.
2. Collapsible records panel inline above the chart — rejected: crowds the
   chart screen the user just finished tuning.
3. Records inside the active workout next to each set — deferred ("figure out
   active logging later").

Build shape (my call): mirror the progress chart — a pure model
`Models/RepRecords.swift` (`[LoggedSession]` → rows, with tests) and
`Views/RepRecordsView.swift`, pushed by a `NavigationLink` from
`ExerciseSessionsView`.

## Non-goals

- Tapping a row to open its session.
- Records during live logging.
- Hooking the Advanced Metrics tile up to anything. It stays a placeholder that
  lists the queued insights as text: NEGLECTED MUSCLES, WEEKLY SETS / MUSCLE.

## Left to the builder

- The AGE helper lives beside `bpDaysAgo` as a `Date` extension, with tests
  at each unit boundary.
- Ties on best: the earliest session that hit it is the record (that's when it
  was *set*).
- Must fit SE → Pro Max at large Dynamic Type: four short columns, scale not clip.
