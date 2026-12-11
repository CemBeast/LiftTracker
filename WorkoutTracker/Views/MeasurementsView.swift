//
//  MeasurementsView.swift
//  WorkoutTracker
//

import SwiftUI

/// The Measurements section of Goals: every site's latest value, how it moved
/// since the entry before, and how old it is. Tap a site for its chart; tap a
/// past entry to fix it.
///
/// Rows reuse Weekly Sets' layout (`WeeklyMuscleTable.swift`) — a name and
/// fixed-share number columns — so the Goals screens read as one family.
/// No sparkline column: a fourth number-width column doesn't fit an SE beside
/// a name like "R FOREARM", and the chart is one tap away.
struct MeasurementsView: View {

    @Environment(WorkoutViewModel.self) private var vm
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var logging = false
    @State private var editingEntry: MeasurementEntry?
    @State private var editingProfile = false

    private var isStacked: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: BP.Space.lg) {
                profilePanel
                photosPanel
                if vm.measurements.isEmpty { emptyPanel }
                ForEach(MeasurementSite.Group.allCases) { group in
                    section(group)
                }
                if !vm.measurements.isEmpty { entries }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: "Measurements",
                     subtitle: "Body weight, body fat and tape · lb / in",
                     onBack: { dismiss() }) {
                BPStamp(text: "\(vm.measurements.count) LOGGED")
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { logBar }
        .sheet(isPresented: $logging) { MeasurementLogView() }
        .sheet(item: $editingEntry) { MeasurementLogView(editing: $0) }
        .sheet(isPresented: $editingProfile) { BodyProfileView(profile: vm.profile) }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    // MARK: - Profile

    private var profilePanel: some View {
        Button { editingProfile = true } label: {
            HStack(spacing: BP.Space.md) {
                VStack(alignment: .leading, spacing: BP.Space.xs) {
                    Text("Profile").bpLabel()
                    if vm.profile.isComplete {
                        Text("\(vm.profile.sex == .male ? "Male" : "Female") · \(vm.profile.heightText)")
                            .font(BP.Font.readout)
                            .foregroundStyle(BP.Color.textPrimary)
                    } else {
                        Text("Set sex and height to estimate body fat from your tape")
                            .font(BP.Font.micro)
                            .foregroundStyle(BP.Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                Text(vm.profile.isComplete ? "[EDIT]" : "[SET]")
                    .font(BP.Font.readout)
                    .foregroundStyle(BP.Color.accent)
            }
            .bpPanel()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    /// Opens the photo calendar and compare. Always shown, so the feature
    /// is findable before the first photo.
    private var photosPanel: some View {
        let days = vm.measurements.photoDays()
        return NavigationLink {
            ProgressPhotosView()
        } label: {
            HStack(spacing: BP.Space.md) {
                VStack(alignment: .leading, spacing: BP.Space.xs) {
                    Text("Photos").bpLabel()
                    if let last = days.last {
                        Text("\(days.count) day\(days.count == 1 ? "" : "s") · last \(last.date.bpAge())")
                            .font(BP.Font.readout)
                            .foregroundStyle(BP.Color.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    } else {
                        Text("No photos yet — add them when you log")
                            .font(BP.Font.micro)
                            .foregroundStyle(BP.Color.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                Text("[OPEN]")
                    .font(BP.Font.readout)
                    .foregroundStyle(BP.Color.accent)
            }
            .bpPanel()
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    private var emptyPanel: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("No measurements yet").bpLabel(BP.Color.accent)
            Text("Log a weigh-in, a tape session, or both. Every field is optional, and each one has a [?] that shows how to take it the same way each time.")
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .bpPanel()
    }

    // MARK: - Sites

    private func section(_ group: MeasurementSite.Group) -> some View {
        VStack(spacing: BP.Space.sm) {
            HStack(spacing: BP.Space.sm) {
                if !isStacked {
                    WeeklyCaption(group.title)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                WeeklyColumns(isStacked: isStacked) {
                    WeeklyCaption("Now")
                    WeeklyCaption("Chg")
                    WeeklyCaption("Age")
                }
            }
            .padding(.horizontal, BP.Space.sm)

            ForEach(group.sites) { site in
                NavigationLink {
                    MeasurementDetailView(site: site.chartSite)
                } label: {
                    siteRow(site)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func siteRow(_ site: MeasurementSite) -> some View {
        let points = vm.measurements.points(site, profile: vm.profile)
        let last = points.last
        let previous = points.dropLast().last
        let estimated = last?.isEstimate == true

        return WeeklyMuscleRow(name: site.title + (estimated ? " · est" : ""),
                               isStacked: isStacked) {
            WeeklyColumns(isStacked: isStacked) {
                cell(last.map { site.format($0.value) } ?? "—",
                     color: last == nil ? BP.Color.textTertiary : BP.Color.accent)
                cell(last.flatMap { l in previous.map { site.change(l.value - $0.value) } } ?? "—",
                     color: BP.Color.textSecondary)
                cell(last.map { $0.date.bpAge() } ?? "—", color: BP.Color.textTertiary)
            }
        }
    }

    private func cell(_ text: String, color: Color) -> some View {
        Text(text)
            .font(BP.Font.readout)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }

    // MARK: - Entries

    /// Every sitting, newest first. The place to fix or delete a whole entry
    /// — a site's chart lists only its own values.
    private var entries: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Entries").bpLabel()
                .padding(.horizontal, BP.Space.sm)
            ForEach(vm.measurements.reversed()) { entry in
                Button { editingEntry = entry } label: {
                    HStack(spacing: BP.Space.sm) {
                        Text(entry.date.formatted(.dateTime.month(.abbreviated).day().year()).uppercased())
                            .font(BP.Font.body)
                            .foregroundStyle(BP.Color.textSecondary)
                        Spacer(minLength: BP.Space.sm)
                        Text(summary(entry))
                            .font(BP.Font.micro)
                            .foregroundStyle(BP.Color.textTertiary)
                        Text("[EDIT]")
                            .font(BP.Font.micro)
                            .foregroundStyle(BP.Color.accent)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .bpWell()
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// `182.4 LB · 6 TAPE` — weight leads since it's the usual reason for
    /// an entry; the rest is counted.
    private func summary(_ entry: MeasurementEntry) -> String {
        var parts: [String] = []
        if let weight = entry.value(for: .weight) {
            parts.append(MeasurementSite.weight.readout(weight))
        }
        if let fat = entry.value(for: .bodyFat) {
            parts.append(MeasurementSite.bodyFat.readout(fat))
        }
        let tape = MeasurementSite.allCases.filter { $0.unit == .inch && entry.value(for: $0) != nil }.count
        if tape > 0 { parts.append("\(tape) tape") }
        let photoCount = entry.photoFilenames.count
        if photoCount > 0 { parts.append("\(photoCount) photo\(photoCount == 1 ? "" : "s")") }
        return parts.joined(separator: " · ").uppercased()
    }

    // MARK: - Log

    private var logBar: some View {
        VStack(spacing: 0) {
            BPRule()
            Button("Log Measurements") { logging = true }
                .buttonStyle(.bpFilled)
                .padding(.horizontal, BP.Space.lg)
                .padding(.top, BP.Space.md)
        }
        .background(BP.Color.base.opacity(0.97).ignoresSafeArea(edges: .bottom))
    }
}

#Preview {
    NavigationStack { MeasurementsView() }
        .environment(WorkoutViewModel())
}
