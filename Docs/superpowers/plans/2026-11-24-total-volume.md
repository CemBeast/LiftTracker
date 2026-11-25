# Total Volume Screen Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Tapping the History "Total Volume" tile opens a screen ranking every logged movement by SETS, REPS, LB or TIME.

**Architecture:** Totals hang off the existing `LoggedExercise` fold (`Collection<Workout>.loggedExercises`), so this screen and By Exercise share one idea of "a movement". A pure model function, `volumeRanking(by:)`, does the filtering, sorting and shares, and is unit-tested. The view only draws it, and reuses By Exercise's drill-down for row taps.

**Tech Stack:** Swift, SwiftUI, Swift Testing (`import Testing`, `#expect`), Xcode file-system synchronized groups (new files are picked up automatically, so never edit `project.pbxproj`).

**Spec:** `Docs/superpowers/specs/2026-11-24-total-volume-design.md`

## Global Constraints

- UI uses `BP` tokens only: `BP.Color.*`, `BP.Font.*`, `BP.Space.*`, `.bpPanel()`, `.bpLabel()`, `.bpScreen()`. No literals, no `.font(.headline)`, no colorScheme.
- Bars are `BP.Color.accent`, never a trace hue (exercises are not splits).
- Grouped by **movement**, not exact variant.
- Every tab lists only exercises with value > 0 in that tab. No zero rows, no footnote.
- Assisted sets (`.bodyweight` with `added < 0`) count **0 lb everywhere in the app**. They still count as sets and reps.
- Plain bodyweight sets count 0 lb. Belt weight (`added > 0`) counts `added × reps`.
- TIME sums timed-set seconds and ignores weight. Timed sets have 0 reps and 0 lb.
- Tab order `SETS | REPS | LB | TIME`. Opens on SETS every visit (plain `@State`). A tab whose ranking is empty is hidden.
- Must fit iPhone SE (3rd gen) through iPhone 17 Pro Max. No fixed-width text frames; `lineLimit` + `minimumScaleFactor` on anything that can overflow.
- Build: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -scheme WorkoutTracker -destination 'platform=iOS Simulator,name=iPhone 17' build`
- Tests: same prefix with `test -only-testing:WorkoutTrackerTests/<Suite>`.

## Review Focus

1. One movement with both assisted and belt-weighted pull-up sets: LB counts only the belt sets, while REPS and SETS count all of them. *(Task 2 test `mixedPullUpsSplitAcrossTabs`)*
2. Two movements with equal values must not swap order between launches; ties break by name ascending. *(Task 2 test `tiesBreakByName`)*
3. Hold time crossing one hour: `59:59` vs `1h 0m`. *(Task 2 test `holdTimeFormatting`)*
4. The selected tab vanishing (for example, the only timed workout was deleted) must fall back to SETS, not show an empty list. *(Task 3, `effectiveMetric`)*
5. A long movement name next to a 7-character value like `1.5M` on an SE must wrap or scale, not clip. *(Task 3 SE screenshot)*

---

### Task 1: Assisted sets count 0 lb

**Files:**
- Modify: `WorkoutTracker/Models/Models.swift:436-455` (`Collection<WorkoutSet>.volume` and its doc comment)
- Test: `WorkoutTrackerTests/SetKindTests.swift:118-122`

**Interfaces:**
- Produces: `Collection<WorkoutSet>.volume` never adds a negative term. The `.bodyweight` case contributes `max(added, 0) * reps`.

- [ ] **Step 1: Replace the test** `assistanceCountsAgainstYou` with:

```swift
@Test func assistanceCountsAsZeroPounds() {
    // Assisted sets are bodyweight work: they count as sets and reps, never as lb.
    #expect([entry([.bodyweight(reps: 10, added: -60)])].volume == 0)
    #expect([entry([.bodyweight(reps: 10, added: -60),
                    .bodyweight(reps: 8, added: 45)])].volume == 360)
}
```

- [ ] **Step 2: Run** `-only-testing:WorkoutTrackerTests/SetKindTests`. Expected: FAIL (`-600 == 0`).
- [ ] **Step 3: Clamp** the `.bodyweight` case in `volume`. Rewrite the "Assisted sets go negative" paragraph of the doc comment to say assisted load counts 0, because lb measures what you loaded, and the −60 is still stored and shown on the set row.
- [ ] **Step 4: Run** `SetKindTests` and `AddedWeightTests`. Expected: all PASS.
- [ ] **Step 5: Commit** `fix: assisted sets count 0 lb toward volume`

---

### Task 2: Ranking model

**Files:**
- Create: `WorkoutTracker/Models/VolumeRanking.swift`
- Test: `WorkoutTrackerTests/VolumeRankingTests.swift` (`struct VolumeRankingTests`)

**Interfaces:**
- Consumes: `Collection<Workout>.loggedExercises`, `LoggedExercise` (`id`, `name`, `variants[].sessions[].sets`), `Collection<WorkoutSet>.volume`, `Double.abbreviatedVolume`.
- Produces:
  - `extension Collection<WorkoutSet> { var reps: Int; var seconds: TimeInterval }`. `reps` sums `.weighted` and `.bodyweight` reps (assisted included), and `.timed` adds 0. `seconds` sums `.timed` only.
  - `extension LoggedExercise { var allSets: [WorkoutSet] }`, every set across variants and sessions.
  - `enum VolumeMetric: String, CaseIterable, Identifiable { case sets, reps, lb, time }` with:
    - `var title: String`: `"SETS" "REPS" "LB" "TIME"`
    - `func value(of sets: [WorkoutSet]) -> Double`
    - `func format(_ value: Double) -> String`: sets/reps use `Int` with grouping (`1,240`), lb uses `abbreviatedVolume`, time uses `holdTimeText`
    - `func totalText(_ total: Double) -> String`: `"1,180 sets"`, `"9,420 reps"`, `"212k lb"`, `"1h 42m"`
  - `struct VolumeRank: Identifiable { let exercise: LoggedExercise; let value: Double; let share: Double; let barFraction: Double; let hasBeltWeight: Bool; var id: String { exercise.id } }`
  - `extension Collection<Workout> { func volumeRanking(by metric: VolumeMetric) -> [VolumeRank]; var availableVolumeMetrics: [VolumeMetric] }`. Ranking keeps value > 0, sorts by value descending then name ascending, `share = value / sum`, and `barFraction = value / first.value`. `availableVolumeMetrics` is `allCases` filtered to non-empty rankings, in case order.
  - `extension Double { var holdTimeText: String }`: under 3600 s gives `m:ss` (`4:30`, `59:59`), otherwise `"\(h)h \(m)m"` (`1h 0m`, `1h 12m`).
  - `hasBeltWeight` is true when any set is `.bodyweight` with `added > 0`.

- [ ] **Step 1: Write the failing tests.** Build workouts the way `RecoveryTests.workout(_:sets:at:)` does (`Split.builtIns[0]`, catalog `defaultVariant`s from `MovementCatalog.benchPress`, `.pullUp`, `.plank`).

```swift
@Test func setsRankEveryMovementWithShares()      // bench 3 sets, pull-up 1 → [bench, pullUp]; shares 0.75/0.25; barFraction 1.0/0.333…
@Test func repsIncludeBodyweightAndAssistedButNotHolds()
    // pull-up .bodyweight(reps:10) + .bodyweight(reps:6, added:-40), plank .timed(60) → reps ranking == [pullUp] with value 16
@Test func lbExcludesBodyweightOnlyAndAssistedOnly()
    // bench .weighted(100, 5), pull-up .bodyweight(reps:10, added:-40) → lb ranking == [bench] value 500
@Test func mixedPullUpsSplitAcrossTabs()
    // pull-up .bodyweight(8, added:45) + .bodyweight(10, added:-40) → lb 360 hasBeltWeight true; reps 18; sets 2
@Test func timeIgnoresWeight()
    // plank .timed(60, added:25) + .timed(90) → time value 150; bench absent from time
@Test func tiesBreakByName()                      // equal set counts → alphabetical by exercise.name
@Test func availableMetricsHideEmptyTabs()        // bench only → [.sets, .reps, .lb]; empty history → []
@Test func holdTimeFormatting()                   // 270 → "4:30", 3599 → "59:59", 3600 → "1h 0m", 4320 → "1h 12m"
@Test func totalTextReadsPerTab()                 // sets 1180 → "1,180 sets"; reps 9420 → "9,420 reps"; time 6120 → "1h 42m"
```

- [ ] **Step 2: Run** `-only-testing:WorkoutTrackerTests/VolumeRankingTests`. Expected: FAIL (types not defined).
- [ ] **Step 3: Implement** `VolumeRanking.swift` per the Interfaces block. Add a header doc comment explaining why the screen ranks on `loggedExercises` (one shared definition of a movement with By Exercise).
- [ ] **Step 4: Run** `VolumeRankingTests` plus the full test target. Expected: all PASS.
- [ ] **Step 5: Commit** `feat: volume ranking model for the Total Volume screen`

---

### Task 3: Total Volume screen and tile wiring

**Files:**
- Modify: `WorkoutTracker/Views/ExerciseIndexView.swift`: move the private `destination(for:)` into `struct LoggedExerciseDestination: View { let exercise: LoggedExercise }` in the same file, and use it there.
- Create: `WorkoutTracker/Views/TotalVolumeView.swift`
- Modify: `WorkoutTracker/Views/WorkoutHistoryView.swift`: add `Route.totalVolume`, map it to `TotalVolumeView()`, and give the `.totalVolume` tile `action: tap({ path.append(.totalVolume) })`. The tile's lb value is unchanged, because after Task 1 the total equals the LB ranking sum.

**Interfaces:**
- Consumes: everything Task 2 produces; `BPHeader(title:subtitle:onBack:)`, `BPSegmented(options:selection:)`, `ExerciseIndexPanel(items:row:)`, `LoggedExerciseDestination(exercise:)`.

- [ ] **Step 1: Extract `LoggedExerciseDestination`** and build. Expected: BUILD SUCCEEDED, and By Exercise behaves as before.
- [ ] **Step 2: Build `TotalVolumeView`.**
  - Layout follows `SplitMixView`: `ScrollView`, `.safeAreaInset(edge: .top)` header, `.bpScreen()`, `.toolbar(.hidden, for: .navigationBar)`, `maxWidth: 700`.
  - `@State var metric: VolumeMetric = .sets`, and `effectiveMetric` = `metric` if it's in `vm.workouts.availableVolumeMetrics`, else `.sets`.
  - `BPSegmented` is shown only when there are 2 or more available metrics.
  - Subtitle: `"\(vm.workouts.count) sessions · \(effectiveMetric.totalText(sum))"`.
  - Rows go in an `ExerciseIndexPanel` wrapped in a `NavigationLink { LoggedExerciseDestination(exercise:) }`.
  - Each row: rank `String(format: "%02d", i+1)` in `BP.Font.micro` tertiary; name in `BP.Font.body`, uppercase, `lineLimit(2)`, `minimumScaleFactor(0.8)`; a `+WT` `.bpLabel(BP.Color.textTertiary)` tag only when `effectiveMetric == .lb && hasBeltWeight`; value in `BP.Font.readout`; share as a percent with no decimals.
  - Under each row, a bar `Rectangle().fill(BP.Color.accent.opacity(0.7))` at `barFraction` of the width (via `GeometryReader` or `containerRelativeFrame`), height `BP.Space.xs`.
  - Empty state copies `SplitMixView.emptyState` ("No Data Yet" / "Finish a workout and its lifts show up here.").
- [ ] **Step 3: Wire the tile** in `WorkoutHistoryView`, then build. Expected: BUILD SUCCEEDED.
- [ ] **Step 4: Verify on device sizes.** Create the `BP-SE` simulator (command in CLAUDE.md). Seed `workouts.json` with bench, belt + assisted pull-ups, a plank, and a long-named movement with more than 1M lb. Screenshot each tab on BP-SE and on iPhone 17 Pro Max (take a throwaway screenshot first). Check that the four segments fit, nothing clips, `+WT` shows only in LB, and the TIME tab disappears when no timed sets are seeded. Delete BP-SE afterwards.
- [ ] **Step 5: Grep check** `grep -nE "Color\(|\.font\(\.|colorScheme|#[0-9A-Fa-f]{6}" WorkoutTracker/Views/TotalVolumeView.swift`. Expected: no output.
- [ ] **Step 6: Commit** `feat: Total Volume screen ranks lifts by sets, reps, lb and time`
