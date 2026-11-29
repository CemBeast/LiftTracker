# Calendar Multi-Session Cells Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A calendar day with 2–4+ sessions shows each session's split fill as a wedge of the square, labelled `N×`.

**Architecture:** The geometry is a pure function returning unit-square polygons per piece, so it's testable without a view. `DayCell` clips one `SplitFillView` per piece to a `Shape` built from each polygon.

**Tech Stack:** SwiftUI, Swift Testing (`import Testing`).

**Spec:** `docs/superpowers/specs/2026-11-28-calendar-multi-session-cells-design.md`

## Global Constraints

- Only `BP` tokens (CLAUDE.md rule 2); trace fills only via `SplitFillView` / `palette.fill(for:)`.
- No fixed point sizes on text; `lineLimit` + `minimumScaleFactor` on cell labels.
- New files under `WorkoutTracker/` are auto-included — never edit `project.pbxproj`.
- Build: `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcodebuild -scheme WorkoutTracker -destination 'platform=iOS Simulator,name=iPhone 17' build`

## Review Focus

- 5+ sessions in a day → 4× layout with the first four, label shows the true count (`5×`). Test in Task 1 (`fivePlusUsesFourCut`).
- Pieces must tile the square exactly — no gap or overlap at the centre. Test in Task 1 (`piecesTileSquare`, shoelace areas sum to 1).
- Count 0 or 1 → a single full square, never an empty list for a trained day. Test in Task 1.
- Textured (hatch/dots) pieces still let the day number read → the `base` chip in Task 2; checked by screenshot.
- iPhone SE cell width (~40pt) must fit `NN` + `4×` → `minimumScaleFactor` in Task 2; checked by SE screenshot.

---

### Task 1: `DayCut` geometry

**Files:**
- Create: `WorkoutTracker/Design/DayCut.swift`
- Test: `WorkoutTrackerTests/DayCutTests.swift`

**Interfaces:**
- Produces: `enum DayCut { static func pieces(count: Int) -> [[CGPoint]] }` — polygons in the unit square (0…1, y down), one per piece, in session order. `struct DayCutShape: Shape { let polygon: [CGPoint] }` — scales the polygon to `rect`.

- [ ] **Step 1: Write failing tests** in `DayCutTests.swift` (`@Suite struct DayCutTests`), comparing exact vertex lists (c = (0.5, 0.5)):
  - `oneIsFullSquare`: `count 0` and `1` → `[[(0,0),(1,0),(1,1),(0,1)]]`
  - `twoIsDiagonal`: → `[[(0,0),(1,0),(1,1)], [(0,0),(1,1),(0,1)]]` (A upper-right, B lower-left)
  - `threeMeetsInCentre`: → `[[(0,0),(1,0),c], [(0,0),c,(0.5,1),(0,1)], [(1,0),(1,1),(0.5,1),c]]` (top, left, right)
  - `fourIsX`: → `[[(0,0),(1,0),c], [(1,0),(1,1),c], [(1,1),(0,1),c], [(0,1),(0,0),c]]` (top, right, bottom, left)
  - `fivePlusUsesFourCut`: `pieces(count: 7) == pieces(count: 4)`
  - `piecesTileSquare`: for counts 1…4, shoelace areas sum to 1 (±1e-9)

- [ ] **Step 2: Run, expect FAIL** (`DayCut` undefined)
  `DEVELOPER_DIR=… xcodebuild test -scheme WorkoutTracker -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:WorkoutTrackerTests/DayCutTests`

- [ ] **Step 3: Implement** `DayCut.pieces` as a switch on `min(count, 4)` returning the literal polygons above, and `DayCutShape.path(in:)` mapping each point to `rect.minX + x·width`, `rect.minY + y·height`.

- [ ] **Step 4: Run, expect PASS** (same command).

- [ ] **Step 5: Commit** `feat: DayCut geometry for multi-session calendar cells`

### Task 2: `DayCell` uses the cut

**Files:**
- Modify: `WorkoutTracker/Views/CalendarView.swift` (`DayCell`, ~lines 270–340)
- Modify: `CLAUDE.md` (rule 3, after the `splitTokens` sentence)

**Interfaces:**
- Consumes: `DayCut.pieces(count:)`, `DayCutShape(polygon:)` from Task 1.

- [ ] **Step 1: Replace the fill** — for a trained day, `ForEach` over `zip(day.workouts.prefix(4), DayCut.pieces(count: day.workouts.count))`: `SplitFillView(fill: palette.fill(for: workout.split)).clipShape(DayCutShape(polygon:))`. Delete the 4pt bottom stripe.
- [ ] **Step 2: Labels** — 1 session: unchanged (token, `traceKnockout`). 2+: day number + `"\(day.workouts.count)×"` in `textPrimary`, inside `.padding(BP.Space.xs / 2).background(BP.Color.base, in: RoundedRectangle(cornerRadius: BP.Radius.control))`, keeping `lineLimit(1)` + `minimumScaleFactor(0.5)`.
- [ ] **Step 3: CLAUDE.md** — add: "Exception: a calendar day with 2+ sessions is cut into wedges and stamped `N×` instead of a token; the day panel's heading swatches carry the tokens."
- [ ] **Step 4: Build** — expect `** BUILD SUCCEEDED **`.
- [ ] **Step 5: Visual check** — seed `workouts.json` with one day each of 2, 3, 4 and 5 sessions (different splits, at least one textured), screenshot the Calendar on iPhone 17 Pro Max and a temporary `BP-SE` sim (create, then delete). Revert any temporary `@State` flip; `grep` to confirm.
- [ ] **Step 6: Commit** `feat: calendar splits multi-session days into wedges`
