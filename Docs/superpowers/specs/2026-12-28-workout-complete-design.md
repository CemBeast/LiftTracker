# Workout Complete pop-up — design (small change)

## Intent
Finish currently saves and drops you on the Start screen with no feedback. Show
what the session amounted to, as a payoff at the end.

## Decided with Cem
- A rectangle centered over the Start screen; everything behind it, tab bar
  included, is blurred. The workout is already saved when it appears.
- Sets, reps, volume; cardio minutes if there were any; the body map for this
  session with sets per muscle under it; new PRs; a Close button.
- Cardio-only days show cardio time and Close: no sets, reps, volume or map.
- A PR row is only the lift's name and `[↗]`, which opens that lift's history.
  Going back returns to the pop-up. No PRs, no section.
- **PR rule** (all-time, exact variant): heavier than ever, or more reps
  (seconds for holds) than ever at a weight used before, unless a heavier weight
  already matched it. One per lift. First-time lifts, deloads and cardio never count.

Out: comparison with last time, duration (people forget to finish), weekly goal
progress, Save as Template, streaks.

## Approaches
- **A. Overlay in `Main` (picked).** The only place that covers the tab bar.
- B. `.sheet` — simplest, but slides from the bottom and dims instead of blurring.
- C. Overlay in `StartWorkoutView` — leaves the tab bar sharp and tappable.

## My calls
- Only Close dismisses; a stray tap outside does nothing.
- Title and Close stay fixed; the middle scrolls when it doesn't fit (iPhone SE).
- The summary is shown once and not stored. Killing the app loses only the pop-up.

## Build steps
1. `Models/WorkoutSummary.swift`: stats and PR rule, with tests.
2. The pop-up: `finishWorkout` publishes a summary, `Main` shows it; share the
   calendar's body map. Check on iPhone SE and Pro Max.
