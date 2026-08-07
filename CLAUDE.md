# WorkoutTracker

SwiftUI iOS app for logging lifts. Xcode project uses **file-system synchronized
groups**, so new `.swift` files under `WorkoutTracker/` are picked up
automatically — never hand-edit `project.pbxproj` to add a file.

Build check:

```
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
  xcodebuild -scheme WorkoutTracker -destination 'platform=iOS Simulator,name=iPhone 17' build
```

## Architecture

- `Models/` — `Workout` → `[ExerciseEntry]` → `[WorkoutSet]`; a set's shape is
  the `SetKind` enum (`weighted` / `bodyweight` / `timed`).
- `ViewModels/WorkoutViewModel.swift` — `@Observable`, injected through
  `.environment`. `activeWorkout` is `private(set)`: views never mutate the
  model directly, they call view-model methods so every edit autosaves.
- `Persistence/JSONStore.swift` — JSON on disk.
- `Views/` — one file per screen.
- `Design/Theme.swift` — the design system. **Read this before writing UI.**

## UI rules (non-negotiable)

The app has **one fixed appearance: the "Blueprint / data lab" theme.** Dark
navy field with a faint drafting grid, cyan hairlines, monospaced type,
near-square corners. It is deliberately not a stock-iOS look.

1. **No light mode, ever.** There is no dark/light branching, no
   `@Environment(\.colorScheme)`, no `Color(.systemBackground)`, no asset-catalog
   color sets. The app is pinned with `.preferredColorScheme(.dark)` in
   `WorkoutTrackerApp`. If a color needs to exist, it is a literal in `BP.Color`.

2. **Only use tokens from `BP`.** No ad-hoc hex values, no `.font(.headline)`,
   no magic numbers for padding.
   - Color → `BP.Color.*` (`base`, `panel`, `well`, `accent`, `danger`,
     `textPrimary/Secondary/Tertiary`, `hairline`, `hairlineFaint`)
   - Type → `BP.Font.*` (`display`, `title`, `heading`, `body`, `readout`,
     `figure`, `label`, `micro`) — all monospaced
   - Spacing → `BP.Space.*` (4 / 8 / 12 / 16 / 24 / 32)
   - Corners → `BP.Radius.*` (2pt — blueprints are not rounded)
   - Surfaces → `.bpPanel()`, `.bpWell()`, `.bpScreen()`, `BPRule`
   - Small caps captions → `.bpLabel()`
   - Buttons → `.buttonStyle(.bp)` / `.bpFilled` / `.bpDestructive`
   If something genuinely isn't expressible in the tokens, **add a token** to
   `Theme.swift` rather than one-off styling a view.

3. **One accent.** Cyan carries active state, hairlines, and key numbers.
   `BP.Color.danger` is the only other hue, reserved for destructive actions.
   Do not introduce a third color without asking.

4. **Monospaced everywhere.** Numbers line up in columns; that's the aesthetic.
   Labels are uppercase with `~1.2` tracking (`.bpLabel()`).

5. **Avoid stock system chrome that leaks its own look.** Prefer `ScrollView` +
   `LazyVStack` of `.bpPanel()`s over plain `List`. When a `List` earns its keep
   (swipe actions), strip it: `.listStyle(.plain)`, `.scrollContentBackground(.hidden)`,
   `.listRowBackground(Color.clear)`, hidden separators.

6. **Must fit every iPhone, SE through Pro Max.**
   - Fonts come from *relative* text styles, so they grow with Dynamic Type —
     never hard-code point sizes.
   - No fixed-width frames on text. Use `minimumScaleFactor` + `lineLimit` on
     anything that could overflow, and flexible frames elsewhere.
   - Wide numeric rows should wrap or scale, not clip.
   - Sanity-check new screens on `iPhone SE (3rd generation)` **and**
     `iPhone 17 Pro Max` before calling them done. No SE simulator exists by
     default — create one, and delete it when finished:
     ```
     xcrun simctl create "BP-SE" \
       com.apple.CoreSimulator.SimDeviceType.iPhone-SE-3rd-generation \
       com.apple.CoreSimulator.SimRuntime.iOS-26-5
     ```
   - A grid or stack of fixed-height cards cannot suit both ends. Wrap it in
     `GeometryReader { proxy in ScrollView { content.frame(minHeight: proxy.size.height) } }`
     so it fills a tall phone and scrolls on a short one. For that measurement
     to be right the screen header has to be a `VStack` sibling, not a
     `.safeAreaInset` — see `WorkoutHistoryView`.

   To see a screen you can't reach from launch, don't add debug code: seed the
   app's container and/or temporarily flip one `@State` default, screenshot,
   then revert and re-verify with `grep`.
   ```
   C=$(xcrun simctl get_app_container <udid> CBoss.WorkoutTracker data)
   # write $C/Documents/workouts.json or active-workout.json, then relaunch
   ```
   `xcrun simctl` needs `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
   Screenshots taken right after `launch` catch a blank screen — take a throwaway
   one first, then the real one.

7. **Consistency beats novelty.** A new screen should be assemblable from
   existing components. If two screens show the same kind of thing (an exercise
   with its sets), they use the same component — e.g. `ExerciseHeader` is shared
   by the active workout and workout history.

## Working style

Ship **one step per turn** with a short explanation of what the code does and
why it's shaped that way — enough to follow the codebase, not a tutorial. Name
non-obvious tradeoffs.
