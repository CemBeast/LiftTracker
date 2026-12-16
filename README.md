# Cobaltix

A strength training log for iOS, built in SwiftUI, with a "Blueprint / data lab" look: a dark navy drafting grid, cyan hairlines and monospaced type.

Cobaltix records your sets, and it also answers the questions you train by:
- **Which muscles are still recovering?** A live heat map on a body diagram shows this.
- **Am I hitting my weekly volume?** Each muscle's sets are counted against your goal.
- **Is this exact lift progressing?** Incline dumbbell bench is tracked separately from flat barbell bench.

<p align="center">
  <img src="Docs/screenshots/cobaltix-01-live-workout.png" width="200" alt="Live workout logging" />
  <img src="Docs/screenshots/cobaltix-02-recovery-map.png" width="200" alt="Muscle recovery map" />
  <img src="Docs/screenshots/cobaltix-03-calendar.png" width="200" alt="Training calendar" />
</p>
<p align="center">
  <img src="Docs/screenshots/cobaltix-04-history.png" width="200" alt="History dashboard" />
  <img src="Docs/screenshots/cobaltix-05-total-volume.png" width="200" alt="Total volume by exercise" />
  <img src="Docs/screenshots/cobaltix-06-splits.png" width="200" alt="Split picker" />
</p>

> The screenshots use generated sample data.

## Features

### Logging
- **Splits and templates.** Start from a built-in split (Push, Pull, Legs, Upper, Lower, …) or one you made yourself, or from a template with its lifts already listed.
- **Live session.** Log weighted, bodyweight, timed and cardio sets. Each lift is filled in from the last time you did that exact variant. The interface switches to green while a session is running.
- **Variants.** 68 built-in movements, each with options such as angle, grip, stance and equipment. Each combination is its own progression.
- **Deload flags** keep lighter weeks from skewing your progress.
- **Autosave on every edit.** A session survives the app being force-quit.

### Insight
- **Avatar recovery map.** Each muscle is colored by how many sets it got: red (just hit), then orange (recovering), then yellow (almost recovered). The color fades to grey over that muscle's recovery time. The recovery times come from research, written up in [`Docs/muscle-recovery.md`](Docs/muscle-recovery.md).
- **Training calendar.** Days are colored by split. A day with more than one session is split into wedges, and each day shows a muscle map of what was trained.
- **History dashboard.** Tiles you can rearrange for Workouts, Calendar, Recent, Split Mix, Total Volume, By Exercise, Advanced Metrics, Goals and Cardio.
- **Weekly sets.** Sets per muscle this week compared with last week and with your goal.
- **Rep records, lift progress charts and template comparisons.** All of these can be filtered by diet phase.

### Body
- **Measurements.** Weight, body fat and tape measurements (neck, waist, arms, thighs, …), with goals and progress.
- **Progress photos.** Front, side and back poses, compared side by side.
- **Diet phases.** Mark when you start a cut, bulk or maintenance phase. Charts and records can then be shown for a single phase.

## Architecture

```
WorkoutTracker/
├── Models/        Workout → ExerciseEntry → WorkoutSet, SetKind, movement catalog,
│                  variants, recovery, goals, measurements, diet phases
├── ViewModels/    WorkoutViewModel (@Observable, injected via .environment)
├── Persistence/   JSONStore (Codable → JSON on disk), PhotoStore
├── Views/         One file per screen
└── Design/        Theme.swift: the "BP" design system tokens and components
```

- **MVVM with Observation.** Views never change the model directly. Every edit goes through a view-model method, which saves the change, so nothing is ever left unsaved.
- **JSON persistence.** Files are written atomically. Data from older versions still loads: unknown keys are ignored, and old formats are converted to the new ones when the file is read.
- **Variant-keyed progression.** A lift's ID is its movement plus the options chosen, for example `bench-press|angle=incline|equipment=dumbbell`. Progress and prefill both use that ID, so incline dumbbell bench never fills in from flat barbell bench.
- **Stable colors.** A split gets its color from when you *first* logged it, not from how often you train it. Your history never changes color as your training mix shifts.
- **Design system.** Every color, font, spacing value and surface comes from `BP` tokens in `Design/Theme.swift`. Each color has one job: color shows data, cyan shows interface, and red is only for destructive actions and the recovery map.

## Requirements

- Xcode 26 or later
- iOS 26.5 or later

## Getting started

```bash
git clone https://github.com/CemBeast/LiftTracker.git
cd LiftTracker
open WorkoutTracker.xcodeproj
```

Choose the **WorkoutTracker** scheme and an iPhone simulator, then run.

To build from the command line:

```bash
xcodebuild -scheme WorkoutTracker \
  -destination 'platform=iOS Simulator,name=iPhone 17' build
```

## Tests

356 tests written with Swift Testing cover the model layer: recovery, weekly sets, goals, templates, variants, diet phases, rep records, data migrations and more.

```bash
xcodebuild test -scheme WorkoutTracker \
  -destination 'platform=iOS Simulator,name=iPhone 17'
```

## Roadmap

- Per-lift targets (weight × reps or hold time)
- Neglected-muscle alerts
- HealthKit sync and Home Screen widgets
