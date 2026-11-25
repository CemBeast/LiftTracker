# Weekly Sets per Muscle — design

2026-11-25. Also covers: the Advanced Metrics hub, and a placeholder Goals tile.

## Why

Cem wants to look at last week's training and try to match or beat it this week —
"kind of like hitting a goal." Last week alone can be a low bar (a bad week), so each
muscle also has a **goal**, and this week's number is graded against that goal.
It's live: mid-workout you can open it and see what's left.

## Goals

- A **Weekly Sets** screen: one row per muscle — `MUSCLE · LAST · CUR · GOAL`.
- **CUR is colored by progress toward GOAL**: red < ⅓, orange ⅓–⅔, yellow ⅔–<1, green ≥ 1.
- **Live**: CUR includes the workout in progress and updates as sets are logged.
- **User-ordered rows**: default head-to-toe; the user can drag to reorder; the order persists.
- **Advanced Metrics becomes a hub** of buttons to metric screens, built so adding,
  removing or reordering a metric is a one-place change.
- **Goals tile** (8th History tile) exists as a non-tappable placeholder.

## Non-goals (this round)

- The Goals screen itself, user-set goals, and the goal algorithm (see "Later").
- Final shades/opacity of the four progress colors — Cem will tune them later.
- Browsing older weeks; a "to go" column (Cem: too much space).
- Neglected Muscles — listed on the hub as SOON, not built.
- A shortcut into Weekly Sets from the active workout screen (History tab is already
  reachable mid-session).

## Anti-goals

- Progress colors leaking onto borders, buttons, headers or icons — they color the CUR figure only.
- Rows jumping around as numbers change.
- A new metric screen needing edits scattered across several files.

## Approaches considered (hub)

- **A. One enum drives the hub — picked.** Each metric is a case with title, one-line
  subtitle, glyph and availability; the hub is a column of `.bpPanel()` buttons from
  `allCases`. Unbuilt cases render dimmed with `SOON` and no action, so the hub doubles as the to-do list.
- B. Grid of `HistoryTile`s inside the hub — matches History, but big empty tiles for 1–2
  metrics and drags in the tile-height machinery for no gain.
- C. No hub; tile opens Weekly Sets directly — least work, but contradicts the "buttons
  to other views" Cem described and gets rewired later.

## Decided

### Counting
- Reuse `setsByMuscle` (`Models/MuscleLoad.swift`): full-credit muscle = 1 per set, secondary = ½.
  Show values with `setCountText` (halves as `½`).
- Weeks are **Sunday–Saturday, always** (Cem's earlier explicit choice), regardless of the
  locale's `firstWeekday`. A workout belongs to the week containing its `date`.
- **LAST** = previous Sun–Sat week of finished workouts. **CUR** = this week, over
  `vm.trainedSessions` (finished + active), so the in-progress session counts live.
- Every logged set counts (no warm-up flag exists — known caveat).

### Goal
- **Every muscle's goal is 5** for now, so Cem can test the colors. It comes from one
  function (e.g. `weeklySetGoal(for:) -> Double`) so the Goals feature replaces it in one place.
- Goal 0 (not possible yet, but the code must handle it) → CUR is uncolored.

### Progress bands
`ratio = cur / goal`: `[0, ⅓)` red · `[⅓, ⅔)` orange · `[⅔, 1)` yellow · `[1, ∞)` green.
Lower bounds inclusive. Pure function, unit-tested at the boundaries.

### Colors (theme rule change)
- Four new tokens in `BP.Color` (names are the builder's; e.g. `goalLow/goalMid/goalNear/goalMet`).
  They are **separate tokens** from `danger`, `live` and `recovery*` even if a starting
  literal is similar — so tuning one never moves another. Starting literals: builder's call;
  make green visibly different from `live`.
- Update CLAUDE.md rule 3: goal-progress colors are a third data-only hue family, used only
  to tint the CUR figure on Weekly Sets (and future goal readouts), never interactive or
  structural, never used as `danger`/`accent`.
- Greyscale-safe: CUR and GOAL are both printed, so the color is never the only signal.
- Highlight form: tint the CUR number's text. Cem will revisit "lighting and opacity" later.

### Rows and order
- All 17 `MuscleGroup`s are always listed (zeros included).
- Default head-to-toe order: Traps, Front Delts, Side Delts, Rear Delts, Chest, Back (lats),
  Biceps, Triceps, Forearms, Core, Lower Back, Glutes, Abductors, Adductors, Quads,
  Hamstrings, Calves. (Builder's call on exact sequence; this one is fine.)
- Reorder with the shared `BPReorder` engine (one-column), behind an EDIT/DONE toggle in the
  header, like the History grid. Rows are plain (no actions) so nothing fights the drag.
- Order lives on the view model (`private(set)`, mutated by a `moveWeeklySetsMuscle(from:to:)`-style
  method), persisted to its own JSON file, and **reconciled against `MuscleGroup.allCases` on
  load** — same pattern as `reconciledTiles` — so a muscle added later appears instead of vanishing.

### Screen
```
WEEKLY SETS              NOV 22 – NOV 28     EDIT
MUSCLE          LAST    CUR   GOAL
TRAPS              4     [2]     5
CHEST             12     [7]     5
...
```
- Built from existing pieces: `BPHeader`-style header, `.bpPanel()`, `.bpLabel()` column heads,
  `BP.Font.readout` numbers, right-aligned monospaced columns.
- Fits SE → Pro Max: names `lineLimit(1)` + `minimumScaleFactor`; at accessibility Dynamic Type
  sizes use a stacked layout per row (name line, then LAST/CUR/GOAL), like `RepRecordsView`.

### Advanced Metrics hub
- New enum (e.g. `AdvancedMetric: CaseIterable`) with `weeklySets` and `neglectedMuscles`;
  per case: title, subtitle, SF Symbol, `isAvailable`. The destination view is a single `switch`.
- Hub screen: header + column of panel buttons; unavailable cases dimmed with a `SOON` label, no action.
- The History Advanced Metrics tile becomes tappable and pushes the hub through the existing
  History navigation path. Its micro lines list `AdvancedMetric.allCases` titles, so they
  stay in sync automatically.

### Goals tile
- Add `HistoryTileKind.goals`. Reconciliation appends it to existing users' saved order.
- Placeholder: no action (plain card, no corner marks), a glyph, and micro lines naming what's
  coming: BODY WEIGHT · LIFT GOALS · SETS / MUSCLE.
- 8 tiles = 4 full rows; `tileHeight(fitting:)` already handles row count, SE scrolls.

## Tests

Model-level (Swift Testing, like `MuscleLoadTests`):
- Sun–Sat bucketing: Saturday 23:59 vs Sunday 00:00; holds even when the locale is Monday-first.
- LAST vs CUR split; active workout counted in CUR; half-set credit carried through.
- Progress band boundaries: 0, just under/at ⅓, ⅔, 1, > 1; goal 0 → no band.
- Order reconciliation: nil → default; duplicates dropped; missing muscles appended.

UI: screenshots on BP-SE and iPhone 17 Pro Max, including edit mode and an accessibility type size.

## Later (recorded, not designed)

Goals screen: current and goal body weight; per-lift goals (sets, reps, weight or hold time);
per-muscle weekly set goals — manual or generic defaults first, then an algorithm keyed to the
user's training aim. Weekly Sets' GOAL column will read from it.

## Left to the builder

Type and file names; starting color literals; exact header copy and glyphs; how the hub
route is added to History's navigation enum.
