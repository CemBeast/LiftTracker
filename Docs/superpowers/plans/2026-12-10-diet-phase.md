# Diet Phase Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** A current-diet picker on Goals → Body whose append-only, app-dated switches give every workout and photo a phase, used by the strength chart, Rep Records, Template comparison and Photo Compare presets.

**Architecture:** `DietSwitch`es live in `goals.json` (`Goals.dietSwitches`). A value type `DietTimeline` answers "which diet on this day", periods, and the day count. Views receive the timeline from `vm.goals.dietTimeline` and filter with `Diet?` (`nil` = ALL).

**Tech Stack:** SwiftUI, Swift Charts, Swift Testing.

**Spec:** `Docs/superpowers/specs/2026-12-10-diet-phase-design.md`

## Global Constraints

- BP tokens only; new greys go in `BP.Phase` in `Theme.swift`. No new hue.
- Must fit iPhone SE (3rd gen) through 17 Pro Max.
- Phase of a date compares calendar days (`startOfDay`), never instants.
- NONE is a diet like the others; only "before the first switch" is unphased.
- Filters appear only once a diet has been set (`!timeline.isEmpty`).
- Every diet change goes through `bpConfirm`; no date editing anywhere.
- Don't hand-edit `project.pbxproj` to add files.

## Review Focus

1. Two switches on the same day (replace) and replace-back-to-previous (merge) — streak and periods stay right.
2. A workout at 23:30 vs a switch at 08:00 the same day — same-day workouts belong to the new diet.
3. Filter set to a diet with 0 or 1 sessions — empty states, no crash, chart dims everything.
4. Template comparison with a stale chosen pair after changing the filter — falls back to the phase's default pair.
5. Presets when the current period has photos of one pose but not another — only resolvable presets show.

---

### Task 1: Model, Goals, view model

**Files:** Create `WorkoutTracker/Models/DietPhase.swift`, `WorkoutTrackerTests/DietPhaseTests.swift`. Modify `WorkoutTracker/Models/Goals.swift`, `WorkoutTracker/ViewModels/WorkoutViewModel.swift`.

**Produces:**
- `enum Diet: String, Codable, CaseIterable, Identifiable { cut, bulk, maintain, none }`, `title` (Cut/Bulk/Maint/None), `stamp` (CUT/BULK/MAINT/NONE).
- `struct DietSwitch: Codable, Equatable { var diet: Diet; var date: Date }`
- `struct DietPeriod: Equatable, Identifiable { diet; start: Date (startOfDay); end: Date? (next switch's startOfDay, exclusive) }`, `func contains(_ date: Date, calendar:) -> Bool`.
- `struct DietTimeline: Equatable { init(_ switches: [DietSwitch]) (sorts); switches; isEmpty; current: DietSwitch?; func diet(on: Date, calendar:) -> Diet?; func periods(calendar:) -> [DietPeriod]; func dayCount(now:calendar:) -> Int?; func matches(_ date: Date, _ filter: Diet?, calendar:) -> Bool }` (`nil` filter matches everything; a diet filter never matches unphased dates).
- `enum DietChange: Equatable { case unchanged, start, switchFrom(Diet, days: Int), replaceToday }`
- `Goals.dietSwitches` (private(set)), `Goals.dietTimeline`, `Goals.dietChange(to:now:calendar:) -> DietChange`, `mutating Goals.switchDiet(to:now:calendar:)`.
- `WorkoutViewModel.switchDiet(to: Diet)` (saves goals.json).

Steps:
- [ ] Write tests (fixed LA calendar like `PhotoCalendarTests`):
  `switchAppends`, `sameDietIsNoOp`, `sameDayReplaces`, `sameDayReplaceBackMerges` (cut Mon, bulk Fri, maint Fri→cut-only list... i.e. replace equal to previous removes the switch),
  `firstSwitchCanBeNone`, `dietOnDateUsesCalendarDays` (switch 20:00, workout 08:00 same day → new diet),
  `beforeFirstSwitchIsNil`, `periodsChainEnds`, `dayCountStartsAtOne`, `matchesAllAndFilters`,
  `dietChangeCopyCases`, `decodesOldGoalsWithoutDiet`, `decodeDropsUnknownDiet`.
- [ ] Run `xcodebuild test -only-testing:WorkoutTrackerTests/DietPhaseTests` → compile FAIL.
- [ ] Implement; Goals decodes `dietSwitches` via `try?` + per-element unknown-drop (decode `[[String:…]]`-tolerant: a private `LossyDietSwitch` wrapper with optional diet).
- [ ] Run tests → PASS. Commit `feat: diet timeline model`.

### Task 2: Body DIET panel

**Files:** Modify `WorkoutTracker/Views/BodyGoalsView.swift`.
**Consumes:** Task 1.

- [ ] Add a `dietPanel` above the table: heading `DIET`; line `CUT · DAY 23` (accent) + `SINCE NOV 17` (tertiary), or `NOT SET` + hint "Pick what you're eating for. It's dated today and can't be changed later."; a `BPSegmented<Diet?>` of the four diets whose binding's setter never writes — it stores `pending` and opens `bpConfirm`.
- [ ] Dialog copy from `DietChange`: `.start` → "Start a BULK?" / "Counted from today. Dates can't be changed later." / "Start"; `.switchFrom(d, n)` → "Switch to BULK?" / "Your cut ends today after N days. Dates can't be changed later." / "Switch"; `.replaceToday` → "Change today's switch to BULK?" / confirm "Change". Capture the diet in the action (BPConfirm note).
- [ ] Build. Commit `feat: diet picker on Body goals`.

### Task 3: Chart bands + diet filter

**Files:** Modify `WorkoutTracker/Design/Theme.swift`, `WorkoutTracker/Views/LiftProgressChart.swift`, `WorkoutTracker/Views/ExerciseSessionsView.swift`.

- [ ] `BP.Phase.fill(_ diet: Diet) -> Color` — greys from `textSecondary` at distinct opacities (e.g. cut 0.10, bulk 0.18, maint 0.06, none 0.03) and `BP.Phase.stamp` text color.
- [ ] `LiftProgressChart(modes:selected:diets:onSelect:)` (`diets` default empty). Behind everything: a `RectangleMark(xStart:xEnd:)` per period clipped to the chart's x-domain (open end → domain end), fill `BP.Phase.fill`, `.annotation(position: .overlay, alignment: .topLeading)` stamp in `BP.Font.micro`.
- [ ] `@State filter: Diet?`; `BPSegmented` ALL + diets under the chart when `!diets.isEmpty`. Readout uses `visible` ∩ `diets.matches`; points outside the filter draw at reduced opacity.
- [ ] `ExerciseSessionsView` passes `vm.goals.dietTimeline`.
- [ ] Build. Commit `feat: diet bands and filter on the strength chart`.

### Task 4: Rep Records + Template comparison filters

**Files:** Modify `RepRecordsView.swift`, `ExerciseSessionsView.swift`, `TemplateComparisonView.swift`, `TemplateHistoryView.swift` (if it builds the link). Test: `WorkoutTrackerTests/DietPhaseTests.swift`.

- [ ] `extension Collection<LoggedSession> { func inDiet(_: Diet?, _ timeline: DietTimeline, calendar:) -> [LoggedSession] }` and same on `Workout` — test `filtersSessionsByDiet`. RED → GREEN.
- [ ] `RepRecordsView(title:sessions:diets:)` builds `RepRecords(sessions: sessions.inDiet(filter, diets))`; picker on top when `!diets.isEmpty`; `BPEmptyState` "No sessions on a cut yet" when nil. Subtitle survives.
- [ ] `TemplateComparisonView`: `@State filter: Diet?`; `sessions` filtered; chosen pair not in filtered list → default; empty state "Need two sessions of this template on a cut"; picker above content when `!diets.isEmpty`; sheet lists filtered sessions.
- [ ] Build, run DietPhaseTests + TemplateComparisonTests + RepRecordsTests. Commit `feat: filter rep records and template comparison by diet`.

### Task 5: Photo Compare presets

**Files:** Modify `WorkoutTracker/Models/PhotoCalendar.swift` (or DietPhase.swift), `WorkoutTracker/Views/PhotoCompareView.swift`. Test: `DietPhaseTests`.

**Produces:** `struct ComparePreset: Identifiable, Equatable { title: String; first: UUID; second: UUID; id: String { title } }`; `extension Collection<MeasurementEntry> { func comparePresets(_ pose: PhotoPose, timeline: DietTimeline, calendar:) -> [ComparePreset] }`.

Rules (spec): start/end = first/last entry with the pose *inside* the period; hide presets whose two ids are equal or missing; order: THIS X (current start→latest), LAST Y (previous period start→end), `Y END → X` (previous end → current latest), then `LAST Z` for each remaining diet's latest finished period. Titles use `stamp`.

- [ ] Tests: `presetsForCutThenBulk`, `presetSkipsPeriodWithOnePhoto`, `presetIgnoresPhotosOutsidePeriod`, `noTimelineNoPresets`. RED → GREEN.
- [ ] PhotoCompareView: chip row (`BPFlow` of `.bp` buttons, active one = matches current pair) under the pose picker; tap sets `firstID`/`secondID`.
- [ ] Commit `feat: diet presets on photo compare`.

### Task 6: Verify

- [ ] Full `WorkoutTrackerTests` → TEST SUCCEEDED.
- [ ] Seed a container (workouts + goals.json switches + photos) and screenshot Body, chart, Rep Records, Template comparison, Photo Compare on BP-SE and iPhone 17 Pro Max; delete BP-SE after.
- [ ] Commit anything left; ledger; self-review.
