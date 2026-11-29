# Weekly Goals Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** User-set weekly set goals per muscle and a weekly cardio goal, edited on a new Weekly Goals screen reached from a new Goals hub, replacing the hard-coded stand-ins.

**Architecture:** A `Goals` Codable struct persisted to `goals.json` through `JSONStore`, owned by `WorkoutViewModel` (`private(set)`, mutated only via autosaving methods). Weekly Goals reuses Weekly Sets' row layout via a small shared component and has its own persisted row order.

**Tech Stack:** SwiftUI, Swift Testing, `JSONStore`.

**Spec:** `docs/superpowers/specs/2026-11-29-weekly-goals-design.md`

## Global Constraints

- All UI follows `CLAUDE.md` UI rules: `BP` tokens only, monospaced, no light mode, no ad-hoc colors/sizes.
- Default weekly set goal for a muscle with no saved value: **10**. Default cardio goal: **150** min.
- A goal of **0** means "no goal" (CUR untinted via `GoalProgress` nil).
- Muscle order on Weekly Goals is independent of Weekly Sets and persisted separately (`weekly-goals-order.json`).
- Cardio row is fixed at the bottom, not reorderable.
- Never hand-edit `project.pbxproj` (synchronized groups).
- Build: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -scheme WorkoutTracker -destination 'platform=iOS Simulator,name=iPhone 17' build`
- Tests: same with `test -only-testing:WorkoutTrackerTests/<Suite>`.

## Review Focus

1. A `goals.json` missing a key (written by a later/earlier build) still loads; missing muscles fall back to 10 — `GoalsTests.decodesPartialFile`.
2. A `goals.json` naming a muscle this build doesn't know doesn't fail the whole decode — keys are `MuscleGroup.rawValue` strings — `GoalsTests.unknownMuscleKeyIsIgnored`.
3. Clearing a goal field must store 0, not revert to the default 10 — `GoalsTests.zeroIsKeptNotDefaulted`.
4. Negative / absurd typed values are clamped (0…99 sets, 0…10 000 min) — `GoalsTests.valuesAreClamped`.
5. Reordering Weekly Goals must not move Weekly Sets rows and vice versa — checked by hand in Task 3.

---

### Task 1: `Goals` model, persistence, rewire stand-ins

**Files:**
- Create: `WorkoutTracker/Models/Goals.swift`
- Modify: `WorkoutTracker/Models/WeeklySets.swift` (delete `WeeklyCardioGoal`, `WeeklySetGoal`)
- Modify: `WorkoutTracker/ViewModels/WorkoutViewModel.swift`
- Modify: `WeeklySetsView.swift:103`, `WorkoutHistoryView.swift` (`cardioWeek`), `CardioView.swift:61`
- Test: create `WorkoutTrackerTests/GoalsTests.swift`; in `WeeklySetsTests.swift` delete `goalIsFiveForEveryMuscle`

**Interfaces — Produces:**
- `struct Goals: Codable, Equatable` with stored `weeklySets: [String: Double]` (keyed by `MuscleGroup.rawValue`) and `weeklyCardioMinutes: Double`; `static let defaultWeeklySets: Double = 10`, `static let defaultCardioMinutes: Double = 150`; `init()` (empty map, 150); custom `init(from:)` using `decodeIfPresent` for both keys.
- `func weeklySetGoal(for: MuscleGroup) -> Double` (saved value or 10)
- `mutating func setWeeklySetGoal(_: Double, for: MuscleGroup)` clamps 0…99
- `mutating func setWeeklyCardioMinutes(_: Double)` clamps 0…10 000
- VM: `private(set) var goals: Goals`, loaded from `"goals.json"` (`?? Goals()`); `func setWeeklySetGoal(_:for:)`, `func setWeeklyCardioGoal(_:)` — mutate + save.
- VM: `private(set) var weeklyGoalsOrder: [MuscleGroup]` loaded from `"weekly-goals-order.json"` via `MuscleGroup.reconciledOrder`; `func moveWeeklyGoalsMuscle(from: Int, to: Int)` same contract as `moveWeeklySetsMuscle`.

- [ ] **Step 1: Write failing tests** in `GoalsTests.swift` (`@MainActor struct GoalsTests`):
  - `defaultsAreTenAndOneFifty`: `Goals()` → every `MuscleGroup.allCases` gives 10; `weeklyCardioMinutes == 150`.
  - `setGoalRoundTrips`: set chest 14, encode/decode → chest 14, biceps 10.
  - `zeroIsKeptNotDefaulted`: set chest 0 → `weeklySetGoal(for: .chest) == 0`.
  - `valuesAreClamped`: chest -3 → 0; chest 500 → 99; cardio -1 → 0; cardio 50 000 → 10 000.
  - `decodesPartialFile`: decode `{}` → equals `Goals()`; decode `{"weeklyCardioMinutes":90}` → cardio 90, chest 10.
  - `unknownMuscleKeyIsIgnored`: decode `{"weeklySets":{"tail":4,"chest":12}}` → chest 12, no throw.
- [ ] **Step 2:** Run `-only-testing:WorkoutTrackerTests/GoalsTests` → fails to compile (`Goals` undefined).
- [ ] **Step 3:** Implement `Goals.swift` per Interfaces; doc comment notes body/lift goals join this struct later via `decodeIfPresent`.
- [ ] **Step 4:** Add VM properties/methods; delete the two stand-in enums; point callers at `vm.goals.weeklySetGoal(for:)` and `vm.goals.weeklyCardioMinutes`; delete `goalIsFiveForEveryMuscle`.
- [ ] **Step 5:** Run `GoalsTests` and `WeeklySetsTests` → PASS; full build → succeeds.
- [ ] **Step 6:** Commit `feat: user-set weekly goals model replaces stand-ins`.

### Task 2: Shared weekly table layout

**Files:**
- Create: `WorkoutTracker/Views/WeeklyMuscleTable.swift`
- Modify: `WorkoutTracker/Views/WeeklySetsView.swift`

**Interfaces — Produces:**
- `struct WeeklyColumns<Content: View>: View` — init `(isStacked: Bool, columns: Int = 6, @ViewBuilder content:)`; the extracted `numberColumns` logic (each cell `containerRelativeFrame(.horizontal, count: 6, span: 1…)`, trailing; stacked → flexible).
- `struct WeeklyCaption: View` — init `(_ text: String)`; `.bpLabel(BP.Color.textTertiary)`, lineLimit 1, scale 0.6.
- `struct WeeklyMuscleRow<Numbers: View>: View` — init `(name: String, isStacked: Bool, @ViewBuilder numbers:)`; the name/numbers HStack-or-VStack inside `.bpWell()` with `.contentShape(.rect)`.

- [ ] **Step 1:** Extract the three pieces from `WeeklySetsView` unchanged in behavior; `WeeklySetsView` uses them.
- [ ] **Step 2:** Build → succeeds. Screenshot Weekly Sets on iPhone 17 before/after (seed `workouts.json` per CLAUDE.md) → identical.
- [ ] **Step 3:** Commit `refactor: share Weekly Sets row layout`.

### Task 3: Weekly Goals screen

**Files:**
- Create: `WorkoutTracker/Views/WeeklyGoalsView.swift`

**Interfaces — Consumes:** Task 1 VM API; Task 2 components.

- [ ] **Step 1:** Build `WeeklyGoalsView`: `BPHeader(title: "Weekly Goals", subtitle: isEditing ? "Hold a row to reorder" : "Sets per muscle each week", onBack:)` with `BPEditToggle`; captions `MUSCLE` / `GOAL`; rows from `vm.weeklyGoalsOrder` in `BPReorderCell`s with `onMove: vm.moveWeeklyGoalsMuscle`. GOAL cell is a `TextField(value:format: .number)` with `.keyboardType(.numberPad)`, `BP.Font.readout`, trailing, `.disabled(isEditing)`; commits through `vm.setWeeklySetGoal`. Empty field → 0. Below a `BPRule`: a non-reorderable `WeeklyMuscleRow(name: "CARDIO")` whose field shows minutes with a `min` unit label, committing via `vm.setWeeklyCardioGoal`.
  - Keyboard rules (memory `keyboard-input-rules`): no lazy container directly around fields — if `BPReorderCell` requires the `LazyVGrid`, confirm fields keep focus while scrolling on SE; drag-down dismiss (`.scrollDismissesKeyboard(.interactively)`); hide bottom bar while typing as other field screens do.
- [ ] **Step 2:** Temporarily point the Weekly Sets route at it (or flip a `@State`), build, check on iPhone 17: edit chest → 14, back to Weekly Sets → GOAL column shows 14. Reorder on Weekly Goals; Weekly Sets order unchanged; relaunch → both orders kept. Revert the temporary change; `grep` to confirm.
- [ ] **Step 3:** Commit `feat: Weekly Goals screen with editable goals and own order`.

### Task 4: Goals hub + tile wiring

**Files:**
- Create: `WorkoutTracker/Views/GoalsView.swift`
- Modify: `WorkoutTracker/Views/WorkoutHistoryView.swift` (`Route.goals`, destination, tile `action: tap({ path.append(.goals) })`, update comment)

- [ ] **Step 1:** `GoalsView`: `BPHeader(title: "Goals", onBack:)`, `ScrollView` + `VStack` of four `.bpPanel()`s in order BODY, LIFTS, WEEKLY, MEASUREMENTS, each with a `.bpLabel()` heading. WEEKLY is a `NavigationLink` to `WeeklyGoalsView` showing a one-line summary (e.g. `SETS / MUSCLE · CARDIO 150 MIN`); the other three are plain panels with `textTertiary` "Coming soon" lines, not tappable.
- [ ] **Step 2:** Wire the tile + route. Build.
- [ ] **Step 3:** Screenshots of Goals and Weekly Goals on iPhone SE (3rd gen) — create `BP-SE`, delete after — and iPhone 17 Pro Max; also at an accessibility text size on SE (stacked rows). Nothing clips.
- [ ] **Step 4:** Commit `feat: Goals hub opens Weekly Goals`.
