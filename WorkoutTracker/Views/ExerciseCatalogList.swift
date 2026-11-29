//
//  ExerciseCatalogList.swift
//  WorkoutTracker
//

import SwiftUI

/// The muscle-grouped table of movements, shared by the exercise picker and
/// the Exercises library — same rows, same search, same order — so browsing
/// the catalog looks identical whether you're logging or managing it. Only
/// what a tap does differs, and the caller supplies that.
struct ExerciseCatalogList<Footer: View>: View {

    let sections: [CatalogSection]
    /// Dims the row and checks it — the picker's "already in this workout".
    var isAdded: (Movement) -> Bool = { _ in false }
    /// Draws `›` on every row, not just ones with variants. The library
    /// opens a detail page for anything; the picker only navigates when
    /// there's a variant to choose.
    var everyRowNavigates = false
    let onTap: (Movement) -> Void
    @ViewBuilder var footer: Footer

    var body: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: BP.Space.lg) {
                ForEach(sections, id: \.id) { section in
                    VStack(alignment: .leading, spacing: BP.Space.sm) {
                        Text(section.title)
                            .bpLabel()

                        // One panel per muscle group, rows divided by faint
                        // rules — reads as a table rather than loose cards.
                        VStack(spacing: 0) {
                            ForEach(Array(section.matches.enumerated()), id: \.element.movement.id) { index, match in
                                if index > 0 { BPRule(faint: true) }
                                row(for: match)
                            }
                        }
                        .bpPanel(padding: 0)
                    }
                }

                footer
            }
            .padding(.horizontal, BP.Space.lg)
            .padding(.vertical, BP.Space.md)
        }
    }

    private func row(for match: CatalogMatch) -> some View {
        let movement = match.movement
        let added = isAdded(movement)
        let variants = movement.axes.isEmpty ? 1 : movement.variantCount

        return Button { onTap(movement) } label: {
            HStack(spacing: BP.Space.sm) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(movement.name)
                        .font(BP.Font.body)
                        .foregroundStyle(added ? BP.Color.textTertiary : BP.Color.textPrimary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)
                        .fixedSize(horizontal: false, vertical: true)
                        .multilineTextAlignment(.leading)

                    // Says why a row you didn't search for is showing: type
                    // "chin" and Pull-Up appears, labelled with what matched.
                    if let via = match.matchedVariantName {
                        Text(via)
                            .font(BP.Font.micro)
                            .foregroundStyle(BP.Color.accent.opacity(0.8))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }

                Spacer(minLength: BP.Space.sm)

                // Yours, as opposed to shipped with the app — the only rows
                // that can be edited or deleted.
                if movement.isCustom {
                    Text("Custom")
                        .bpLabel(BP.Color.textTertiary)
                }

                // weighted is the default assumption; only tag the others.
                // Cardio rows already sit under a CARDIO header.
                if movement.loading != .external && movement.loading != .cardio {
                    Text(movement.loading.code)
                        .bpLabel(BP.Color.textTertiary)
                }

                if added {
                    Text("✓")
                        .font(BP.Font.readout)
                        .foregroundStyle(BP.Color.accent)
                }

                // A count, not a bare chevron: it tells you how much is
                // behind the row as well as that there's somewhere to go.
                if variants > 1 {
                    Text("\(variants) ›")
                        .font(BP.Font.micro)
                        .foregroundStyle(BP.Color.textTertiary)
                        .lineLimit(1)
                } else if everyRowNavigates {
                    Text("›")
                        .font(BP.Font.micro)
                        .foregroundStyle(BP.Color.textTertiary)
                }
            }
            .padding(.horizontal, BP.Space.md)
            .padding(.vertical, BP.Space.sm + 2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(.rect)   // make the whole row tappable, not just the text
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Search

/// A movement that matched, and — when the query hit one of its variants
/// rather than its own name — what that variant is called.
struct CatalogMatch {
    let movement: Movement
    var matchedVariantName: String?
}

struct CatalogSection {
    /// A muscle group's raw value, or `"cardio"`.
    let id: String
    let title: String
    let matches: [CatalogMatch]
}

enum CatalogSearch {

    /// Grouped in the order `groups` lists them, with empty groups dropped so
    /// searching doesn't leave a page of bare headers.
    ///
    /// Cardio is never filed under a muscle — a treadmill's `primary` is only
    /// a slot (see `CardioCatalog`) — so it gets one CARDIO section after the
    /// muscles, whatever `groups` says. Last rather than first because most
    /// of what you add is lifts; a warm-up is one scroll or a search away.
    static func sections(of library: [Movement], in groups: [MuscleGroup],
                         matching query: String) -> [CatalogSection] {
        let lifts = library.filter { $0.loading != .cardio }
        let muscles: [CatalogSection] = groups.compactMap { group in
            let matches = lifts
                .filter { $0.primary == group }
                .compactMap { match($0, query: query) }
            return matches.isEmpty ? nil
                : CatalogSection(id: group.rawValue, title: group.displayName, matches: matches)
        }

        let cardio = library
            .filter { $0.loading == .cardio }
            .compactMap { match($0, query: query) }
        guard !cardio.isEmpty else { return muscles }
        return muscles + [CatalogSection(id: "cardio", title: "Cardio", matches: cardio)]
    }

    /// Matches the movement's own name first, then the names its options
    /// produce — otherwise a Chin-Up, a Pec Deck, a Hack Squat or a Rack Pull
    /// would be unfindable, since none of those words appear in the row you'd
    /// have to already know to tap.
    static func match(_ movement: Movement, query: String) -> CatalogMatch? {
        guard !query.isEmpty else { return CatalogMatch(movement: movement) }

        if movement.name.localizedCaseInsensitiveContains(query) {
            return CatalogMatch(movement: movement)
        }

        for axis in movement.axes {
            for choice in axis.choices {
                let hit = choice.naming?.text.localizedCaseInsensitiveContains(query) ?? false
                    || choice.label.localizedCaseInsensitiveContains(query)
                guard hit else { continue }

                // Resolve it so the label we show is a name you could actually
                // log, not the raw option text.
                let variant = movement.variant([axis.kind: choice.id])
                return CatalogMatch(movement: movement, matchedVariantName: variant.name)
            }
        }

        return nil
    }
}

extension Movement {

    /// How many distinct variants this movement can produce. Shown on the row
    /// so you know whether tapping opens a decision or just adds the lift.
    var variantCount: Int {
        var keys: Set<String> = []
        var stack: [[AxisKind: String]] = [[:]]

        for axis in axes {
            stack = stack.flatMap { partial in
                axis.choices.map { partial.merging([axis.kind: $0.id]) { _, new in new } }
            }
        }

        for request in stack { keys.insert(variant(request).id) }
        return keys.count
    }
}
