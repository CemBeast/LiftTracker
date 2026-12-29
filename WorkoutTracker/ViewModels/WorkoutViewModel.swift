//
//  WorkoutViewModel.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 7/23/26.
//

import SwiftUI
import Foundation
import Observation


// use @Observable instead of inheriting from ObservableObject as it saves everything as @Published
@Observable final class WorkoutViewModel {

    private static let historyFilename = "workouts.json"
    private static let activeFilename  = "active-workout.json"
    private static let splitsFilename  = "splits.json"
    private static let tilesFilename   = "history-tiles.json"
    private static let weeklySetsOrderFilename = "weekly-sets-order.json"
    private static let exercisesFilename = "exercises.json"
    private static let goalsFilename = "goals.json"
    private static let measurementsFilename = "measurements.json"
    private static let profileFilename = "profile.json"
    private static let templatesFilename = "templates.json"

    /// Finished workouts.
    private(set) var workouts: [Workout] = []

    /// Every split offered on the Start screen, in the order they're shown.
    /// Built-ins and custom ones live in the same array — nothing distinguishes
    /// them, which is what makes editing and reordering all of them uniform.
    private(set) var splits: [Split] = []

    /// The History grid's tiles, in the order they're shown. The set is fixed —
    /// only the order is the user's, so this is never appended to from the UI.
    private(set) var historyTiles: [HistoryTileKind] = []

    /// Weekly Sets' rows, in the order shown. Head-to-toe until the user drags
    /// one; like `historyTiles`, the set is fixed and only the order is theirs.
    private(set) var weeklySetsOrder: [MuscleGroup] = MuscleGroup.headToToe

    /// What the user is aiming at. Views read it; edits go through the
    /// `setWeekly…Goal` methods so every change is saved.
    private(set) var goals = Goals()

    /// Weigh-ins and tape sessions, oldest first. Edits go through
    /// `saveMeasurement` / `deleteMeasurement` so every change is saved.
    private(set) var measurements: [MeasurementEntry] = []

    /// The JPEGs behind `MeasurementEntry.photos`. Kept in step with the
    /// entries by `saveMeasurement` / `deleteMeasurement`.
    let photoStore = PhotoStore.shared

    /// Sex and height — what the body-fat estimate needs besides the tape.
    private(set) var profile = BodyProfile()

    /// Split days with their lifts written down, in the order they were made.
    /// Locked once created except for the name — see `Templates.swift`.
    private(set) var templates: [WorkoutTemplate] = []

    /// Lifts the user made themselves, in the order they were created. Only
    /// these are persisted — the built-in catalog ships with the app.
    private(set) var customMovements: [Movement] = []

    /// The workout being logged right now. `nil` means no session in progress —
    /// this single optional drives which screen the Workout tab shows.
    private(set) var activeWorkout: Workout?

    /// The session just finished, while its Workout Complete pop-up is up.
    /// Never saved: the workout itself already is.
    private(set) var finishedSummary: WorkoutSummary?

    /// History plus the session in progress, so the Avatar lights each set
    /// the moment it's logged instead of waiting for Finish. Exercises added
    /// but not yet logged have no sets, so they light nothing.
    ///
    /// The live session only joins once it has a set, so the Calendar doesn't
    /// fill today's square for a workout you've only opened.
    var trainedSessions: [Workout] {
        guard let activeWorkout, activeWorkout.entries.setCount > 0 else { return workouts }
        return workouts + [activeWorkout]
    }

    init() {
        // no file yet means the user has never touched the list — seed it.
        // Read first: templates below take their split from this list.
        let splits = Self.migratedSplits(
            JSONStore.load([Split].self, from: Self.splitsFilename))?.resolvingMerges ?? Split.builtIns
        self.splits = splits

        // nil means no file yet (first launch) — that's just an empty history
        // Lifts the catalog has renamed since read under their new names, and
        // splits as this build files them (`Split.resolved`: Lower is Legs,
        // built-in names are locked). Only in memory: the next save writes
        // it, and until then nothing differs.
        workouts = (JSONStore.load([Workout].self, from: Self.historyFilename) ?? [])
            .map(\.withCatalogNames.withResolvedSplit)
        // a session left over from a crash or a force-quit
        activeWorkout = JSONStore.load(Workout.self, from: Self.activeFilename)?
            .withCatalogNames.withResolvedSplit
        historyTiles = Self.reconciledTiles(
            JSONStore.load([HistoryTileKind].self, from: Self.tilesFilename))
        weeklySetsOrder = MuscleGroup.reconciledOrder(
            JSONStore.load([MuscleGroup].self, from: Self.weeklySetsOrderFilename))
        customMovements = JSONStore.load([Movement].self, from: Self.exercisesFilename) ?? []
        // Weekly Goals briefly kept an order of its own; it now shares Weekly
        // Sets'. Drop the orphaned file from builds that wrote it.
        JSONStore.remove("weekly-goals-order.json")
        goals = JSONStore.load(Goals.self, from: Self.goalsFilename) ?? Goals()
        let savedMeasurements = JSONStore.load([MeasurementEntry].self, from: Self.measurementsFilename)
        measurements = (savedMeasurements ?? [])
            .filter { !$0.isEmpty }
            .sorted { $0.date < $1.date }
        // Only sweep against a file that actually read. A measurements.json
        // that exists but failed to decode would otherwise look like "no
        // entries" and take every photo with it.
        let measurementsFile = URL.documentsDirectory.appending(path: Self.measurementsFilename)
        if savedMeasurements != nil || !FileManager.default.fileExists(atPath: measurementsFile.path) {
            photoStore.sweep(keeping: measurements.reduce(into: []) { $0.formUnion($1.photoFilenames) })
        }
        profile = JSONStore.load(BodyProfile.self, from: Self.profileFilename) ?? BodyProfile()
        // A template keeps its split's current name and groups (see
        // `updateSplit`), so one whose split resolves differently — a Lower
        // template, a renamed Push — takes the live split whole.
        templates = (JSONStore.load([WorkoutTemplate].self, from: Self.templatesFilename) ?? [])
            .map { saved in
                var template = saved.withCatalogNames
                let resolved = template.split.resolved
                if resolved != template.split {
                    template.split = splits.first { $0.id == resolved.id } ?? resolved
                }
                return template
            }
    }

    /// Hip abduction and adduction used to be filed under Glutes. A
    /// `splits.json` from before `.adductors`/`.abductors` existed would
    /// otherwise hide those machines on leg day, so every split that trained
    /// glutes gets both new groups — the same lifts stay visible as before.
    ///
    /// "Before they existed" is read off the file itself: no split mentions
    /// either group. That's not strictly one-shot — strip both from *every*
    /// split and they come back next launch — but it avoids a version flag
    /// for an edge case that only costs a re-toggle.
    private static func migratedSplits(_ saved: [Split]?) -> [Split]? {
        guard var splits = saved else { return nil }
        let added: [MuscleGroup] = [.adductors, .abductors]
        guard !splits.contains(where: { !Set($0.muscleGroups).isDisjoint(with: added) })
        else { return splits }

        for i in splits.indices where splits[i].muscleGroups.contains(.glutes) {
            let groups = Set(splits[i].muscleGroups).union(added)
            splits[i].muscleGroups = MuscleGroup.allCases.filter(groups.contains)
        }
        return splits
    }

    /// Makes a saved tile order survive the app changing underneath it: tiles
    /// this build no longer has are dropped, and tiles added since are appended
    /// rather than silently missing from the grid. A file that fails to decode
    /// at all — a tile removed in a later version — comes back as `nil` and the
    /// order simply resets to the shipping one, which is a reset, not data loss.
    private static func reconciledTiles(_ saved: [HistoryTileKind]?) -> [HistoryTileKind] {
        guard let saved else { return HistoryTileKind.allCases }

        var seen: Set<HistoryTileKind> = []
        var order = saved.filter { seen.insert($0).inserted }
        order += HistoryTileKind.allCases.filter { !seen.contains($0) }
        return order
    }

    // MARK: - Persistence

    private func saveHistory() {
        JSONStore.save(workouts, to: Self.historyFilename)
    }

    /// Called after every mutation of `activeWorkout` so an interrupted
    /// session survives the app being killed.
    private func saveActive() {
        if let activeWorkout {
            JSONStore.save(activeWorkout, to: Self.activeFilename)
        } else {
            JSONStore.remove(Self.activeFilename)
        }
    }

    private func saveSplits() {
        JSONStore.save(splits, to: Self.splitsFilename)
    }

    // MARK: - History tiles

    /// Same live-during-the-drag contract as `moveSplit`.
    func moveHistoryTile(from: Int, to: Int) {
        guard from != to,
              historyTiles.indices.contains(from),
              historyTiles.indices.contains(to)
        else { return }

        historyTiles.insert(historyTiles.remove(at: from), at: to)
        JSONStore.save(historyTiles, to: Self.tilesFilename)
    }

    // MARK: - Weekly sets order

    /// Same live-during-the-drag contract as `moveSplit`.
    func moveWeeklySetsMuscle(from: Int, to: Int) {
        guard from != to,
              weeklySetsOrder.indices.contains(from),
              weeklySetsOrder.indices.contains(to)
        else { return }

        weeklySetsOrder.insert(weeklySetsOrder.remove(at: from), at: to)
        JSONStore.save(weeklySetsOrder, to: Self.weeklySetsOrderFilename)
    }

    // MARK: - Goals

    func setWeeklySetGoal(_ sets: Double, for muscle: MuscleGroup) {
        goals.setWeeklySetGoal(sets, for: muscle)
        JSONStore.save(goals, to: Self.goalsFilename)
    }

    func setWeeklyCardioGoal(_ minutes: Double) {
        goals.setWeeklyCardioMinutes(minutes)
        JSONStore.save(goals, to: Self.goalsFilename)
    }

    /// Body weight or body fat; `nil` clears it.
    func setBodyGoal(_ target: Double?, for site: MeasurementSite) {
        goals.setBodyGoal(target, for: site)
        JSONStore.save(goals, to: Self.goalsFilename)
    }

    /// Dated now, by the app — there's no way to pass a date in.
    func switchDiet(to diet: Diet) {
        goals.switchDiet(to: diet)
        JSONStore.save(goals, to: Self.goalsFilename)
    }

    /// A body goal's progress against your measurements — body fat counts
    /// estimates, so a tape-only user still sees it move.
    func bodyGoalProgress(for site: MeasurementSite) -> BodyGoalProgress? {
        BodyGoalProgress(goal: goals.bodyGoal(for: site),
                         points: measurements.points(site, profile: profile))
    }

    // MARK: - Measurements

    /// Adds the entry, or replaces the one with its id. An entry with every
    /// field cleared is deleted — an empty sitting has nothing to chart.
    func saveMeasurement(_ entry: MeasurementEntry) {
        // Files first: if the app dies before the JSON write, the launch
        // sweep removes what nothing references; the other order could leave
        // an entry pointing at a file still in tmp.
        photoStore.commit(entry, replacing: measurements.first { $0.id == entry.id })
        measurements.removeAll { $0.id == entry.id }
        if !entry.isEmpty {
            // Re-sorted every time: editing an entry's date can move it.
            measurements.append(entry)
            measurements.sort { $0.date < $1.date }
        }
        JSONStore.save(measurements, to: Self.measurementsFilename)
    }

    func deleteMeasurement(id: MeasurementEntry.ID) {
        if let entry = measurements.first(where: { $0.id == id }) { photoStore.delete(entry) }
        measurements.removeAll { $0.id == id }
        JSONStore.save(measurements, to: Self.measurementsFilename)
    }

    func setProfile(_ profile: BodyProfile) {
        self.profile = profile
        JSONStore.save(profile, to: Self.profileFilename)
    }

    // MARK: - Custom exercises

    /// Catalog and custom lifts together, in `MuscleGroup.allCases` order —
    /// what the picker browses. A custom lift sits after the built-ins in its
    /// group, so the ones you made land at the bottom where you'd look for
    /// something you added. Cardio machines follow every muscle group;
    /// `CatalogSearch` gives them their own section.
    var library: [Movement] {
        MuscleGroup.allCases.flatMap { group in
            (MovementCatalog.all + customMovements).filter { $0.primary == group }
        } + CardioCatalog.all
    }

    /// Whether `name` is already taken by any lift, built-in or custom.
    /// Two rows called "Bench Press" in one section would be impossible to
    /// tell apart in the picker. `excluding` lets a lift being edited keep
    /// its own name, or change only its capitalisation.
    func exerciseNameExists(_ name: String, excluding id: String? = nil) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return library.contains {
            $0.id != id && $0.name.caseInsensitiveCompare(trimmed) == .orderedSame
        }
    }

    /// Whether any session — finished or in progress — has a set logged
    /// against this movement. Once one has, its set type is locked: turning
    /// "135 lb × 8" into a bodyweight set would make that history meaningless.
    func hasLoggedSets(_ movementID: String) -> Bool {
        let sessions = workouts + (activeWorkout.map { [$0] } ?? [])
        return sessions.contains { workout in
            workout.entries.contains { $0.exercise.movementID == movementID && !$0.sets.isEmpty }
        }
    }

    /// Creates a lift with no axes — one fixed exercise, so it has exactly
    /// one variant and the picker adds it without opening the configurator.
    ///
    /// The id is a UUID rather than a slug of the name. History is keyed on
    /// it, so it must survive a later rename, and it can never collide with a
    /// catalog id the app ships in a future version.
    @discardableResult
    func addCustomMovement(name: String, primary: MuscleGroup,
                           secondary: Set<MuscleGroup>, loading: LoadStyle) -> Movement? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !exerciseNameExists(trimmed) else { return nil }

        let movement = Movement(
            id: "custom-\(UUID().uuidString.lowercased())",
            name: trimmed,
            primary: primary,
            secondary: MuscleGroup.allCases.filter { $0 != primary && secondary.contains($0) },
            loading: loading,
            isCustom: true)
        customMovements.append(movement)
        saveCustomMovements()
        return movement
    }

    /// Renames a custom lift and/or changes its muscles, and pushes both into
    /// every session that logged it — the same way `updateSplit` pushes a
    /// renamed split into history.
    ///
    /// That's an exception to entries being frozen snapshots, and a safe one:
    /// a custom lift has no axes, so it has exactly one variant and the key
    /// never changes. Rewriting the snapshot only fixes the label and the
    /// muscle filing. The set type isn't a parameter at all — see
    /// `hasLoggedSets` — so recorded sets never change shape under you.
    func updateCustomMovement(_ id: String, name: String,
                              primary: MuscleGroup, secondary: Set<MuscleGroup>) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !exerciseNameExists(trimmed, excluding: id),
              let i = customMovements.firstIndex(where: { $0.id == id })
        else { return }

        customMovements[i].name = trimmed
        customMovements[i].primary = primary
        customMovements[i].secondary = MuscleGroup.allCases.filter {
            $0 != primary && secondary.contains($0)
        }
        saveCustomMovements()

        let variant = customMovements[i].defaultVariant
        if Self.relabel(id, as: variant, in: &workouts) { saveHistory() }
        if var active = activeWorkout.map({ [$0] }),
           Self.relabel(id, as: variant, in: &active) {
            activeWorkout = active[0]
            saveActive()
        }
    }

    /// Swaps every entry of `movementID` for the fresh snapshot. Returns
    /// whether anything changed, so callers only write files that need it.
    private static func relabel(_ movementID: String, as variant: Variant,
                                in sessions: inout [Workout]) -> Bool {
        var changed = false
        for w in sessions.indices {
            for e in sessions[w].entries.indices
            where sessions[w].entries[e].exercise.movementID == movementID {
                sessions[w].entries[e].exercise = variant
                changed = true
            }
        }
        return changed
    }

    /// Takes a custom lift out of the library. History is untouched — every
    /// logged entry carries its own copy, so past sessions keep the name and
    /// sets they were logged with; the lift just stops being offered.
    func deleteCustomMovement(_ id: String) {
        customMovements.removeAll { $0.id == id }
        saveCustomMovements()
    }

    private func saveCustomMovements() {
        JSONStore.save(customMovements, to: Self.exercisesFilename)
    }

    // MARK: - Splits

    /// Appends a new split to the end of the list. Groups are stored in
    /// `MuscleGroup.allCases` order so the exercise picker's sections come out
    /// in the same anatomical order for every split, custom or built-in.
    func addSplit(name: String, muscleGroups: Set<MuscleGroup>) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !muscleGroups.isEmpty else { return }

        splits.append(Split(name: trimmed,
                            muscleGroups: MuscleGroup.allCases.filter(muscleGroups.contains)))
        saveSplits()
    }

    /// Renames a split and/or changes which groups it covers.
    ///
    /// The new **name** is pushed into every finished workout that used this
    /// split, because a workout's copy is what History and the Split Mix donut
    /// label their rows with — leave it alone and renaming "Push" gives you two
    /// differently-named slices that are actually the same split. The stored
    /// **groups** are deliberately left as they were: those are a record of what
    /// that session was for, and rewriting them would retroactively lie about
    /// old training.
    ///
    /// A built-in's name is locked (see `Split.resolved`): whatever is passed,
    /// it keeps its shipping name. Its groups are still yours to change.
    func updateSplit(_ id: String, name: String, muscleGroups: Set<MuscleGroup>) {
        let trimmed = Split.builtIn(id: id)?.name ?? name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !muscleGroups.isEmpty,
              let i = splits.firstIndex(where: { $0.id == id })
        else { return }

        splits[i].name = trimmed
        splits[i].muscleGroups = MuscleGroup.allCases.filter(muscleGroups.contains)
        saveSplits()

        let renamed = workouts.indices.filter { workouts[$0].split.id == id }
        if !renamed.isEmpty {
            for j in renamed { workouts[j].split.name = trimmed }
            saveHistory()
        }

        // Templates keep the split's current name and groups: the picker in
        // their editor filters by the groups, and the Templates tab files
        // each one under its split's name.
        if templates.contains(where: { $0.split.id == id }) {
            for j in templates.indices where templates[j].split.id == id {
                templates[j].split = splits[i]
            }
            saveTemplates()
        }

        // The live session takes the groups too, not just the name: the exercise
        // picker filters by them, so a session in progress should immediately
        // offer whatever the split now covers.
        if activeWorkout?.split.id == id {
            activeWorkout?.split = splits[i]
            saveActive()
        }
    }

    /// Removes a split from the Start screen. Finished workouts are untouched —
    /// each carries its own copy, so history keeps the split's last-known name
    /// forever instead of losing the session or showing a blank.
    ///
    /// For a built-in this is *hiding*: it's gone from the grid but listed
    /// under Add Split (`hiddenBuiltIns`), and its colour stays reserved.
    func deleteSplit(_ id: String) {
        splits.removeAll { $0.id == id }
        saveSplits()
    }

    /// Built-ins hidden from the Start screen, ready to bring back.
    var hiddenBuiltIns: [Split] { splits.hiddenBuiltIns }

    /// Puts a hidden built-in back, at the end of the grid, as it shipped.
    ///
    /// Goes through `updateSplit` so history, templates and a live session
    /// pick up the shipping name too — otherwise a split renamed before it was
    /// hidden would come back with its old sessions under the other name, and
    /// Split Mix labels rows from those.
    func restoreSplit(_ id: String) {
        guard let builtIn = hiddenBuiltIns.first(where: { $0.id == id }) else { return }
        splits.append(builtIn)
        updateSplit(id, name: builtIn.name, muscleGroups: Set(builtIn.muscleGroups))
    }

    /// Moves a split to a new position in the Start grid.
    ///
    /// Called repeatedly *during* a drag, not once on drop, because the card's
    /// `01`/`02` index is derived from this array — reordering live is what
    /// makes the numbers renumber under your finger. That means a `splits.json`
    /// write per swap; the file is a handful of names, so the alternative
    /// (a separate commit step) would only add an API the view could forget to
    /// call.
    func moveSplit(from: Int, to: Int) {
        guard from != to,
              splits.indices.contains(from),
              splits.indices.contains(to)
        else { return }

        splits.insert(splits.remove(at: from), at: to)
        saveSplits()
    }

    // MARK: - Templates

    private func saveTemplates() {
        JSONStore.save(templates, to: Self.templatesFilename)
    }

    /// Whether another template already has this name. Two "Push A"s would
    /// be impossible to tell apart on the Templates tab or in a comparison.
    func templateNameExists(_ name: String, excluding id: UUID? = nil) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return templates.contains {
            $0.id != id && $0.name.caseInsensitiveCompare(trimmed) == .orderedSame
        }
    }

    /// Creates a template. Refused without a name, a unique name, or at least
    /// one exercise. The list is final from here — see `Templates.swift`.
    @discardableResult
    func addTemplate(name: String, split: Split, exercises: [TemplateExercise]) -> WorkoutTemplate? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !exercises.isEmpty, !templateNameExists(trimmed) else { return nil }

        let template = WorkoutTemplate(name: trimmed, split: split, exercises: exercises)
        templates.append(template)
        saveTemplates()
        return template
    }

    /// The only edit a template takes. Pushed into every session started from
    /// it, the way a split rename is, so history and comparisons don't show
    /// one template under two names.
    func renameTemplate(_ id: UUID, to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !templateNameExists(trimmed, excluding: id),
              let i = templates.firstIndex(where: { $0.id == id })
        else { return }

        templates[i].name = trimmed
        saveTemplates()

        let stamped = workouts.indices.filter { workouts[$0].template?.id == id }
        if !stamped.isEmpty {
            for j in stamped { workouts[j].template?.name = trimmed }
            saveHistory()
        }
        if activeWorkout?.template?.id == id {
            activeWorkout?.template?.name = trimmed
            saveActive()
        }
    }

    /// Takes a template off the Templates tab. Sessions started from it keep
    /// their stamp — name and exercise list — so they still know whether they
    /// followed it.
    func deleteTemplate(_ id: UUID) {
        templates.removeAll { $0.id == id }
        saveTemplates()
    }

    // MARK: - Session lifecycle

    /// Opens a session of `template`, its exercises and set rows in place.
    /// Logged on the split as it is now; a template whose split has since
    /// been deleted runs on the copy it kept.
    func startWorkout(template: WorkoutTemplate) {
        guard activeWorkout == nil else { return }
        let split = splits.first { $0.id == template.split.id } ?? template.split
        activeWorkout = template.startingWorkout(split: split)
        saveActive()
    }

    func startWorkout(split: Split) {
        guard activeWorkout == nil else { return }   // never clobber a session in progress
        activeWorkout = Workout(date: .now, split: split)
        saveActive()
    }

    /// Commits the active workout to history. Blank rows and exercises that
    /// were added but never logged are dropped, and a workout with nothing in
    /// it is discarded. Otherwise its summary goes up — see `Main`.
    func finishWorkout() {
        guard var workout = activeWorkout else { return }

        workout.dropUnlogged()
        if !workout.entries.isEmpty {
            workouts.append(workout)
            saveHistory()
            finishedSummary = WorkoutSummary(workout: workout, history: workouts)
        }

        activeWorkout = nil
        saveActive()
    }

    func closeSummary() {
        finishedSummary = nil
    }

    func cancelWorkout() {
        activeWorkout = nil
        saveActive()
    }

    // MARK: - Editing the active workout

    /// Applies an edit to the session in progress and autosaves it.
    ///
    /// The edits themselves are mutating methods on `Workout` (see
    /// `WorkoutEditing.swift`), so a past workout's edit mode can run exactly
    /// the same ones on a private draft that only reaches disk on Save.
    func editActive(_ change: (inout Workout) -> Void) {
        guard var workout = activeWorkout else { return }
        change(&workout)
        activeWorkout = workout
        saveActive()
    }

    // MARK: - History

    func delete(_ workoutID: UUID) {
        workouts.removeAll { $0.id == workoutID }
        saveHistory()
    }

    /// Commits an edited copy of a finished workout — the Save in its edit
    /// mode. Replaces the stored one by id, dropping unlogged exercises the
    /// same way `finishWorkout` does.
    ///
    /// A workout edited down to nothing is refused rather than saved empty.
    /// Save is disabled in that case anyway; this is the backstop. Deleting a
    /// workout stays an explicit action on the Recent list.
    func saveEdits(to workout: Workout) {
        var workout = workout
        workout.dropUnlogged()
        guard !workout.entries.isEmpty,
              let i = workouts.firstIndex(where: { $0.id == workout.id })
        else { return }

        workouts[i] = workout
        saveHistory()
    }

    // computed property for sorting recent workous
    var recentWorkouts: [Workout] {
        workouts.sorted { $0.date > $1.date }
    }

    /// The sets from the last time this *exact variant* was trained, for
    /// prefilling a new set. Looks at finished workouts only.
    ///
    /// Keyed on the variant rather than the movement on purpose: incline
    /// dumbbell should never prefill you with what you flat-barbell pressed.
    ///
    /// `before` is the date of the workout asking. When you edit an old
    /// session, that keeps "last time" meaning the session *before* it, not
    /// that session itself or anything you logged since.
    func lastPerformance(of exercise: Variant, before date: Date = .distantFuture) -> [WorkoutSet]? {
        workouts.lastPerformance(of: exercise, before: date)
    }
}

extension Collection<Workout> {

    /// `WorkoutViewModel.lastPerformance`, on any history — so it can be
    /// tested without a view model reading from disk.
    ///
    /// Deloads are skipped: the session after one should start from your real
    /// numbers, not the light ones. That holds even when the session asking is
    /// itself a deload — it prefills your real working weights, and you take
    /// them down from there.
    func lastPerformance(of exercise: Variant, before date: Date = .distantFuture) -> [WorkoutSet]? {
        for workout in sorted(by: { $0.date > $1.date }) where workout.date < date {
            if let entry = workout.entries.first(where: {
                $0.exercise.id == exercise.id && !$0.isDeload && !$0.sets.isEmpty
            }) {
                return entry.sets
            }
        }
        return nil
    }
}
