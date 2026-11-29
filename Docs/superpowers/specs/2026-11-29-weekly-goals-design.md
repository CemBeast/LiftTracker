# Weekly Goals — design (small change)

## Intent
First working piece of the Goals tile. Let the user set their own weekly set
goal per muscle (and weekly cardio minutes), replacing the hard-coded stand-ins
`WeeklySetGoal` (5 for every muscle) and `WeeklyCardioGoal` (150 min). Weekly
Sets' GOAL column and the Cardio tile then read the user's numbers.

## Goals / non-goals
- Goal: Goals tile opens a Goals screen with four panels — BODY, LIFTS, WEEKLY,
  MEASUREMENTS. Only WEEKLY is live; the other three are placeholder panels.
- Goal: WEEKLY opens **Weekly Goals**, which looks identical to Weekly Sets but
  each row is just `MUSCLE | GOAL`, and GOAL is editable.
- Non-goal: algorithmic goals (Strength/Size/General), body/lift goals,
  measurements, photos — later steps.
- Anti-goal: a second look for the same table. It must read as the Weekly Sets
  screen with fewer columns.

## Approaches
- **A. Weekly goals first (picked).** Smallest step, immediately replaces
  existing stand-ins, establishes the goals file + screen.
- B. Measurements first — biggest step, changes nothing existing until done.
- C. Body first — tile looks done early, but the measurement log gets built twice.

## Decided with Cem
- Measurements live inside Goals (people measure over long spans, not daily).
- Each panel on the Goals screen is tappable into its own deeper screen.
- Weekly Goals = Weekly Sets layout, rows are muscle + editable goal.

## My calls (correct any)
- **Storage:** one `Goals` struct saved to `goals.json` via `JSONStore`, holding
  `weeklySets: [MuscleGroup: Double]` and `weeklyCardioMinutes: Double`. Later
  goal kinds (body, lifts) are added as fields on the same struct, decoded with
  `decodeIfPresent` so older files still load.
- **Defaults:** a muscle with no saved goal uses **10** sets/week (the common
  hypertrophy guideline; 5 was only there to test the colors). Cardio stays 150.
- **Access:** `WeeklySetGoal` / `WeeklyCardioGoal` go away; callers read
  `vm.weeklySetGoal(for:)` and `vm.weeklyCardioGoal`. Edits go through a view-model
  method that autosaves, per the architecture rule.
- **Row order (Cem, revised 2026-11-29):** both screens can be reordered and
  **share one order** (`weeklySetsOrder`) — moving a muscle on either moves it on
  both, with the same `BPReorder` + `BPEditToggle`. (First built with a separate
  `weeklyGoalsOrder` file; Cem found the two lists drifting apart.)
- **Editing:** the GOAL figure is a number-pad `TextField` (as in `SetRow`),
  editable whenever the screen isn't in reorder mode (fields disabled while
  rearranging so a hold doesn't fight a tap). Clearing a field or entering 0 means "no
  goal": CUR on Weekly Sets goes untinted (existing `GoalProgress` nil case).
  Rows in a plain `VStack` (no lazy container around fields), drag-down
  dismisses the keyboard, per the keyboard rules.
- **Cardio (Cem: fine):** one extra row under a `BPRule` at the bottom:
  `CARDIO | 150 min`. Not part of the muscle reorder — it's a different unit.
- **Tile face:** stays the target glyph for now, but becomes tappable (corner
  marks appear). Body-weight-vs-goal comes with the BODY step.
- **Shared look:** Weekly Sets' caption/number-column layout is pulled into a
  small shared piece so both screens line up identically (UI rule 7).

## Left to the builder
File split, naming of the view-model methods, exact placeholder copy on the
three inactive panels.
