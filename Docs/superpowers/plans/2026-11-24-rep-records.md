# Rep Records Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A `REP RECORDS` / `HOLD RECORDS` button above an exercise's progress chart opens a table of every load used on that lift with its best, last, and how long the best has stood.

**Architecture:** Mirrors the progress chart. A pure model, `RepRecords` (`[LoggedSession]` → sorted rows with a "beaten" flag), plus a `Date.bpAge` formatter, both unit-tested. `RepRecordsView` only draws them; `ExerciseSessionsView` pushes it with a `NavigationLink`, so it works from every stack that already reaches that screen (History → By Exercise, and the `[↗]` link in `ExerciseHistoryLink`).

**Tech Stack:** Swift, SwiftUI, Swift Testing (`import Testing`, `#expect`, `#require`). File-system synchronized groups — new files are picked up automatically; never edit `project.pbxproj`.

**Spec:** `Docs/superpowers/specs/2026-11-24-rep-records-design.md`

## Global Constraints

- UI uses `BP` tokens only (`BP.Color/Font/Space`, `.bpPanel()`, `.bpLabel()`, `.bpScreen()`, `.buttonStyle(.bp)`). Interface color is `BP.Color.accent`, never `cyan`, never a trace hue. No point sizes, no colorScheme.
- Columns, in order: `WEIGHT` · `BEST` · `LAST` · `AGE`. No calendar dates in the table.
- AGE: one unit, nearest, uppercase: `TODAY`, `1D`–`6D`, `1W`–`4W`, `1MO`–`11MO`, `1Y`, `2Y`… Weeks from 7 days, months from 30, years when months would round to 12.
- Load key = `weight` for `.weighted`; signed `added` for `.bodyweight` and `.timed` (0 shows `BW`, negatives are assistance, e.g. `−40 lb` with a true minus — reuse `WorkoutSet.addedText`).
- Measure: reps for weighted/bodyweight, seconds (shown `m:ss`) for timed.
- Rows sorted heaviest signed load first. Loads group on exact equality only.
- A row is **beaten** (dimmed, `BP.Color.textTertiary`, still shown) when any heavier load has `best >= ` its best.
- Best ties → earliest session is the record (its date drives AGE).
- Ignore sets where `wasPerformed == false`. Mixed load styles → the most common style wins, others ignored (same rule as `LiftProgress`).
- Button reads `REP RECORDS` for weighted/bodyweight, `HOLD RECORDS` for timed. Screen title = lift name; subtitle `<label> · N weights` (`1 weight`).
- Must fit iPhone SE (3rd gen) through iPhone 17 Pro Max: no fixed-width text frames, `lineLimit(1)` + `minimumScaleFactor` on cells.
- Build: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -scheme WorkoutTracker -destination 'platform=iOS Simulator,name=iPhone 17' build`
- Tests: same prefix with `test -only-testing:WorkoutTrackerTests/<Suite>`. If the test target seems not to recompile while Xcode is open, add `-derivedDataPath /tmp/wt-dd`.

## Review Focus

1. An assisted-only pull-up history (all loads negative): −40 sorts above −60, and −40 × 8 beats −60 × 6. *(Task 2 `assistanceRanksLikeTheChart`)*
2. One session hits the same load several times: LAST is that session's best set at the load, not its last set. *(Task 2 `lastIsTheSessionsBestAtThatLoad`)*
3. Legacy variant with a stray timed set among weighted ones: the stray is ignored, measure stays reps. *(Task 2 `strayStyleIsIgnored`)*
4. A lift whose every set is blank: no records, so no button. *(Task 2 `nothingPerformedIsNil`)*
5. 135 and 137.5 stay separate rows, labelled `135 lb` / `137.5 lb`. *(Task 2 `fractionalLoadsStaySeparate`)*

---

### Task 0: Branch and commit the groundwork

The Advanced Metrics placeholder tile and the spec are uncommitted on `main`.

- [ ] **Step 1:** `git switch -c rep-records`
- [ ] **Step 2: Commit** only these paths (leave `.DS_Store` and `xcuserstate` alone):

```bash
git add WorkoutTracker/Models/Models.swift WorkoutTracker/Views/WorkoutHistoryView.swift \
        Docs/superpowers/specs/2026-11-24-rep-records-design.md Docs/superpowers/plans/2026-11-24-rep-records.md
git commit -m "feat: Advanced Metrics placeholder tile; rep records spec and plan"
```

### Task 1: `Date.bpAge`

**Files:**
- Modify: `WorkoutTracker/Design/BPHeader.swift` (beside `bpDaysAgo`, ~line 122)
- Test: `WorkoutTrackerTests/RecordAgeTests.swift`

**Interfaces:**
- Produces: `extension Date { func bpAge(now: Date = .now, calendar: Calendar = .current) -> String }`

- [ ] **Step 1: Write the failing test** — suite `RecordAgeTests`, UTC gregorian calendar, `now` = 2026-11-24, `then = now − n days` via `calendar.date(byAdding:)`. One parameterized test:

```swift
@Test(arguments: [
    (0, "TODAY"), (1, "1D"), (6, "6D"),
    (7, "1W"), (10, "1W"), (11, "2W"), (29, "4W"),
    (30, "1MO"), (45, "1MO"), (46, "2MO"), (334, "11MO"),
    (350, "11MO"), (351, "1Y"), (365, "1Y"), (730, "2Y"),
])
func roundsToOneUnit(daysAgo: Int, expected: String) {
    #expect(ago(daysAgo).bpAge(now: now, calendar: calendar) == expected)
}
```

- [ ] **Step 2: Run** `-only-testing:WorkoutTrackerTests/RecordAgeTests`. Expected: FAIL (`bpAge` not defined).
- [ ] **Step 3: Implement** `bpAge`. Whole days between start-of-day dates (as `bpDaysAgo` does), then:

```
d <= 0            → "TODAY"
d < 7             → "\(d)D"
d < 30            → "\(min(4, max(1, round(d / 7))))W"
m = round(d / 30.44); m < 12 → "\(max(1, m))MO"
else              → "\(max(1, round(d / 365.25)))Y"
```

`round` = `.toNearestOrAwayFromZero`.
- [ ] **Step 4: Run** the suite. Expected: PASS.
- [ ] **Step 5: Commit** `feat: Date.bpAge single-unit record age`

### Task 2: `RepRecords` model

**Files:**
- Create: `WorkoutTracker/Models/RepRecords.swift`
- Modify: `WorkoutTracker/Models/LiftProgress.swift` (~line 112, the inline `counts`/`style` lines in `init?`) to use the shared helper below
- Test: `WorkoutTrackerTests/RepRecordsTests.swift`

**Interfaces:**
- Produces:

```swift
extension Collection where Element == SetKind {
    /// Most common `loadStyle` among the elements; nil when empty.
    /// Callers filter to `wasPerformed` first.
    var dominantLoadStyle: LoadStyle? { get }
}

struct RepRecords: Equatable {
    struct Row: Identifiable, Equatable {
        let load: Double        // weight, or signed added for BW/timed
        let best: Double        // reps or seconds
        let bestDate: Date      // earliest session reaching `best`
        let last: Double        // best value at this load in the newest session using it
        let lastDate: Date
        let isBeaten: Bool
        var id: Double { load }
    }
    let style: LoadStyle
    let rows: [Row]             // heaviest load first

    init?(sessions: [LoggedSession])   // nil when nothing performed

    var title: String           // "Rep records" | "Hold records"
    func loadText(_ load: Double) -> String   // "225 lb" · "137.5 lb" · "BW" · "+45 lb" · "−40 lb"
    func valueText(_ value: Double) -> String // "8" for reps · "1:30" for seconds
}
```

- [ ] **Step 1: Write the failing tests** in suite `RepRecordsTests`, reusing `LiftProgressTests`' `day(_:)`/`session(_:_:)` helpers (copy them; sessions passed newest first, as `LoggedVariant` does):

| Test | Input | Assertions |
|---|---|---|
| `bestAndLastPerWeight` | day 2: 185×7, 135×10; day 9: 185×8; day 16: 185×6 | rows loads `[185, 135]`; 185 best 8 `bestDate` day 9, last 6 `lastDate` day 16; 135 best 10 last 10 |
| `tieKeepsTheEarliestDate` | day 2: 185×8; day 9: 185×8 | 185 `bestDate == day(2)`, `lastDate == day(9)` |
| `heavierWithMoreRepsBeatsARow` | 185×8, 175×7, 135×12 | `isBeaten` → 185 false, 175 true, 135 false |
| `equalRepsAtHeavierAlsoBeats` | 185×7, 175×7 | 175 beaten |
| `bodyweightRowsIncludeBW` | bodyweight reps 12 added 0; reps 5 added 25 | loads `[25, 0]`; `loadText(0) == "BW"`, `loadText(25) == "+25 lb"`; BW (12) not beaten |
| `assistanceRanksLikeTheChart` | bodyweight added −40 reps 8; added −60 reps 6 | loads `[-40, -60]`; −60 beaten; `loadText(-40) == "−40 lb"` |
| `timedHoldsByLoad` | timed 90s added 0; timed 45s added 25; timed 60s added 0 | `style == .timed`; `title == "Hold records"`; BW best 90; `valueText(90) == "1:30"` |
| `lastIsTheSessionsBestAtThatLoad` | day 9: 185×8, 185×5 | 185 last 8 |
| `strayStyleIsIgnored` | weighted 185×5 ×3, one timed 60s | `style == .external`, one row |
| `nothingPerformedIsNil` | weighted 185×0, bodyweight 0 reps | `RepRecords(sessions:) == nil` |
| `fractionalLoadsStaySeparate` | 135×10, 137.5×9 | two rows; `loadText(137.5) == "137.5 lb"` |

- [ ] **Step 2: Run** `-only-testing:WorkoutTrackerTests/RepRecordsTests`. Expected: FAIL (types not defined).
- [ ] **Step 3: Implement** `dominantLoadStyle`, then `RepRecords`. Filter performed sets of the dominant style; group by load key; walk sessions oldest → newest so the first `>` (not `>=`) improvement fixes `bestDate` and the newest session touching the load sets `last`. Beaten: a single pass heaviest-first tracking the max best so far — a row is beaten when that running max `>=` its best. `valueText` for seconds uses the same `Duration … .time(pattern: .minuteSecond)` as `WorkoutSet.summary`; `loadText` for weighted uses the same `fractionLength(0...1)` formatting.
- [ ] **Step 4: Switch `LiftProgress.init?`** to `performed.dominantLoadStyle`.
- [ ] **Step 5: Run** `RepRecordsTests` and `LiftProgressTests`. Expected: both PASS.
- [ ] **Step 6: Commit** `feat: RepRecords model — best/last per load, beaten rows`

### Task 3: `RepRecordsView` and the button

**Files:**
- Create: `WorkoutTracker/Views/RepRecordsView.swift`
- Modify: `WorkoutTracker/Views/ExerciseSessionsView.swift` (inside the `LazyVStack`, before the chart, ~line 50)

**Interfaces:**
- Consumes: `RepRecords` (Task 2), `Date.bpAge` (Task 1)
- Produces: `struct RepRecordsView: View { init(title: String, records: RepRecords) }`

- [ ] **Step 1: Build `RepRecordsView`.** Same frame as `ExerciseSessionsView`: `ScrollView` → content padded `BP.Space.lg`/`md`, `maxWidth: 700`; `BPHeader(title:subtitle:onBack:)` in a top `safeAreaInset`; `.bpScreen()`; nav bar hidden. One `.bpPanel()` holding a `Grid`: a header `GridRow` of `.bpLabel()` captions, a faint `BPRule` (`gridCellUnsizedAxes(.horizontal)`), then one `GridRow` per row. WEIGHT leading-aligned; BEST/LAST/AGE trailing-aligned so digits line up. BEST in `BP.Font.readout` + `textPrimary`, LAST and WEIGHT `textSecondary`, AGE `BP.Font.micro` `accent.opacity(0.8)` (matches the sessions list's "days ago"). A beaten row draws every cell in `textTertiary`. Each cell `lineLimit(1)` + `minimumScaleFactor(0.6)`.
- [ ] **Step 2: Add the button** in `ExerciseSessionsView`: compute `RepRecords(sessions: sessions)` once in `body`; when non-nil, a full-width `NavigationLink { RepRecordsView(title: title, records:) } label: { Text(records.title.uppercased()) … }` with `.buttonStyle(.bp)`, placed above `LiftProgressChart`.
- [ ] **Step 3: Build.** Expected: `** BUILD SUCCEEDED **`.
- [ ] **Step 4: Check on both phones.** Create the SE sim per CLAUDE.md (`BP-SE`), and use `iPhone 17 Pro Max`. Seed `workouts.json` in the app container with a weighted lift (≥5 loads, one beaten row) and an assisted pull-up, relaunch, navigate History → By Exercise → lift → REP RECORDS. Throwaway screenshot, then the real one. Check: no clipped digits, dimmed row reads as dimmed, button label correct. Repeat at the largest Dynamic Type (`xcrun simctl ui <udid> content_size extra-extra-extra-large`). Delete `BP-SE` afterwards.
- [ ] **Step 5: Commit** `feat: Rep Records screen behind the exercise chart`
