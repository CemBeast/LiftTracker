# Minor issues backlog

Small things found in reviews and parked on purpose. None blocks anything;
work through them some day. Strike one off by deleting it in the commit that
fixes it.

## From the calendar multi-session review (2026-11-28)

1. **Possible seams between calendar wedges.** Each wedge in `DayCell`
   (`Views/CalendarView.swift`) is its own clipped layer, so anti-aliasing on
   the diagonal edges could let the panel show through as a faint line —
   most visible when the same split is logged twice in a day. Not seen in
   screenshots. Fix: draw the first piece's fill unclipped as an underlay and
   clip only pieces 1+.

2. **Split tokens can differ between screens during a live session.**
   `CalendarView` builds `SplitPalette(vm.trainedSessions)`; Split Mix,
   Recent and History use `SplitPalette(vm.workouts)`. A first-ever split in
   the live session can lengthen every token on the calendar (`PU` → `PUS`)
   until Finish. Colours are unaffected.

3. **Live day panel lists exercises with no sets.** The calendar's day panel
   shows the live session's added-but-unlogged entries and counts them in
   `N ex`; `finishWorkout` drops them, so the count shrinks at Finish. Fix:
   filter `entries.filter { !$0.sets.isEmpty }` for the live workout.

4. **`[↗]` from the live session can open an empty history.**
   `ExerciseHistoryDestination` reads `vm.workouts`, so an exercise logged for
   the first time today has nothing to show. Same as the existing long-press
   path in the active workout.

5. **No test for `trainedSessions`' filter.** Nothing pins "an active session
   with 0 sets is excluded, with 1 set it's included"
   (`ViewModels/WorkoutViewModel.swift`). Calendar, Avatar and Weekly Sets
   depend on it.

6. **`DayCutTests.piecesTileSquare` can't prove no overlap alone.** An
   overlap plus an equal gap still sums to 1. The exact-vertex tests cover it
   today.

7. **Calendar label chip uses `BP.Space.xs / 2`.** A derived 2pt value rather
   than a named token (copies `traceKnockout`'s idiom). CLAUDE.md rule 2 says
   add a token instead.

8. **VoiceOver on multi-session days.** A 2+ session cell reads "20, 2×" with
   no split names. `DayCell` has no accessibility label at all; give it one
   naming the day and each split.

## From the weekly goals review (2026-11-29)

11. **Fractional goals show truncated.** A `goals.json` holding 7.5 shows "7"
    in the Weekly Goals field but 7.5 on Weekly Sets. The field can't type a
    fraction, so only a hand-edited file hits it — round on decode.

12. **Edit tapped while a goal field is focused.** The field is disabled but
    the keyboard may stay up during the reorder. Clear focus when `isEditing`
    turns on (`@FocusState`).

13. **Weekly Goals subtitle omits cardio.** "Sets per muscle each week" —
    something like "Sets per muscle · cardio min" covers both rows.

## Pre-existing

9. **Stale test:** `SplitSeniorityTests/pastTheFifthSplitEverythingSharesTheOverflowColour`
   (`WorkoutTrackerTests/TrainingCalendarTests.swift`) expects
   `trace(5) == traceOther`, but past five splits the palette now repeats hues
   with textures. Update the test to the textured rule.

10. **UI tests don't start.** `WorkoutTrackerUITests` timed out waiting for the
    AX loaded notification on the iPhone 17 simulator.

11. **Photo camera timer race.** In `PhotoCameraView.shutter()`, cancelling a
    countdown and starting a new one right away can let the old task's `defer`
    clear the new task's `shooting` handle, so the next "Cancel Timer" tap
    won't stop it.

12. **Photos screen month index after deletes.** `ProgressPhotosView` keeps
    `monthIndex` after the month list shrinks (photos removed while the screen
    is open), and shows the empty state until reopened. Clamp it like
    `CalendarView.clamped`.

13. **Diet phase ↔ body-weight goal (future + edge-case testing).** Diet
    (Goals → Body, DIET panel) and the body-weight goal are independent on
    purpose for now (Cem, 2026-12-10). Revisit linking them — e.g. a goal
    below your weight while on a BULK — and edge-case test that link when
    it's built.
