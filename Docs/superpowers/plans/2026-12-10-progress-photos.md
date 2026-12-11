# Progress Photos Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Front/side/back progress photos on measurement entries, taken with a ghost-overlay camera or picked from the library, browsed on a photo calendar and compared side by side.

**Architecture:** `MeasurementEntry` gains a pose→filename map; a `PhotoStore` owns the JPEG files (staging folder until Save, then `Documents/photos/`). The log sheet gets three slots that open a custom AVFoundation camera or `PhotosPicker`. A Photos screen off Measurements shows a photo-only month calendar and a two-date compare.

**Tech Stack:** SwiftUI, AVFoundation, PhotosUI (`PhotosPicker`), Photos (`PHPhotoLibrary`, add-only), ImageIO, Swift Testing.

**Spec:** `Docs/superpowers/specs/2026-12-10-progress-photos-design.md`

## Global Constraints

- CLAUDE.md UI rules: only `BP` tokens, monospaced, no light mode, no stock chrome, fits iPhone SE → Pro Max, no fixed-width frames on text.
- New `.swift` files go under `WorkoutTracker/` (synced groups) — never add files in `project.pbxproj`. Info.plist keys are build settings (`INFOPLIST_KEY_*`) in both Debug and Release configs of the app target.
- Photos: long edge ≤ 2048 px, JPEG quality 0.8, stored un-mirrored, filename `<UUID>.jpg`.
- Files: `Documents/photos/` (committed) and `tmp/photo-staging/` (unsaved sheet).
- One task per turn (CLAUDE.md); after a task builds, hand Cem the tests to run and what to tap (memory: user runs tests). Camera tasks are verified on Cem's phone at the end.
- Compare screen must accept its two dates from outside (future diet-phase presets).

## Review Focus

1. Closing the log sheet after taking/picking photos → staged files are deleted, the edited entry's existing photos are untouched. (Task 2 test `discardRemovesOnlyStagedFiles`.)
2. Replacing or removing a photo, then saving → the old file is deleted from `photos/`; then cancelling instead → nothing deleted. (Task 2 test `commitDeletesDroppedFiles`.)
3. Library pick that ImageIO can't decode (corrupt data) → `stage` throws, slot stays empty, sheet shows a line, no crash. (Task 2 test `stageRejectsUndecodableData`.)
4. Entry date edited so another entry is "after" it → ghost comes from the newest entry dated *before* this one, never from itself. (Task 1 test `latestPhotoSkipsSelfAndLaterEntries`.)
5. Compare with fewer than two photo days for a pose → no default pair, screen says what's missing. (Task 6 test `defaultPairNeedsTwoDays`.)

---

### Task 1: Photo model on `MeasurementEntry`

**Files:**
- Modify: `WorkoutTracker/Models/Measurements.swift`
- Test: `WorkoutTrackerTests/MeasurementsTests.swift`

**Interfaces:**
- Produces:
  - `enum PhotoPose: String, CaseIterable, Codable, Identifiable { case front, side, back }` with `title` (`"Front"`, `"Side"`, `"Back"`) and `short` (`"FRNT"`, `"SIDE"`, `"BACK"`).
  - `MeasurementEntry.photos: [String: String]` (`private(set)`, coded key `photos`, `decodeIfPresent ?? [:]`, unknown pose keys dropped on decode).
  - `MeasurementEntry.photo(for: PhotoPose) -> String?`, `mutating setPhoto(_ filename: String?, for: PhotoPose)`, `var photoFilenames: Set<String>`, `var hasPhotos: Bool`.
  - `isEmpty` → `values.isEmpty && photos.isEmpty`.
  - `extension Collection<MeasurementEntry>`: `func latestPhoto(_ pose: PhotoPose, before date: Date, excluding id: UUID?) -> String?`.

- [ ] **Step 1: Write failing tests**
  - `oldFilesWithoutPhotosStillDecode`: decode an entry JSON with no `photos` key → `photos.isEmpty`, values intact.
  - `photosRoundTripAndUnknownPosesAreDropped`: JSON with `"photos":{"front":"a.jpg","elbow":"b.jpg"}` → `photo(for: .front) == "a.jpg"`, `photoFilenames == ["a.jpg"]`; re-encode/decode equal.
  - `photoOnlyEntryIsNotEmpty`: entry with only `setPhoto("a.jpg", for: .side)` → `!isEmpty`; `setPhoto(nil, for: .side)` → `isEmpty`.
  - `latestPhotoSkipsSelfAndLaterEntries`: entries A (Jan 1, front a), B (Feb 1, front b), C (Mar 1, front c, id = self). `latestPhoto(.front, before: Feb 15, excluding: C.id) == "b"`; `before: Jan 15` → `"a"`; `before: Mar 2, excluding: C.id` → `"b"`; no front photos → `nil`.
- [ ] **Step 2: Run `MeasurementsTests` — expect compile failure.**
- [ ] **Step 3: Implement the interfaces above.**
- [ ] **Step 4: Build check; Cem runs `MeasurementsTests` — all pass.**
- [ ] **Step 5: Commit** `feat: photo slots on measurement entries`.

### Task 2: `PhotoStore` files + view-model wiring

**Files:**
- Create: `WorkoutTracker/Persistence/PhotoStore.swift`
- Modify: `WorkoutTracker/ViewModels/WorkoutViewModel.swift` (`init`, `saveMeasurement`, `deleteMeasurement`)
- Test: `WorkoutTrackerTests/PhotoStoreTests.swift`

**Interfaces:**
- Consumes: Task 1's `photoFilenames`.
- Produces (`final class PhotoStore`, `@MainActor` not required):
  - `init(photosDirectory: URL, stagingDirectory: URL)`; `static let shared` using `URL.documentsDirectory/photos` and `URL.temporaryDirectory/photo-staging`. Creates both directories lazily.
  - `static func normalizedJPEG(from data: Data, maxPixel: Int = 2048) -> Data?` — ImageIO `CGImageSourceCreateThumbnailAtIndex` with `kCGImageSourceCreateThumbnailWithTransform` (bakes in EXIF orientation) + `CGImageDestination` JPEG at 0.8.
  - `func stage(_ data: Data) throws -> String` — normalizes, writes `<UUID>.jpg` to staging; throws `PhotoStore.Error.undecodable` if normalization fails.
  - `func url(for filename: String) -> URL?` — staging first, then photos; `nil` if neither exists.
  - `func commit(_ new: MeasurementEntry, replacing old: MeasurementEntry?)` — moves `new` filenames found in staging into photos; deletes `old.photoFilenames - new.photoFilenames` from photos.
  - `func discard(_ filenames: Set<String>)` — deletes those names from **staging only**.
  - `func delete(_ entry: MeasurementEntry)` — deletes its files from photos.
  - `func sweep(keeping: Set<String>)` — removes every photos file not in `keeping`; empties staging.
  - `WorkoutViewModel.photoStore: PhotoStore` (default `.shared`); `init` calls `sweep(keeping:)` with all entries' filenames after loading; `saveMeasurement` calls `commit` (with the previous entry of that id, if any) **before** writing JSON; `deleteMeasurement` calls `delete`.

- [ ] **Step 1: Write failing tests** (each uses fresh temp directories; a tiny PNG made with `UIGraphicsImageRenderer` as input data)
  - `stageWritesNormalizedJPEG`: 4000×3000 input → staged file exists in staging, decodes with long edge 2048.
  - `stageRejectsUndecodableData`: `Data("nope".utf8)` → throws, staging empty.
  - `commitMovesStagedFilesIntoPhotos`: stage → entry with that name → `commit(entry, replacing: nil)` → file in photos, not staging.
  - `commitDeletesDroppedFiles`: old entry with committed `a`, new entry with staged `b` in the same slot → after commit `a` gone, `b` in photos.
  - `discardRemovesOnlyStagedFiles`: committed `a`, staged `b`; `discard(["a","b"])` → `a` still in photos, `b` gone.
  - `sweepRemovesUnreferencedAndClearsStaging`: photos `a`,`x`; staging `s`; `sweep(keeping: ["a"])` → only `a` left anywhere.
- [ ] **Step 2: Run — expect compile failure.**
- [ ] **Step 3: Implement `PhotoStore` and the view-model calls.**
- [ ] **Step 4: Build check; Cem runs `PhotoStoreTests` + `MeasurementsTests`.**
- [ ] **Step 5: Commit** `feat: PhotoStore with staging and cleanup`.

### Task 3: Log sheet Photos section (library path)

**Files:**
- Create: `WorkoutTracker/Views/PhotoSlots.swift` (`PhotoSlots` row of three, `PhotoThumbnail`)
- Create: `WorkoutTracker/Design/PhotoImageCache.swift` (`NSCache`-backed downsampled `UIImage` loader)
- Modify: `WorkoutTracker/Views/MeasurementLogView.swift`, `WorkoutTracker/Views/MeasurementsView.swift` (summary)
- Modify: `WorkoutTracker/Design/Theme.swift` only if a token is missing (e.g. `BP.Ratio.photo = 3.0/4.0`)

**Interfaces:**
- Consumes: `PhotoStore.stage/url/discard`, `MeasurementEntry.photo/setPhoto`.
- Produces:
  - `PhotoImageCache.shared.image(for url: URL, maxPixel: CGFloat) -> UIImage?` (key = path + size).
  - `struct PhotoThumbnail: View { let filename: String?; let placeholder: String }` — 3:4 `.bpWell()`, aspect-fill, `+` / pose label when empty. Reused by Tasks 5–6.
  - `struct PhotoSlots: View { @Binding var photos: [PhotoPose: String]; let onCamera: (PhotoPose) -> Void; let onError: (String) -> Void }` — empty tap → `bpConfirm`-style menu `Camera` / `Library`; filled tap → `Retake` / `Replace from Library` / `Remove`.
  - Log sheet keeps `@State photos: [PhotoPose: String]`, folds them into `draft`; tracks `stagedThisSession: Set<String>`; on dismiss without Save calls `discard(stagedThisSession)`; on Save discards staged names not in the final draft. `canSave` true for photos-only draft. Subtitle counts photos too (`"6 measured · 2 photos"`).
  - Entries list summary appends `N PHOTOS`.
  - Library pick: `PhotosPicker(selection:, matching: .images)` → `loadTransferable(type: Data.self)` → `stage`. Failure → `onError("Couldn't read that photo")` shown as a `.bpLabel` line under the slots.
  - `onCamera` is a no-op stub here (Task 4 wires it); the `Camera` option is hidden until then.

- [ ] **Step 1: Implement; build check.**
- [ ] **Step 2: Simulator check** (SE + Pro Max): add 3 library photos, Save → entry shows `3 PHOTOS`; reopen, Remove one, Save; reopen, Replace one, then [X] → unchanged. Screenshot the slots on both sizes.
- [ ] **Step 3: Cem verifies the same flow; commit** `feat: photo slots in the measurement log`.

### Task 4: Ghost camera

**Files:**
- Create: `WorkoutTracker/Views/PhotoCameraView.swift` (SwiftUI screen), `WorkoutTracker/Views/CameraSession.swift` (`@Observable` AVFoundation wrapper + `UIViewRepresentable` preview layer)
- Modify: `WorkoutTracker/Views/PhotoSlots.swift`, `MeasurementLogView.swift` (full-screen cover), `WorkoutTracker.xcodeproj/project.pbxproj` (build settings only)

**Interfaces:**
- Consumes: `latestPhoto(_:before:excluding:)`, `PhotoStore.stage`, `PhotoImageCache`.
- Produces:
  - `CameraSession`: `position: AVCaptureDevice.Position` (default `.back`), `flip()`, `start()`, `stop()`, `capture() async throws -> Data`, `state: .ready / .unavailable / .denied`.
  - `PhotoCameraView(startPose: PhotoPose, filled: Set<PhotoPose>, ghostFor: (PhotoPose) -> String?, onUse: (PhotoPose, String) -> Void)` — `onUse` hands back the staged filename.
  - `@AppStorage("photo-ghost")` Bool default `true`; `@AppStorage("photo-timer")` Int in `[0, 3, 10]` default `0`.
  - Pose order for auto-advance: next pose in `PhotoPose.allCases` after the current one that's not in `filled` (wrapping once); none left → dismiss.
  - Front camera: preview and ghost mirrored; captured data flipped to un-mirrored before `stage` (`AVCaptureConnection.isVideoMirrored = false` on the photo output).
  - Info.plist build settings: `INFOPLIST_KEY_NSCameraUsageDescription = "Take progress photos for your measurements."`, `INFOPLIST_KEY_NSPhotoLibraryAddUsageDescription = "Save progress photos to your camera roll when you turn that on."`
  - Unavailable/denied: a `.bpWell()` message; denied adds `[OPEN SETTINGS]`.

- [ ] **Step 1: Implement; build check.**
- [ ] **Step 2: Simulator: camera opens to the "no camera" well (no crash); screenshot SE + Pro Max.**
- [ ] **Step 3: Commit** `feat: ghost-overlay progress camera` (device check deferred to Cem's end-to-end test).

### Task 5: Save to camera roll

**Files:**
- Modify: `WorkoutTracker/Views/PhotoCameraView.swift`, `WorkoutTracker/Persistence/PhotoStore.swift`

**Interfaces:**
- Produces: `@AppStorage("photo-save-to-library")` Bool default `false`; `PhotoStore.copyToCameraRoll(_ filename: String) async` — `PHPhotoLibrary.requestAuthorization(for: .addOnly)`, then `PHAssetCreationRequest`. Called only for camera `USE`, never library picks. Denied → toggle turns off and a micro line says why.

- [ ] **Step 1: Implement; build check.**
- [ ] **Step 2: Commit** `feat: optional copy of camera shots to the camera roll`.

### Task 6: Photos screen — panel, calendar, compare

**Files:**
- Create: `WorkoutTracker/Models/PhotoCalendar.swift`, `WorkoutTracker/Views/ProgressPhotosView.swift`, `WorkoutTracker/Views/PhotoCompareView.swift`
- Modify: `WorkoutTracker/Views/MeasurementsView.swift` (Photos panel)
- Test: `WorkoutTrackerTests/PhotoCalendarTests.swift`

**Interfaces:**
- Consumes: `hasPhotos`, `photo(for:)`, `PhotoThumbnail`, `TrainingMonth`'s grid conventions (`leadingBlanks` from locale `firstWeekday`).
- Produces:
  - `struct PhotoDay: Identifiable { let date: Date /* midnight */; let entries: [MeasurementEntry] /* newest first */ }`, `struct PhotoMonth { start, days: [PhotoDay?]-style cells, leadingBlanks, title }`.
  - `Collection<MeasurementEntry>.photoDays() -> [PhotoDay]` (oldest first), `.photoMonths(through: Date = .now) -> [PhotoMonth]` (contiguous, first photo month → current).
  - `Collection<MeasurementEntry>.defaultComparePair(_ pose: PhotoPose) -> (MeasurementEntry, MeasurementEntry)?` — oldest and newest entries holding that pose; `nil` if fewer than two.
  - `PhotoCompareView(pose: PhotoPose, first: UUID?, second: UUID?)` — `nil`s fall back to `defaultComparePair`; date buttons open a newest-first sheet of entries with that pose.
  - Panel copy: `PHOTOS · N DAYS · LAST <bpAge>` + `[OPEN]`; empty → `No photos yet — add them when you log`.
  - Calendar cell: photo day = accent hairline outline + micro pose count; tap → that day's entries' three `PhotoThumbnail`s; thumbnail tap → full-screen image, tap to close.

- [ ] **Step 1: Write failing tests**
  - `photoDaysGroupByLocalDayAndSkipNumberOnlyEntries`: two photo entries same day + one numbers-only → one `PhotoDay` with 2 entries.
  - `photoMonthsAreContiguous`: photos in Jan and Apr → months Jan…Apr (4), Feb/Mar with no photo days.
  - `defaultPairNeedsTwoDays`: one front entry → `nil`; three → (oldest, newest); side-only entries ignored for `.front`.
- [ ] **Step 2: Run — expect compile failure. Step 3: implement model + views. Step 4: build check, Cem runs `PhotoCalendarTests`.**
- [ ] **Step 5: Simulator screenshots SE + Pro Max (seed `measurements.json` + files in the app container per CLAUDE.md) of the panel, calendar and compare.**
- [ ] **Step 6: Commit** `feat: photo calendar and side-by-side compare`.

After Task 6: Cem's on-device pass over the whole feature (camera, ghost, timer, flip, camera roll copy).
