//
//  PhotoCompareView.swift
//  WorkoutTracker
//

import SwiftUI

/// Two dates' photos of one pose, side by side, with the days between them
/// and the weight change if both days logged one.
///
/// Opens on the first and latest photos of the pose. `first` / `second` can
/// be passed in to open on a specific pair — that's the hook diet-phase
/// presets (start vs end of a cut…) will use: a preset is just two entry ids.
struct PhotoCompareView: View {

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    @State private var pose: PhotoPose
    @State private var firstID: UUID?
    @State private var secondID: UUID?
    @State private var picking: Side?
    @State private var viewing: ViewedPhoto?

    enum Side: Identifiable {
        case first, second
        var id: Self { self }
    }

    init(pose: PhotoPose, first: UUID?, second: UUID?) {
        _pose = State(initialValue: pose)
        _firstID = State(initialValue: first)
        _secondID = State(initialValue: second)
    }

    /// The pair on screen. A chosen entry stands only while it has this pose;
    /// otherwise that side falls back to the default pair's.
    private var pair: (MeasurementEntry, MeasurementEntry)? {
        guard let fallback = vm.measurements.defaultComparePair(pose) else { return nil }
        let candidates = vm.measurements.entries(with: pose)
        let a = candidates.first { $0.id == firstID } ?? fallback.0
        let b = candidates.first { $0.id == secondID } ?? fallback.1
        return (a, b)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: BP.Space.lg) {
                BPSegmented(options: PhotoPose.allCases.map { ($0, $0.title) }, selection: $pose)
                presetRow
                if let pair {
                    columns(pair.0, pair.1)
                    summary(pair.0, pair.1)
                } else {
                    notEnough
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "Compare",
                     subtitle: "\(pose.title) · tap a date to change it",
                     onBack: { dismiss() }) {
                EmptyView()
            }
        }
        .sheet(item: $picking) { side in
            PhotoDayPicker(pose: pose,
                           entries: vm.measurements.entries(with: pose),
                           selected: side == .first ? pair?.0.id : pair?.1.id) { id in
                if side == .first { firstID = id } else { secondID = id }
            }
        }
        .fullScreenCover(item: $viewing) { PhotoViewer(filename: $0.filename, title: $0.title) }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - Diet presets

    /// One-tap pairs from the diet timeline (`comparePresets`). The one
    /// matching what's on screen is lit. Hidden until a diet is set and a
    /// pair resolves for this pose.
    @ViewBuilder
    private var presetRow: some View {
        let presets = vm.measurements.comparePresets(pose, timeline: vm.goals.dietTimeline)
        if !presets.isEmpty {
            BPFlow(spacing: BP.Space.sm) {
                ForEach(presets) { preset in
                    BPChip(label: preset.title,
                           isActive: pair.map { $0.0.id == preset.first && $0.1.id == preset.second } ?? false) {
                        firstID = preset.first
                        secondID = preset.second
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Columns

    private func columns(_ a: MeasurementEntry, _ b: MeasurementEntry) -> some View {
        HStack(alignment: .top, spacing: BP.Space.sm) {
            column(a, side: .first)
            column(b, side: .second)
        }
    }

    private func column(_ entry: MeasurementEntry, side: Side) -> some View {
        VStack(spacing: BP.Space.sm) {
            Button {
                if let name = entry.photo(for: pose) {
                    viewing = ViewedPhoto(filename: name,
                                          title: "\(pose.title) · \(dateText(entry))")
                }
            } label: {
                PhotoThumbnail(filename: entry.photo(for: pose),
                               caption: side == .first ? "THEN" : "NOW",
                               emptyGlyph: "—",
                               maxPixel: BP.Photo.thumbnailPixels * 2)
            }
            .buttonStyle(.plain)

            Button { picking = side } label: {
                HStack(spacing: BP.Space.xs) {
                    Text(dateText(entry))
                    Text("▾")
                }
                .font(BP.Font.readout)
                .foregroundStyle(BP.Color.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(maxWidth: .infinity)
                .bpWell()
                .contentShape(.rect)
            }
            .buttonStyle(.plain)

            Text(entry.value(for: .weight).map { MeasurementSite.weight.readout($0).uppercased() } ?? "— LB")
                .font(BP.Font.readout)
                .foregroundStyle(BP.Color.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private func dateText(_ entry: MeasurementEntry) -> String {
        entry.date.formatted(.dateTime.month(.abbreviated).day().year()).uppercased()
    }

    // MARK: - Summary

    private func summary(_ a: MeasurementEntry, _ b: MeasurementEntry) -> some View {
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day],
                                           from: calendar.startOfDay(for: a.date),
                                           to: calendar.startOfDay(for: b.date)).day ?? 0
        let weightChange: String? = {
            guard let wa = a.value(for: .weight), let wb = b.value(for: .weight) else { return nil }
            return "\(MeasurementSite.weight.change(wb - wa)) LB"
        }()

        return HStack(spacing: BP.Space.lg) {
            figure(days == 0 ? "SAME DAY" : "\(days > 0 ? "+" : "−")\(abs(days))", label: "Days apart")
            if let weightChange {
                figure(weightChange, label: "Weight")
            }
        }
        .frame(maxWidth: .infinity)
        .bpPanel()
    }

    private func figure(_ value: String, label: String) -> some View {
        VStack(spacing: BP.Space.xs) {
            Text(value)
                .font(BP.Font.title)
                .foregroundStyle(BP.Color.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(label).bpLabel(BP.Color.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }

    private var notEnough: some View {
        let count = vm.measurements.entries(with: pose).count
        return VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Need two \(pose.title.lowercased()) photos").bpLabel(BP.Color.accent)
            Text(count == 0
                 ? "No \(pose.title.lowercased()) photos yet. Add one when you log measurements."
                 : "You have one. Take another on a later day to compare.")
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
    }
}

/// Sheet listing every entry with a photo of the pose, newest first.
private struct PhotoDayPicker: View {
    let pose: PhotoPose
    let entries: [MeasurementEntry]
    let selected: UUID?
    let onPick: (UUID) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            LazyVStack(spacing: BP.Space.sm) {
                ForEach(entries) { entry in
                    Button {
                        onPick(entry.id)
                        dismiss()
                    } label: {
                        HStack(spacing: BP.Space.md) {
                            PhotoThumbnail(filename: entry.photo(for: pose),
                                           highlighted: entry.id == selected)
                                .frame(maxWidth: 56)
                            VStack(alignment: .leading, spacing: BP.Space.xs) {
                                Text(entry.date.formatted(.dateTime.month(.abbreviated).day().year()))
                                    .textCase(.uppercase)
                                    .font(BP.Font.readout)
                                    .foregroundStyle(entry.id == selected ? BP.Color.accent : BP.Color.textPrimary)
                                Text(entry.date.bpAge())
                                    .bpLabel(BP.Color.textTertiary)
                            }
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                            Spacer(minLength: 0)
                        }
                        .bpWell()
                        .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(BP.Space.lg)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "Pick a day", subtitle: "\(pose.title) photos · newest first") {
                Button { dismiss() } label: {
                    Text("[X]")
                        .font(BP.Font.readout)
                        .foregroundStyle(BP.Color.textSecondary)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .bpScreen()
        .presentationBackground(BP.Color.base)
    }
}
