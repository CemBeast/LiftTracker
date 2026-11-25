# Weekly Sets per Muscle Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A live Weekly Sets screen (MUSCLE · LAST · CUR · GOAL, CUR tinted by progress) reached through an enum-driven Advanced Metrics hub, plus a placeholder Goals tile on History.

**Architecture:** Pure model code in `Models/WeeklySets.swift` (Sun–Sat week math, per-week `setsByMuscle`, goal-progress bands, row order reconciliation) is unit-tested. The view model owns the user's muscle order (persisted, reconciled). Views are assembled from existing `BP` components; the hub is a `CaseIterable` enum so adding a metric is one case plus one `switch` arm.

**Tech Stack:** SwiftUI, `@Observable`, Swift Testing, JSON persistence via `JSONStore`.

**Spec:** `Docs/superpowers/specs/2026-11-25-weekly-sets-design.md`

## Global Constraints

- Follow CLAUDE.md UI rules: `BP` tokens only, monospaced, no light mode, no fixed-width frames on text, fits SE → Pro Max.
- Never edit `project.pbxproj`; new files under `WorkoutTracker/` and `WorkoutTrackerTests/` are picked up automatically.
- Views never mutate the model directly — order changes go through a view-model method that saves.
- Weeks are **Sunday–Saturday regardless of locale**.
- Goal is **5 for every muscle**, from one function.
- Bands: `[0, ⅓)` low/red · `[⅓, ⅔)` mid/orange · `[⅔, 1)` near/yellow · `[1, ∞)` met/green; goal ≤ 0 → no band.
- Progress colors tint the CUR figure's text only.
- Work on branch `weekly-sets`. Build/test with `-derivedDataPath build/dd` (default DerivedData sometimes skips recompiling tests while Xcode is open).

Test command (used throughout):
```
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild test \
  -scheme WorkoutTracker -destination 'platform=iOS Simulator,name=iPhone 17' \
  -derivedDataPath build/dd -only-testing:WorkoutTrackerTests/WeeklySetsTests
```
Known pre-existing failure on main, ignore: `SplitSeniorityTests/pastTheFifthSplitEverythingSharesTheOverflowColour`.

## Review Focus

1. A Monday-first locale (e.g. `en_GB`) — a Sunday workout must still open a new week, not close the old one. → Task 1 test `sundayStartsTheWeekEvenInAMondayFirstLocale`.
2. A week straddling New Year (Sun Dec 27 2026 – Sat Jan 2 2027) — LAST/CUR must not break on `weekOfYear` wrap. → Task 1 test `weekStraddlingNewYearIsOneWeek`.
3. A DST week (US fall-back Sun Nov 1 2026) — previous-week interval must still be 7 calendar days, Sunday 00:00 to Sunday 00:00. → Task 1 test `previousWeekAcrossDSTStartsAtSundayMidnight`.
4. Half-set credit near a band edge (4½ of 5 = 0.9) must read near, not met. → Task 1 `bandEdges`.
5. A saved order file missing a muscle or holding a duplicate → full 17-row list, no duplicates. → Task 1 `orderReconciliation`.

---

### Task 1: Weekly sets model

**Files:**
- Create: `WorkoutTracker/Models/WeeklySets.swift`
- Test: `WorkoutTrackerTests/WeeklySetsTests.swift`

**Interfaces:**
- Produces:
  - `enum TrainingWeek { static func calendar(base: Calendar = .current) -> Calendar; static func interval(containing date: Date, calendar: Calendar) -> DateInterval; static func previous(_ week: DateInterval, calendar: Calendar) -> DateInterval }` — `calendar(base:)` copies `base` with `firstWeekday = 1`.
  - `extension Collection<Workout> { func setsByMuscle(in week: DateInterval) -> [MuscleGroup: Double] }` — filters by `week.contains(date)` but end-exclusive (a workout at exactly `week.end` belongs to the next week), then flattens entries into the existing `setsByMuscle`.
  - `enum WeeklySetGoal { static func goal(for muscle: MuscleGroup) -> Double }` — returns `5` (stand-in; doc comment says the Goals feature replaces this).
  - `enum GoalProgress: CaseIterable { case low, mid, near, met; init?(current: Double, goal: Double) }`
  - `extension MuscleGroup { static let headToToe: [MuscleGroup]; static func reconciledOrder(_ saved: [MuscleGroup]?) -> [MuscleGroup] }` — order: traps, frontDeltoids, sideDeltoids, rearDeltoids, chest, lats, biceps, triceps, forearms, core, lowerBack, glutes, abductors, adductors, quads, hamstrings, calves. Reconcile: nil → `headToToe`; else saved de-duplicated, then any missing muscles appended in `headToToe` order.

- [ ] **Step 1: Write the failing tests** in `WeeklySetsTests.swift` (struct `WeeklySetsTests`, fixtures like `MuscleLoadTests`: `Workout(date:entries:split: .push)` with bench-press entries). Build dates with a fixed `TimeZone(identifier: "America/New_York")` calendar.

```swift
@Test func bandEdges() {
    #expect(GoalProgress(current: 0, goal: 5) == .low)
    #expect(GoalProgress(current: 1.5, goal: 5) == .low)      // 0.30
    #expect(GoalProgress(current: 2, goal: 6) == .mid)        // exactly ⅓
    #expect(GoalProgress(current: 4, goal: 6) == .near)       // exactly ⅔
    #expect(GoalProgress(current: 4.5, goal: 5) == .near)     // 0.9
    #expect(GoalProgress(current: 5, goal: 5) == .met)
    #expect(GoalProgress(current: 9, goal: 5) == .met)
    #expect(GoalProgress(current: 3, goal: 0) == nil)
}

@Test func goalIsFiveForEveryMuscle() {
    #expect(MuscleGroup.allCases.allSatisfy { WeeklySetGoal.goal(for: $0) == 5 })
}

@Test func sundayStartsTheWeekEvenInAMondayFirstLocale() {
    // base calendar: locale en_GB (firstWeekday 2)
    // week containing Wed Nov 25 2026 → start Sun Nov 22 00:00, end Sun Nov 29 00:00
}

@Test func saturdayNightAndSundayMorningLandInDifferentWeeks() {
    // workouts at Sat Nov 21 23:59 (4 sets bench) and Sun Nov 22 00:00 (3 sets bench)
    // setsByMuscle(in: week of Nov 25)[.chest] == 3
    // setsByMuscle(in: previous week)[.chest] == 4
}

@Test func halfCreditCarriesThrough() {
    // 3 sets bench this week → [.chest] == 3, [.triceps] == 1.5
}

@Test func weekStraddlingNewYearIsOneWeek() {
    // interval(containing: Thu Dec 31 2026) == interval(containing: Sat Jan 2 2027)
    // its start == Sun Dec 27 2026 00:00
}

@Test func previousWeekAcrossDSTStartsAtSundayMidnight() {
    // week containing Wed Nov 4 2026; previous(...).start == Sun Oct 25 00:00,
    // previous(...).end == Sun Nov 1 00:00
}

@Test func orderReconciliation() {
    #expect(MuscleGroup.reconciledOrder(nil) == MuscleGroup.headToToe)
    #expect(MuscleGroup.headToToe.count == MuscleGroup.allCases.count)
    #expect(Set(MuscleGroup.headToToe) == Set(MuscleGroup.allCases))
    let saved: [MuscleGroup] = [.calves, .chest, .calves]
    let order = MuscleGroup.reconciledOrder(saved)
    #expect(order.prefix(2) == [.calves, .chest])
    #expect(order.count == 17 && Set(order).count == 17)
    #expect(Array(order.dropFirst(2)) == MuscleGroup.headToToe.filter { ![.calves, .chest].contains($0) })
}
```
(Comments in the date tests are the exact assertions to write.)

- [ ] **Step 2: Run tests — expect FAIL** (types not defined).
- [ ] **Step 3: Implement `WeeklySets.swift`** per the Interfaces block. Use `calendar.dateInterval(of: .weekOfYear, for:)` on the Sunday-first calendar; `previous` = interval containing `week.start - 1 day` via `calendar.date(byAdding: .day, value: -1, to:)`.
- [ ] **Step 4: Run tests — expect PASS.**
- [ ] **Step 5: Commit** `feat: WeeklySets model — Sun–Sat weeks, goal bands, muscle order`

### Task 2: Theme tokens, saved order, Weekly Sets screen

**Files:**
- Modify: `WorkoutTracker/Design/Theme.swift` (after the `recovery*` tokens)
- Modify: `CLAUDE.md` rule 3 and the color token list in rule 2
- Modify: `WorkoutTracker/ViewModels/WorkoutViewModel.swift`
- Create: `WorkoutTracker/Views/WeeklySetsView.swift`

**Interfaces:**
- Consumes: everything from Task 1.
- Produces:
  - `BP.Color.goalLow`, `goalMid`, `goalNear`, `goalMet` and `extension GoalProgress { var color: SwiftUI.Color }` (in `Theme.swift` beside the tokens, like other data-mark helpers).
  - `WorkoutViewModel.weeklySetsOrder: [MuscleGroup]` (`private(set)`), file `weekly-sets-order.json`, loaded with `MuscleGroup.reconciledOrder(JSONStore.load(...))`.
  - `WorkoutViewModel.moveWeeklySetsMuscle(from: Int, to: Int)` — same guard/insert/save shape as `moveHistoryTile`.
  - `struct WeeklySetsView: View` (no parameters).

- [ ] **Step 1: Add the four color tokens.** Literals are the builder's (Cem tunes later) but must be visibly distinct from `danger`, `live`, and `recovery*`; doc-comment each as data-only. Add `GoalProgress.color`.
- [ ] **Step 2: Update CLAUDE.md.** Rule 2 color list gains `goalLow/Mid/Near/Met — data marks only, see rule 3`. Rule 3 gains a **Goal progress** paragraph: these four tint a figure by progress toward its goal (Weekly Sets' CUR); text tint only; never interactive, structural, `danger` or `accent`; the figure and its goal are always both printed so color is never the only signal.
- [ ] **Step 3: View model** — add `weeklySetsOrder`, load in `init`, add `moveWeeklySetsMuscle`.
- [ ] **Step 4: `WeeklySetsView`.** Pushed screen: `BPHeader(title: "Weekly Sets", subtitle: "<MMM d> – <MMM d>", back button)` with `BPEditToggle` trailing; subtitle while editing: `"Hold a row to reorder"`. Body: `ScrollView` → one `.bpPanel()` with a header row of `.bpLabel()` captions `MUSCLE · LAST · CUR · GOAL`, then `vm.weeklySetsOrder` rows, each wrapped in `BPReorderCell` (one-column `LazyVGrid`, `.bpReorderSpace`, `.scrollDisabled(reorder.isDragging)` — copy `WorkoutHistoryView`'s wiring). Data: `let cal = TrainingWeek.calendar()`, `this = interval(containing: .now)`, `last = previous(this)`; CUR from `vm.trainedSessions.setsByMuscle(in: this)` (includes active workout → live), LAST from `vm.workouts.setsByMuscle(in: last)`. Missing muscle → 0. Numbers via `setCountText`, `BP.Font.readout`; CUR `.foregroundStyle(GoalProgress(...)?.color ?? BP.Color.textPrimary)`. Columns align across rows using flexible frames, not fixed text widths; muscle name `lineLimit(1)` + `minimumScaleFactor`. At `dynamicTypeSize.isAccessibilitySize` render each row stacked (name line, then LAST/CUR/GOAL line), as `RepRecordsView` does.
- [ ] **Step 5: Build** (the build command from CLAUDE.md) — expect `BUILD SUCCEEDED`; re-run Task 1 tests — PASS.
- [ ] **Step 6: Commit** `feat: Weekly Sets screen, goal-progress colors, saved muscle order`

### Task 3: Advanced Metrics hub, History wiring, Goals tile

**Files:**
- Create: `WorkoutTracker/Views/AdvancedMetricsView.swift`
- Modify: `WorkoutTracker/Models/Models.swift:44-66` (`HistoryTileKind`)
- Modify: `WorkoutTracker/Views/WorkoutHistoryView.swift` (Route, destinations, tile switch)

**Interfaces:**
- Consumes: `WeeklySetsView` (Task 2).
- Produces:
  - `enum AdvancedMetric: String, CaseIterable, Identifiable, Hashable { case weeklySets, neglectedMuscles }` with `title`, `subtitle`, `glyph` (SF Symbol name), `isAvailable` (`weeklySets` true, `neglectedMuscles` false).
  - `struct AdvancedMetricsView: View` — owns `.navigationDestination(for: AdvancedMetric.self)` with the single `switch` mapping a case to its screen.
  - `HistoryTileKind.goals` (title `"Goals"`), appended last in the enum.

- [ ] **Step 1: `AdvancedMetricsView`.** Pushed screen, `BPHeader(title: "Advanced Metrics", back)`; `ScrollView` → `VStack` of one `.bpPanel()` per `AdvancedMetric.allCases`: title (`BP.Font.heading`), subtitle (`BP.Font.micro`, `textSecondary`), glyph. Available → `NavigationLink(value: metric)`; unavailable → plain dimmed panel with a `SOON` `.bpLabel()`, no action. Copy: weeklySets "Sets per muscle, this week vs last"; neglectedMuscles "Muscles you haven't trained lately".
- [ ] **Step 2: Wire History.** Add `Route.advancedMetrics` → `AdvancedMetricsView()`. The `.advancedMetrics` tile gets `action: tap({ path.append(.advancedMetrics) })`; its micro lines become `AdvancedMetric.allCases.map(\.title)` (update the comment that calls it a placeholder).
- [ ] **Step 3: Goals tile.** Add `case goals` to `HistoryTileKind`; tile arm with no action, glyph `"target"`, micro lines `["Body weight", "Lift goals", "Sets / muscle"]` styled like the old Advanced Metrics lines. Comment: placeholder until the Goals screen exists (see spec "Later").
- [ ] **Step 4: Build — expect `BUILD SUCCEEDED`;** run full `WorkoutTrackerTests` — only the known pre-existing failure.
- [ ] **Step 5: Commit** `feat: Advanced Metrics hub, Goals placeholder tile`

### Task 4: Device check

- [ ] **Step 1:** Create `BP-SE` (command in CLAUDE.md rule 6). Seed `workouts.json` with sessions last week and this week (some muscles at 0, ~1, ~2.5, ~4, 5+ CUR sets to hit all four bands) and an `active-workout.json` with a couple of sets.
- [ ] **Step 2:** On BP-SE and iPhone 17 Pro Max screenshot: History (8 tiles), Advanced Metrics hub, Weekly Sets (normal, edit mode, and an accessibility text size via `xcrun simctl ui <udid> content_size accessibility-extra-large`). Check: no clipping, columns aligned, all four bands visible, active-workout sets counted in CUR, reorder survives relaunch.
- [ ] **Step 3:** Delete `BP-SE`; reset content size. Revert any temporary seeding.
