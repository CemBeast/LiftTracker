# Diet Phase — Design

Approved by Cem 2026-12-10, including the calls marked *(my call)*.

## Why

Cem cuts, bulks and maintains. Strength and photos only make sense against
the diet you were on: a flat e1RM on a cut is a win, on a bulk it isn't. The
app should know which phase every workout and photo belongs to without the
user doing bookkeeping — and without letting them rewrite history.

## Goals

- Set your current diet in one place: **Goals → Body**, a DIET panel.
- Four choices: **CUT · BULK · MAINT · NONE**.
- The app stamps the date itself. **No date editing, no ranges, no backdating**
  (Cem: "they shouldn't have that kind of freedom"; late switches just count
  from the day you tapped).
- Show how long you've been on it: `CUT · DAY 23`.
- Every switch goes through a confirmation, so a misclick can't ruin history.
- Use the phase on: the strength chart, Rep Records, Template comparison,
  and Photo Compare presets.

## Non-goals / anti-goals

- No per-workout diet tag; phase is derived from date only.
- No editing or deleting past switches. No calorie/macro tracking.
- No link between the diet and the body-weight goal (a goal below your
  weight doesn't imply a cut). Cem: yes for now — revisit later (see Future).
- No new hue. Rule 3: phase bands are greys + a text stamp.

## Approaches considered

1. **Current-diet picker, app stamps dates (chosen — Cem's idea).** Append-only
   list of switches. Simple, honest data, nothing to edit.
2. Editable timeline of dated ranges (the Dec 8 plan). Flexible, but lets
   users rewrite history and needs a range editor. Rejected by Cem.
3. Per-workout tag. Rejected earlier: tedious and inconsistent.

Late switch: strict, no backdate (Cem picked "no freedom" over a 7-day backdate).

## Data

- `enum Diet: String, Codable, CaseIterable { cut, bulk, maintain, none }` with
  `title` ("Cut"/"Bulk"/"Maint"/"None") and `stamp` ("CUT"/"BULK"/"MAINT").
- `struct DietSwitch: Codable, Equatable { diet: Diet; date: Date }`.
- `Goals.dietSwitches: [DietSwitch]` in `goals.json`, decoded with
  `decodeIfPresent`; a malformed list costs only itself (`try?`); unknown
  diet strings are dropped; sorted by date on decode.
- **Switch rules** (`Goals.switchDiet(to:now:)`):
  - Same diet as current → no-op.
  - Last switch was the **same calendar day** → replace it instead of adding
    (a confirmed mistake is still fixable that day). If the replacement equals
    the diet *before* that switch, the switch is removed (merges back, the
    streak continues). *(my call)*
  - Otherwise append `(diet, now)`.
  - NONE is a diet like the others (Cem): with no switches yet, every chip —
    NONE included — starts the timeline.
- **Phase of a date:** the latest switch on or before that day's start
  (calendar days, not instants). Only "before the first switch" means *no
  phase* (ALL only). NONE is a phase like any other.
- **Periods:** consecutive switches become `DietPeriod(diet, start, end?)`;
  `end` is the next switch's date (exclusive), `nil` for the current one.
- **Day count:** calendar days from the current switch's day to today, + 1
  (switch day = DAY 1).

## Body screen — DIET panel

At the top of Body Goals:

```
DIET
CUT · DAY 23                      SINCE NOV 17
[ CUT ] [ BULK ] [ MAINT ] [ NONE ]
```

- NONE current: `NONE · DAY 12` like any diet. Never set: `NOT SET` and a
  one-line hint.
- The chips are a `BPSegmented`-style row whose selection is the current diet;
  tapping another opens `bpConfirm`:
  - New switch: "Switch to BULK?" / "Your cut ends today after 23 days. Dates
    can't be changed later." / confirm "Switch".
  - Same-day replace: "Change today's switch to BULK?" / confirm "Change".
- The selection must not move until confirmed (Cancel leaves it as it was).

## Strength chart (LiftProgressChart)

- Behind the line, each diet period that overlaps the chart's
  x-domain is a full-height `RectangleMark` in a grey from new tokens
  (`BP.Phase`), stamped `CUT` / `BULK` / `MAINT` / `NONE` at its top-left in
  `BP.Font.micro`. The four diets differ in grey strength *and* stamp,
  so it works in greyscale.
- A phase picker `ALL | CUT | BULK | MAINT | NONE` under the chart, shown only once a diet
  has been set. It filters the **readout** (window best)
  to points in that phase and dims points outside it; the line stays whole.
  (Cem approved dimming)

## Rep Records

- `RepRecordsView` takes the sessions (not a built `RepRecords`) plus the
  timeline, and builds the table from the sessions in the chosen phase.
- `ALL | CUT | BULK | MAINT | NONE` picker at the top, shown only once a diet has been set. A phase with no sessions shows an empty state
  ("No sessions on a cut yet").

## Template comparison

- Same picker on `TemplateComparisonView`. It limits the session list to that
  phase; the default pair becomes the two newest in the phase; the picker
  sheet lists only that phase's sessions. Fewer than two → empty state
  ("Need two sessions of this template on a cut").
- A chosen pair outside the new phase is dropped back to the default.

## Photo Compare presets

A chip row under the pose picker. Each preset resolves to two photo entries
with the current pose; a preset that resolves to fewer than two distinct days
is hidden. "Start" = the first photo day inside the period with that pose,
"end" = the last one inside it (photos outside the period never count).
Offered, newest first *(my call on the exact set)*:

1. **THIS CUT** — current period's start → latest.
2. **LAST BULK** — the previous period's start → end.
3. **CUT END → BULK** — previous period's end → current period's latest
   (labels use the two diets).
4. For each diet not covered above, its most recent finished period:
   start → end (`LAST MAINT`).

Tapping a preset sets Compare's two entries (the hook Compare already has).

## Build order

1. Model: `Diet`, `DietSwitch`, `Goals.switchDiet`, timeline (phase of a date,
   periods, day count) + tests.
2. Body DIET panel with confirmation.
3. Chart bands + phase picker.
4. Rep Records + Template comparison filters.
5. Photo Compare presets + tests.

Built on branch `diet-phase`, all at once; Cem tests on his phone at the end.

## Future (Cem, 2026-12-10)

- Revisit linking the diet to the body-weight goal (e.g. goal below weight on a
  BULK). Edge-case testing for that link when it's built.

## Left to the builder

Exact grey values (as `BP.Phase` tokens), micro copy beyond the dialogs above,
chip-row layout on SE (wrap via `BPFlow` if needed).
