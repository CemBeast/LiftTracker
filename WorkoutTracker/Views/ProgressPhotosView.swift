//
//  ProgressPhotosView.swift
//  WorkoutTracker
//

import SwiftUI

/// Pushed from Measurements' Photos panel: a month calendar of photo days
/// only — the training calendar never shows them — with the picked day's
/// photos underneath, and Compare at the bottom.
///
/// Photos are added and removed in the log sheet, never here: one place to
/// change an entry, the same rule the Entries list follows.
struct ProgressPhotosView: View {

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss

    @State private var monthIndex: Int?
    @State private var selectedDay: Date?
    @State private var viewing: ViewedPhoto?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: BP.Space.xs), count: 7)

    var body: some View {
        let months = vm.measurements.photoMonths()
        let index = monthIndex ?? defaultMonthIndex(months)
        let month = months.indices.contains(index) ? months[index] : nil

        ScrollView {
            VStack(spacing: BP.Space.lg) {
                if let month {
                    pager(month: month, index: index, count: months.count)
                    grid(month)
                    selection(in: month)
                } else {
                    empty
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "Photos",
                     subtitle: "Progress photos · front, side, back",
                     onBack: { dismiss() }) {
                BPStamp(text: "\(vm.measurements.photoDays().count) DAYS")
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if month != nil { compareBar }
        }
        .fullScreenCover(item: $viewing) { PhotoViewer(filename: $0.filename, title: $0.title) }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            if selectedDay == nil { selectedDay = vm.measurements.photoDays().last?.date }
        }
    }

    /// The month of the latest photo day, so the screen opens on your last
    /// shoot rather than an empty current month.
    private func defaultMonthIndex(_ months: [PhotoMonth]) -> Int {
        guard let latest = vm.measurements.photoDays().last?.date else { return max(months.count - 1, 0) }
        return months.firstIndex { $0.days.contains { $0.date == latest } } ?? max(months.count - 1, 0)
    }

    // MARK: - Pager

    private func pager(month: PhotoMonth, index: Int, count: Int) -> some View {
        HStack(spacing: BP.Space.md) {
            step("[<]", enabled: index > 0) { page(to: index - 1) }
            VStack(spacing: 2) {
                Text(month.title)
                    .font(BP.Font.title)
                    .foregroundStyle(BP.Color.textPrimary)
                let days = month.days.count { !$0.entries.isEmpty }
                Text(days == 0 ? "No photos" : "\(days) photo day\(days == 1 ? "" : "s")")
                    .bpLabel(BP.Color.textTertiary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity)
            step("[>]", enabled: index < count - 1) { page(to: index + 1) }
        }
        .bpPanel()
    }

    private func step(_ label: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(BP.Font.title)
                .foregroundStyle(enabled ? BP.Color.accent : BP.Color.textTertiary.opacity(0.5))
                .padding(BP.Space.sm)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }

    private func page(to index: Int) {
        withAnimation(.snappy(duration: 0.25)) {
            monthIndex = index
            selectedDay = nil
        }
    }

    // MARK: - Grid

    private func grid(_ month: PhotoMonth) -> some View {
        VStack(spacing: BP.Space.sm) {
            HStack(spacing: BP.Space.xs) {
                ForEach(Array(weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                    Text(symbol)
                        .bpLabel(BP.Color.textTertiary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .frame(maxWidth: .infinity)
                }
            }
            BPRule(faint: true)
            LazyVGrid(columns: columns, spacing: BP.Space.xs) {
                ForEach(0..<month.leadingBlanks, id: \.self) { blank in
                    Color.clear
                        .aspectRatio(1, contentMode: .fit)
                        .id("blank\(blank)")
                }
                ForEach(month.days) { day in cell(day) }
            }
            .id(month.id)
        }
        .bpPanel()
    }

    /// A photo day: accent outline and how many poses it has. The accent, not
    /// a trace — "has photos" is interface state, not a category of data.
    private func cell(_ day: PhotoDay) -> some View {
        let hasPhotos = !day.entries.isEmpty
        let isSelected = selectedDay == day.date
        return Button {
            guard hasPhotos else { return }
            withAnimation(.snappy(duration: 0.2)) {
                selectedDay = isSelected ? nil : day.date
            }
        } label: {
            VStack(spacing: 0) {
                Text("\(Calendar.current.component(.day, from: day.date))")
                    .font(BP.Font.label)
                    .foregroundStyle(hasPhotos ? BP.Color.textPrimary : BP.Color.textTertiary)
                if hasPhotos {
                    Text("\(day.poseCount)")
                        .font(BP.Font.micro)
                        .foregroundStyle(BP.Color.accent)
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .background(hasPhotos ? BP.Color.accent.opacity(0.08) : BP.Color.well)
            .overlay(
                RoundedRectangle(cornerRadius: BP.Radius.control)
                    .strokeBorder(hasPhotos ? BP.Color.accent.opacity(isSelected ? 1 : 0.6)
                                            : BP.Color.hairlineFaint,
                                  lineWidth: isSelected ? 2 : 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: BP.Radius.control))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .disabled(!hasPhotos)
        .accessibilityLabel(hasPhotos ? "\(day.date.formatted(date: .abbreviated, time: .omitted)), \(day.poseCount) photos" : "")
    }

    private var weekdaySymbols: [String] {
        let calendar = Calendar.current
        let symbols = calendar.veryShortWeekdaySymbols
        let shift = calendar.firstWeekday - 1
        guard symbols.indices.contains(shift) else { return symbols }
        return Array(symbols[shift...] + symbols[..<shift])
    }

    // MARK: - Selected day

    @ViewBuilder
    private func selection(in month: PhotoMonth) -> some View {
        if let day = month.days.first(where: { $0.date == selectedDay }), !day.entries.isEmpty {
            VStack(alignment: .leading, spacing: BP.Space.md) {
                ForEach(day.entries) { entry in
                    VStack(alignment: .leading, spacing: BP.Space.sm) {
                        HStack {
                            Text(entry.date.formatted(.dateTime.month(.abbreviated).day().year()))
                                .textCase(.uppercase)
                                .bpLabel(BP.Color.accent)
                            Spacer(minLength: BP.Space.sm)
                            if let weight = entry.value(for: .weight) {
                                Text(MeasurementSite.weight.readout(weight).uppercased())
                                    .font(BP.Font.readout)
                                    .foregroundStyle(BP.Color.textSecondary)
                            }
                        }
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        HStack(spacing: BP.Space.sm) {
                            ForEach(PhotoPose.allCases) { pose in
                                photoButton(entry, pose)
                            }
                        }
                    }
                }
            }
            .bpPanel()
        } else {
            Text("Pick an outlined day")
                .bpLabel(BP.Color.textTertiary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, BP.Space.md)
        }
    }

    private func photoButton(_ entry: MeasurementEntry, _ pose: PhotoPose) -> some View {
        let name = entry.photo(for: pose)
        return Button {
            guard let name else { return }
            viewing = ViewedPhoto(filename: name, title: "\(pose.title) · \(entry.date.formatted(date: .abbreviated, time: .omitted))")
        } label: {
            PhotoThumbnail(filename: name, caption: pose.short, emptyGlyph: "—")
        }
        .buttonStyle(.plain)
        .disabled(name == nil)
    }

    // MARK: - Empty / compare

    private var empty: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("No photos yet").bpLabel(BP.Color.accent)
            Text("Add front, side and back photos when you log measurements. They'll show up here by day, ready to compare.")
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
    }

    private var compareBar: some View {
        VStack(spacing: 0) {
            BPRule()
            NavigationLink {
                PhotoCompareView(pose: .front, first: nil, second: nil)
            } label: {
                Text("Compare")
            }
            .buttonStyle(.bpFilled)
            .padding(.horizontal, BP.Space.lg)
            .padding(.top, BP.Space.md)
        }
        .background(BP.Color.base.opacity(0.97).ignoresSafeArea(edges: .bottom))
    }
}

/// A photo opened full-screen.
struct ViewedPhoto: Identifiable {
    let filename: String
    let title: String
    var id: String { filename }
}

#Preview {
    NavigationStack { ProgressPhotosView() }
        .environment(WorkoutViewModel())
}
