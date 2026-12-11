# Progress Photos — Design

Date: 2026-12-10 · Status: approved by Cem 2026-12-10 (he tests on device once all steps are done)

## Intent

Tape and scale numbers miss what a mirror shows. Progress photos — front,
side, back — let Cem see change over months by putting two dates side by
side. A photo is only worth comparing if it's taken the same way every time
(same reasoning as the tape's `[?]` how-to), so the camera is built to make
repeat shots line up.

## Goals

- Front / side / back slots on a `MeasurementEntry`. A photos-only entry is valid.
- Add a photo from a **custom camera** (ghost overlay of the last photo of that
  pose, self-timer, front/rear) or from the photo library (`PhotosPicker`).
- A Photos screen off Measurements: a photo-day calendar of its own, and a
  two-date side-by-side compare.
- Optionally also save camera shots to the iOS camera roll.

## Non-goals

- Photos on the training calendar, History tiles, Goals or charts.
- A named album in the Photos app (needs full-library permission — see Approaches).
- Pinch-zoom, slider/overlay "wipe" compare, cropping, filters, body-part tagging.
- Cloud sync beyond whatever iOS device backup already does.

## Anti-goals

- Stock iOS camera chrome — the camera wears the Blueprint theme.
- Orphaned image files piling up in Documents.
- A half-finished sitting being saved because the sheet was closed: photos
  taken in an unsaved sheet must not end up in an entry, or linger on disk.

## Approaches

**Where a photo session starts**
- **A. Inside Log Measurements (picked).** A Photos section with three slots in
  `MeasurementLogView`. One sitting = one entry, one place to add/replace/delete.
- B. A separate "Take Photos" flow from the Photos screen. One tap faster for a
  photos-only day, but a second way to create entries means a silent merge into
  today's existing entry — rejected for that.

**Camera**
- **Custom AVFoundation camera with ghost overlay (picked)**, over the stock
  `UIImagePickerController` — the stock picker can't show a ghost, so framing
  drifts between dates; and it leaks stock chrome.

**Copy to Photos app**
- **Camera roll, add-only permission (picked).** Easy, mild permission prompt.
- Named album — needs full read/write library access, a much scarier prompt. Not built.

## Decided (by Cem)

- Slots: front, side, back inside `MeasurementEntry`; photo-only entries allowed.
- Camera + PhotosPicker. Files live in the app's Documents; JSON stores filenames only.
- Photos-app copy only if easy → camera roll, behind a toggle.
- Side-by-side compare of two dates.
- Photo days get their own calendar, never marked on the training calendar.
- Custom camera with ghost overlay (B). Session starts in the log sheet (A).

## Design

### Model

- `enum PhotoPose: String, CaseIterable, Codable { case front, side, back }`.
- `MeasurementEntry.photos: [String: String]` — pose rawValue → filename, keyed
  by string for the same unknown-key tolerance as `values`. Decoded with
  `decodeIfPresent ?? [:]`, so existing `measurements.json` loads unchanged.
  Accessors `photo(for:)` / `setPhoto(_:for:)`.
- `isEmpty` becomes `values.isEmpty && photos.isEmpty`, so a photos-only entry saves.
- `Collection<MeasurementEntry>` helpers: `photoDays` (entries with ≥1 photo,
  by day), `latestPhoto(_ pose:, before date:)` for the ghost.

### Files — `Persistence/PhotoStore.swift`

- Stored at `Documents/photos/<uuid>.jpg`. *(builder's call)* Downscaled to a
  2048 px long edge, JPEG quality 0.8 (~300–500 KB each).
- **Staging:** a photo taken or picked in the log sheet is written to
  `tmp/photo-staging/` first. On Save, staged files the draft references move
  into `photos/`; files the edited entry no longer references (replaced or
  removed) are deleted. On cancel, staged files are deleted. Nothing in
  `photos/` changes until Save — matches the sheet's "held until Save" rule.
- Deleting an entry deletes its files.
- On launch, a sweep deletes any file in `photos/` that no entry references
  (crash between move and JSON write, etc.) and clears the staging folder.
- Display images are downsampled with ImageIO to the size shown, cached in an
  `NSCache` — never a full-size decode for a thumbnail.
- Stored un-mirrored (true orientation) whichever camera took it.

### Log sheet — Photos section

```
PHOTOS
┌──────┐ ┌──────┐ ┌──────┐
│ FRNT │ │ SIDE │ │ BACK │
│  +   │ │  +   │ │  +   │
└──────┘ └──────┘ └──────┘
```

- Sits under the date stepper. Three equal flexible-width slots, fixed portrait
  aspect ratio (3:4), `.bpWell()` styling, pose `.bpLabel()`.
- Empty slot tap → choice: `Camera` / `Library`. Filled slot tap → `Retake`,
  `Replace from Library`, `Remove`.
- Entries list summary gains `· 3 PHOTOS`.

### Camera — `Views/PhotoCameraView.swift` (full-screen cover)

- AVFoundation capture session; rear camera default, `[FLIP]` toggles front.
  Front preview is mirrored, and so is its ghost, so what you line up with is
  what you see.
- **Ghost:** the most recent photo of the current pose from an entry dated
  before this one, at ~30 % opacity, aspect-filled like the preview. `[GHOST]`
  toggle (persisted, default on). No previous photo → no ghost, and a short
  micro line says so.
- **Timer:** `OFF / 3S / 10S` chips (persisted). Countdown shown large in
  `BP.Font.display`, accent colour.
- **Auto-advance:** after a shot, a review frame (`[RETAKE]` / `[USE]`). USE
  fills the slot and moves to the next *empty* pose ("NEXT: SIDE"); after the
  last empty one it closes. `[DONE]` closes at any time.
- Blueprint chrome: hairline frame, monospaced labels, pose stamp top-left,
  `BP` buttons. No stock controls.
- No camera available (simulator) or permission denied → a well explaining why,
  with Library as the way forward (and a Settings link on denial).
- `[ ] SAVE TO PHOTOS` toggle (persisted, default off). When on, each USE'd
  camera shot is also added to the camera roll via add-only `PHPhotoLibrary`
  access. Library picks are never re-copied.
- Info.plist keys via build settings (`INFOPLIST_KEY_NSCameraUsageDescription`,
  `INFOPLIST_KEY_NSPhotoLibraryAddUsageDescription`) — a build-setting edit
  in `project.pbxproj`, not a file add, so it's within the CLAUDE.md rule.

### Photos screen — `Views/ProgressPhotosView.swift`

Reached from a new **Photos** panel on `MeasurementsView` (between Profile and
the site sections): `PHOTOS · 12 DAYS · LAST 9D AGO  [OPEN]`.

- **Month calendar** of photo days only. Paging and grid follow
  `CalendarView`'s shape (one month, `[<]` `[>]`). A photo day is marked with
  an accent hairline outline and a micro `3` (poses taken) — interface state,
  not a trace hue, so no data-colour rules are touched.
- Tapping a day shows that entry's three thumbnails underneath; tapping one
  opens it full-screen.
- **`[COMPARE]`** → compare screen.

### Compare — `Views/PhotoCompareView.swift`

```
[ FRONT | SIDE | BACK ]
┌─────────┐ ┌─────────┐
│         │ │         │
│  MAR 3  │ │  DEC 9  │
└─────────┘ └─────────┘
MAR 3 2026    DEC 9 2026
182.4 LB      176.0 LB
      +281 DAYS
```

- `BPSegmented` pose picker. Two equal columns, 3:4 frames.
- Opens on the oldest vs newest photo days that have the chosen pose. Each date
  is a button opening a sheet listing photo days to pick from.
- Under each: date and, if that entry logged it, body weight. Between them the
  day gap. A missing pose on a chosen date shows an empty well, not a crash.
- Must fit SE → Pro Max: columns flex, text scales.

## Build order (one step per turn)

1. Model + `PhotoStore` (staging, commit-on-save, delete, sweep) + tests.
2. Log sheet Photos section with the Library path (testable in the simulator).
3. Custom camera: preview, capture, flip, ghost, timer, auto-advance, Info.plist keys.
4. Save-to-camera-roll toggle.
5. Photos panel on Measurements + Photos screen calendar + day panel.
6. Compare screen.

## Later — phase presets on Compare (needs Diet phase)

Cem wants one-tap compares tied to the diet-phase timeline (built after photos):
start vs end of a cut, start vs end of a bulk, end of cut vs end of bulk, and
anything else that makes sense (e.g. start of cut vs end of the next bulk, this
cut's start vs last cut's start). "Start/end of a phase" = the nearest photo day
to that boundary that has the chosen pose. Build Compare (step 6) so its two
dates can be set from outside — a preset is then just a pair of dates.

## Left to the builder

Exact JPEG size/quality, cache limits, review-frame layout, the micro copy, and
how the day-picker sheet lists days (newest first is the default).
