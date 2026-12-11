//
//  MeasurementLogView.swift
//  WorkoutTracker
//

import SwiftUI

/// Sheet for logging one sitting — or editing a past one. Every site is
/// listed; fill in only what you measured.
///
/// Each empty field shows your last value as its placeholder, so you can see
/// what you're comparing against while the tape is still around you. Each row
/// carries a `[?]` that opens how to take that measurement — a tape number is
/// only worth charting if it's taken the same way every time.
///
/// Edits are held here until Save, unlike Weekly Goals' live fields: a
/// sitting is one thing, and half of one saved because you closed the sheet
/// would be a confusing entry.
struct MeasurementLogView: View {

    /// `nil` logs a new sitting.
    let editing: MeasurementEntry?

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    @State private var date: Date
    @State private var text: [MeasurementSite: String]
    /// Which rows have their how-to open.
    @State private var openTips: Set<MeasurementSite> = []
    @State private var keyboardVisible = false
    @State private var confirmingDelete = false
    /// Front/side/back filenames, held like `text` until Save.
    @State private var photos: [PhotoPose: String]
    /// Owns this sheet's staged files; frees them however the sheet closes.
    @State private var staging = PhotoStagingSession()
    /// The pose the camera opens on; `nil` while it's closed.
    @State private var cameraPose: PhotoPose?

    init(editing: MeasurementEntry? = nil) {
        self.editing = editing
        _date = State(initialValue: editing?.date ?? .now)
        var text: [MeasurementSite: String] = [:]
        for site in MeasurementSite.allCases {
            if let value = editing?.value(for: site) { text[site] = site.format(value) }
        }
        _text = State(initialValue: text)
        var photos: [PhotoPose: String] = [:]
        for pose in PhotoPose.allCases {
            if let name = editing?.photo(for: pose) { photos[pose] = name }
        }
        _photos = State(initialValue: photos)
    }

    /// What Save would store.
    private var draft: MeasurementEntry {
        var entry = MeasurementEntry(id: editing?.id ?? UUID(), date: date)
        for site in MeasurementSite.allCases {
            entry.set(text[site].flatMap(MeasurementFieldText.value), for: site)
        }
        for pose in PhotoPose.allCases {
            entry.setPhoto(photos[pose], for: pose)
        }
        return entry
    }

    /// Fields with a number that the range check would drop — a typo like a
    /// 0 waist. Flagged rather than silently lost on Save.
    private var rejected: [MeasurementSite] {
        MeasurementSite.allCases.filter { site in
            guard let value = text[site].flatMap(MeasurementFieldText.value) else { return false }
            return !site.validRange.contains(value)
        }
    }

    private var canSave: Bool {
        rejected.isEmpty && (!draft.isEmpty || editing != nil)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                // A plain VStack: a lazy one releases the focused field when
                // the keyboard shrinks the viewport, dropping focus.
                VStack(alignment: .leading, spacing: BP.Space.lg) {
                    MeasurementDateStepper(date: $date)
                    PhotoSlots(photos: $photos,
                               onCamera: { cameraPose = $0 },
                               onStaged: { staging.add($0) })
                    ForEach(MeasurementSite.Group.allCases) { group in
                        section(group)
                    }
                    if editing != nil {
                        Button("Delete Entry") { confirmingDelete = true }
                            .buttonStyle(.bpDestructive)
                    }
                }
                .padding(.horizontal, BP.Space.lg)
                .padding(.vertical, BP.Space.md)
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !keyboardVisible { saveBar }
            }
            .trackingKeyboard($keyboardVisible)
            .fullScreenCover(item: $cameraPose) { pose in
                PhotoCameraView(
                    startPose: pose,
                    filled: Set(photos.keys),
                    ghostFor: { [measurements = vm.measurements, date, id = editing?.id] pose in
                        measurements.latestPhoto(pose, before: date, excluding: id)
                    },
                    onStaged: { staging.add($0) },
                    onUse: { pose, name in photos[pose] = name })
            }
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
            .bpConfirm(
                "Delete this entry?",
                message: "Every measurement from \(date.formatted(date: .abbreviated, time: .omitted)) goes with it.",
                confirm: "Delete",
                cancel: "Keep",
                isPresented: $confirmingDelete
            ) { [id = editing?.id] in
                if let id { vm.deleteMeasurement(id: id) }
                dismiss()
            }
        }
        .presentationBackground(BP.Color.base)
    }

    // MARK: - Header

    private var header: some View {
        BPHeader(title: editing == nil ? "Log Measurements" : "Edit Entry",
                 subtitle: subtitle) {
            Button { dismiss() } label: {
                Text("[X]")
                    .font(BP.Font.readout)
                    .foregroundStyle(BP.Color.textSecondary)
                    .padding(.leading, BP.Space.sm)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    private var subtitle: String {
        let count = draft.values.count
        let photoCount = draft.photoFilenames.count
        var parts: [String] = []
        if count > 0 { parts.append("\(count) measured") }
        if photoCount > 0 { parts.append("\(photoCount) photo\(photoCount == 1 ? "" : "s")") }
        return parts.isEmpty ? "Fill in only what you measured" : parts.joined(separator: " · ")
    }

    // MARK: - Sections

    private func section(_ group: MeasurementSite.Group) -> some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text(group.title).bpLabel()
            if group != .body {
                Text(MeasurementSite.tapeHowTo)
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: 0) {
                ForEach(Array(group.sites.enumerated()), id: \.element) { index, site in
                    if index > 0 { BPRule(faint: true) }
                    row(site)
                }
            }
            .bpPanel(padding: BP.Space.sm)
        }
    }

    private func row(_ site: MeasurementSite) -> some View {
        let tipOpen = openTips.contains(site)

        return VStack(alignment: .leading, spacing: BP.Space.xs) {
            HStack(spacing: BP.Space.sm) {
                Button {
                    withAnimation(.snappy(duration: 0.2)) {
                        if tipOpen { openTips.remove(site) } else { openTips.insert(site) }
                    }
                } label: {
                    HStack(spacing: BP.Space.xs) {
                        Text(site.title)
                            .font(BP.Font.heading)
                            .foregroundStyle(BP.Color.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                        Text("[?]")
                            .font(BP.Font.micro)
                            .foregroundStyle(tipOpen ? BP.Color.accent : BP.Color.textTertiary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)

                Spacer(minLength: BP.Space.sm)

                field(site)
            }

            if site == .bodyFat { bodyFatNote }

            if rejected.contains(site) {
                Text("Out of range — check the number")
                    .bpLabel(BP.Color.textSecondary)
            }

            if tipOpen {
                Text(site.howTo)
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.vertical, BP.Space.sm)
    }

    private func field(_ site: MeasurementSite) -> some View {
        let binding = Binding(
            get: { text[site] ?? "" },
            set: { typed in
                let clean = MeasurementFieldText.sanitized(typed, maxWholeDigits: site.maxWholeDigits)
                text[site] = clean.isEmpty ? nil : clean
            })
        let placeholder = vm.measurements
            .filter { $0.id != editing?.id }
            .latest(site)
            .map { site.format($0.value) } ?? "—"

        return HStack(spacing: BP.Space.xs) {
            TextField("", text: binding,
                      prompt: Text(placeholder).foregroundColor(BP.Color.textTertiary))
                .keyboardType(.decimalPad)
                // Fixed like a set row's weight field, so the column of
                // numbers lines up down the panel.
                .bpField(width: 72)
                .lineLimit(1)
            // Padded to two characters: monospaced, so `%` lines up with `lb`.
            Text(site.unit.label.padding(toLength: 2, withPad: " ", startingAt: 0))
                .bpLabel(BP.Color.textTertiary)
        }
    }

    /// Live: shows the estimate this sitting would get if body fat is left
    /// blank, or what's missing for one — so the formula isn't a black box.
    @ViewBuilder
    private var bodyFatNote: some View {
        if text[.bodyFat] == nil {
            let note: String = {
                if !vm.profile.isComplete { return "Set sex and height on Measurements to estimate" }
                if case .estimated(let value)? = draft.bodyFat(profile: vm.profile) {
                    return "Blank → EST \(MeasurementSite.bodyFat.readout(value)) from this tape"
                }
                return vm.profile.sex == .female
                    ? "Blank → estimated once neck, waist and hips are in"
                    : "Blank → estimated once neck and waist are in"
            }()
            Text(note).bpLabel(BP.Color.textTertiary)
        }
    }

    // MARK: - Save

    private var saveBar: some View {
        VStack(spacing: 0) {
            BPRule()
            Button(editing == nil ? "Save Measurements" : "Save Changes") {
                vm.saveMeasurement(draft)
                staging.settle()
                dismiss()
            }
            .buttonStyle(canSave ? .bpFilled : .bp)
            .disabled(!canSave)
            .opacity(canSave ? 1 : 0.5)
            .padding(.horizontal, BP.Space.lg)
            .padding(.top, BP.Space.md)
        }
        .background(BP.Color.base.opacity(0.97).ignoresSafeArea(edges: .bottom))
    }
}

/// `[<<] [<]  NOV 29 2026  [>] [>>]` — a week or a day at a time, never past
/// today. On-theme stand-in for `DatePicker`, whose compact and wheel styles
/// both bring their own SF-Pro chrome. Weeks make backfilling a month a few
/// taps; that's as far back as anyone logs from memory.
struct MeasurementDateStepper: View {
    @Binding var date: Date

    var body: some View {
        let today = Calendar.current.startOfDay(for: .now)
        let day = Calendar.current.startOfDay(for: date)

        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Date").bpLabel()
            HStack(spacing: BP.Space.sm) {
                step("[<<]", days: -7, enabled: true)
                step("[<]", days: -1, enabled: true)
                Spacer(minLength: 0)
                VStack(spacing: 2) {
                    Text(date.formatted(.dateTime.month(.abbreviated).day().year()))
                        .font(BP.Font.readout)
                        .textCase(.uppercase)
                        .foregroundStyle(BP.Color.textPrimary)
                    Text(date.bpDaysAgo).bpLabel(BP.Color.textTertiary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                Spacer(minLength: 0)
                step("[>]", days: 1, enabled: day < today)
                step("[>>]", days: 7, enabled: day < today)
            }
            .bpWell()
        }
    }

    private func step(_ glyph: String, days: Int, enabled: Bool) -> some View {
        Button {
            let moved = Calendar.current.date(byAdding: .day, value: days, to: date) ?? date
            // Forward stops at today rather than refusing the whole week.
            date = min(moved, .now)
        } label: {
            Text(glyph)
                .font(BP.Font.readout)
                .foregroundStyle(enabled ? BP.Color.accent : BP.Color.textTertiary)
                .lineLimit(1)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

#Preview {
    MeasurementLogView()
        .environment(WorkoutViewModel())
}
