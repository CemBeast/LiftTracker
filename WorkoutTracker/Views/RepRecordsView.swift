//
//  RepRecordsView.swift
//  WorkoutTracker
//

import SwiftUI

/// Every load you've used on one lift, heaviest first: your best at it, your
/// usual, what you did last time, and how long the best has stood. Pushed from the button
/// above the progress chart.
///
/// A `Grid`, not a list of panels: it's one table, and the point of the
/// monospaced type is that these numbers line up in columns.
struct RepRecordsView: View {

    let title: String
    let sessions: [LoggedSession]
    /// Empty hides the diet filter.
    let diets: DietTimeline

    @State private var dietFilter: Diet?

    @Environment(\.dismiss) private var dismiss

    /// Built from the chosen diet's sessions only: CUT is your best across
    /// every cut, pooled.
    private var records: RepRecords? {
        RepRecords(sessions: diets.filter(sessions, dietFilter))
    }

    var body: some View {
        let records = records
        ScrollView {
            VStack(spacing: BP.Space.md) {
                if !diets.isEmpty {
                    BPSegmented(options: [(Diet?.none, "All")] + Diet.allCases.map { (Optional($0), $0.title) },
                                selection: $dietFilter)
                }
                if let records {
                    RepRecordsTable(records: records)
                        .bpPanel()
                } else {
                    BPEmptyState(title: "Nothing Yet",
                                 message: "No sessions of this on a \(dietFilter?.noun ?? "diet") yet.")
                }
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            BPHeader(title: title, subtitle: records.map(subtitle), onBack: { dismiss() })
        }
        .bpScreen()
        .toolbar(.hidden, for: .navigationBar)
    }

    private func subtitle(_ records: RepRecords) -> String {
        let count = records.rows.count
        let diet = dietFilter.map { " · \($0.stamp)" } ?? ""
        return "\(records.title) · \(count) \(count == 1 ? "weight" : "weights")\(diet)"
    }
}

/// The table itself, for one set of records.
private struct RepRecordsTable: View {

    let records: RepRecords

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View { table }

    /// Five columns side by side, until accessibility type sizes. There an SE
    /// can't hold them — something truncates whichever way the space is
    /// split — so each load takes a line of its own with its four numbers
    /// on the line below, still lined up under one header.
    @ViewBuilder
    private var table: some View {
        if dynamicTypeSize.isAccessibilitySize {
            stackedTable
        } else {
            wideTable
        }
    }

    private var wideTable: some View {
        Grid(alignment: .trailing, horizontalSpacing: BP.Space.md, verticalSpacing: BP.Space.sm) {
            GridRow {
                caption("Weight").gridColumnAlignment(.leading)
                caption("Best")
                caption("Avg")
                caption("Last")
                caption("Age")
            }

            BPRule(faint: true)
                .gridCellUnsizedAxes(.horizontal)

            ForEach(records.rows) { row in
                GridRow {
                    loadCell(row)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    numberCells(row)
                }
            }
        }
    }

    private var stackedTable: some View {
        Grid(alignment: .trailing, horizontalSpacing: BP.Space.md, verticalSpacing: BP.Space.xs) {
            GridRow {
                caption("Best")
                caption("Avg")
                caption("Last")
                caption("Age")
            }

            BPRule(faint: true)
                .gridCellUnsizedAxes(.horizontal)

            ForEach(records.rows) { row in
                loadCell(row)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, BP.Space.sm)
                GridRow { numberCells(row) }
            }
        }
    }

    private func loadCell(_ row: RepRecords.Row) -> some View {
        cell(records.loadText(row.load), font: BP.Font.body,
             color: BP.Color.textSecondary, beaten: row.isBeaten)
    }

    @ViewBuilder
    private func numberCells(_ row: RepRecords.Row) -> some View {
        cell(records.valueText(row.best), font: BP.Font.readout,
             color: BP.Color.textPrimary, beaten: row.isBeaten)
        cell(records.averageText(row.average), font: BP.Font.body,
             color: BP.Color.textSecondary, beaten: row.isBeaten)
        cell(records.valueText(row.last), font: BP.Font.body,
             color: BP.Color.textSecondary, beaten: row.isBeaten)
        cell(row.bestDate.bpAge(), font: BP.Font.micro,
             color: BP.Color.accent.opacity(0.8), beaten: row.isBeaten)
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .bpLabel(BP.Color.textTertiary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }

    /// A beaten row goes entirely to the tertiary grey — still readable as
    /// history, but the bright rows are your real limits.
    private func cell(_ text: String, font: Font, color: Color, beaten: Bool) -> some View {
        Text(text)
            .font(font)
            .foregroundStyle(beaten ? BP.Color.textTertiary : color)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}
