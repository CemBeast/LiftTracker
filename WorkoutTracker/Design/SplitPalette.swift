//
//  SplitPalette.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/26/26.
//

import SwiftUI

/// How a split is marked wherever it appears — one colour and one short stamp,
/// resolved once from the history and handed to every screen that draws splits.
///
/// It exists so the calendar, the split scale bar and the ranked rows cannot
/// disagree. A split that is amber on one screen and amber on the next reads as
/// one thing; the same split in two colours reads as two, and that is the
/// failure mode that makes a design system feel broken.
///
/// The colour is never load-bearing on its own: `token` rides along on every
/// mark, so the whole thing still works in greyscale or for a colour-blind
/// reader. Five hues, each in four textures (`BP.TraceFill`), give twenty
/// distinct fills before one repeats.
///
/// The built-ins are fixed (`reserved`): Push is cyan on every phone, whatever
/// you trained first. Your own splits take the fills after them, in the order
/// you first logged each one (`splitSeniority`).
struct SplitPalette {

    /// Fill index (into `BP.Color.trace` / `BP.TraceFill.pattern`) of every
    /// built-in split, the same on every install.
    ///
    /// Laid out so splits that share a program never share a hue: Push, Pull
    /// and Legs differ (PPL); Upper differs from all three (Upper/Legs, and
    /// the five-day Upper/Lower + PPL); Cardio sits beside any program, so it
    /// takes the last solid hue. The rest reuse a hue in hatch, each next to
    /// splits it isn't run with — Chest & Back and Arms & Shoulders replace
    /// Push and Pull, not join them.
    ///
    /// Hue is `index % 5`, texture is `index / 5` — so lime hatch is 8, not
    /// 7 (7 is violet hatch, which nothing here needs). Gaps are fine: your
    /// own splits fill them first (`ranks`).
    ///
    /// Never renumber: these are what make the colours portable. A new
    /// built-in takes a free index, and your splits shift along one.
    static let reserved: [String: Int] = [
        Split.push.id:            0,  // cyan    · solid
        Split.pull.id:            1,  // amber   · solid
        Split.legs.id:            2,  // violet  · solid
        Split.upper.id:           3,  // lime    · solid
        Split.cardio.id:          4,  // magenta · solid
        Split.chestAndBack.id:    5,  // cyan    · hatch
        Split.armAndShoulders.id: 6,  // amber   · hatch
        Split.fullBody.id:        8,  // lime    · hatch
    ]

    private let ranks: [String: Int]
    private let tokens: [String: String]

    init(_ history: [Workout]) {
        ranks = Self.ranks(history)
        tokens = history.splitTokens
    }

    /// Built-ins at their reserved index; your own splits take the free
    /// indices in order, oldest first. Seniority is re-counted among your own
    /// splits only, so the first one you make gets the first free index
    /// however many built-ins you'd trained before it.
    static func ranks(_ history: [Workout]) -> [String: Int] {
        let custom = history.splitSeniority
            .filter { reserved[$0.key] == nil }
            .sorted { $0.value < $1.value }
        let taken = Set(reserved.values)
        let free = (0...).lazy.filter { !taken.contains($0) }
        var ranks = reserved
        for (entry, index) in zip(custom, free) {
            ranks[entry.key] = index
        }
        return ranks
    }

    /// The split's full mark: hue plus texture. Fill shapes with this.
    func fill(for split: Split) -> SplitFill {
        // A custom split with no history can't have a rank; it also can't be
        // on a chart, so this only catches previews and empty states.
        guard let rank = ranks[split.id] else {
            return SplitFill(hue: BP.Color.traceOther, pattern: .solid)
        }
        return SplitFill(hue: BP.Color.trace(rank), pattern: BP.TraceFill.pattern(rank))
    }

    /// Hue only, for the rare mark too thin to carry texture. Two splits five
    /// apart share it, so anything using this needs the name or token beside it.
    func color(for split: Split) -> Color {
        fill(for: split).hue
    }

    /// `PUS` · `CB` — falls back to the split's own initials if it somehow
    /// isn't in the history this palette was built from.
    func token(for split: Split) -> String {
        tokens[split.id] ?? String(split.name.prefix(2)).uppercased()
    }

    /// The longest a token gets — `splitTokens` grows prefixes to three
    /// characters and stops there.
    static let tokenWidth = 3

    /// Legible text to print *on top of* a trace fill. The traces are all light
    /// tints, so this is always the dark ground.
    var onTrace: Color { BP.Color.base }
}

// MARK: - Fill

struct SplitFill: Equatable {
    let hue: Color
    let pattern: BP.TraceFill
}

/// A rectangle of a split's fill: the hue, then its texture in the ground's
/// colour on top. Drawn with `Canvas` so a calendar's worth of cells is one
/// cheap draw each rather than dozens of stroked shapes.
struct SplitFillView: View {
    let fill: SplitFill

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(fill.hue))

            let pitch = BP.TraceFill.pitch
            let ink = GraphicsContext.Shading.color(BP.TraceFill.ink)

            switch fill.pattern {
            case .solid:
                break

            case .hatch, .crosshatch:
                // 45° lines; starting a full height to the left so the
                // bottom-left corner is covered too.
                var lines = Path()
                var x = -size.height
                while x < size.width {
                    lines.move(to: CGPoint(x: x, y: size.height))
                    lines.addLine(to: CGPoint(x: x + size.height, y: 0))
                    if fill.pattern == .crosshatch {
                        lines.move(to: CGPoint(x: x, y: 0))
                        lines.addLine(to: CGPoint(x: x + size.height, y: size.height))
                    }
                    x += pitch
                }
                context.stroke(lines, with: ink, lineWidth: BP.TraceFill.line)

            case .dots:
                let d = BP.TraceFill.dot
                var dots = Path()
                for y in stride(from: pitch / 2, to: size.height, by: pitch) {
                    for x in stride(from: pitch / 2, to: size.width, by: pitch) {
                        dots.addEllipse(in: CGRect(x: x - d / 2, y: y - d / 2, width: d, height: d))
                    }
                }
                context.fill(dots, with: ink)
            }
        }
    }
}

extension View {
    /// A solid patch of the fill's hue behind text sitting on a textured fill,
    /// so hatch lines frame the label instead of striking through it. Solid
    /// fills (and nil) need nothing.
    func traceKnockout(_ fill: SplitFill?) -> some View {
        padding(fill.map { $0.pattern == .solid } == false ? BP.Space.xs / 2 : 0)
            .background {
                if let fill, fill.pattern != .solid { fill.hue }
            }
    }
}

// MARK: - Swatch

/// A split's chip: its trace colour with its token printed on it. Wherever a
/// split is named next to coloured data, this is what says which colour is
/// which — Split Mix rows, the calendar's day heading, Recent rows.
///
/// The token rides along so the chip still reads in greyscale.
struct SplitSwatch: View {
    let split: Split
    let palette: SplitPalette

    var body: some View {
        let fill = palette.fill(for: split)
        // Built like a calendar day: the fill runs the whole chip and the
        // token sits centred on a solid patch of the hue (`traceKnockout`), so
        // the texture frames the letters instead of striking through them.
        // Solid fills skip the patch and look exactly as they always did.
        //
        // Width comes from the widest possible token rather than a point
        // width, so the chip still grows with Dynamic Type. Monospaced, so
        // three of any character is the width of every three-letter token —
        // every chip is one width and the names beside them form a column.
        ZStack {
            // Inset by what the knockout adds, so a textured chip (patch) and a
            // solid one (no patch) come out the same size.
            Text(String(repeating: "M", count: SplitPalette.tokenWidth))
                .padding(BP.Space.xs / 2)
                .hidden()
            Text(palette.token(for: split))
                .traceKnockout(fill)
        }
        .font(BP.Font.micro)
        .foregroundStyle(palette.onTrace)
        // Wider than the knockout's own inset, so a band of texture shows
        // either side of the patch.
        .padding(.horizontal, BP.Space.sm)
        .padding(.vertical, 2)
        .background { SplitFillView(fill: fill) }
        .fixedSize()
    }
}

// MARK: - Scale bar

/// Share of training as a segmented measuring scale.
///
/// Replaced a donut. Length along a common baseline is the most precisely read
/// encoding there is; angle is one of the least, and a slice under ~8% of a
/// donut is a sliver too thin to carry a label — which is why that chart needed
/// a legend table underneath to be usable at all. A ruled scale also happens to
/// be the more honest object for this theme than a pie.
struct SplitScaleBar: View {

    let shares: [SplitShare]
    let palette: SplitPalette
    var height: CGFloat = 28
    /// Stamps each segment with its token where the segment is wide enough to
    /// hold one. Off on the History tile, where nothing is.
    var showsTokens = true

    /// A hairline of ground between segments so two neighbouring fills read as
    /// two bars rather than one gradient.
    private let gap: CGFloat = 1.5

    var body: some View {
        GeometryReader { proxy in
            let total = proxy.size.width

            HStack(spacing: gap) {
                ForEach(shares) { share in
                    let width = segmentWidth(share, total: total)

                    SplitFillView(fill: palette.fill(for: share.split))
                        .frame(width: width)
                        .overlay {
                            // 26pt is about where three monospaced caption2
                            // characters stop fitting; below it the segment is
                            // left plain and the rows underneath name it.
                            if showsTokens, width >= 26 {
                                Text(palette.token(for: share.split))
                                    .font(BP.Font.micro)
                                    .foregroundStyle(palette.onTrace)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                        }
                }
            }
            .frame(width: total, alignment: .leading)
        }
        .frame(height: height)
        .bpWell(padding: 2)
    }

    /// Laid out from the share's own arc positions rather than by summing
    /// fractions, so rounding can't leave a gap at the right-hand end.
    private func segmentWidth(_ share: SplitShare, total: CGFloat) -> CGFloat {
        let usable = total - gap * CGFloat(Swift.max(0, shares.count - 1))
        return Swift.max(0, (share.end - share.start) * usable)
    }
}

/// Quarter ticks under the scale bar, so it reads as an instrument scale rather
/// than a progress indicator.
///
/// Ticks only, no numbers: a row of five labels can't be aligned to five ticks
/// without either fixed-width text frames — which break at large Dynamic Type —
/// or a custom layout, and the exact percentages are already spelled out on the
/// rows below. The ticks are the part that carries meaning at a glance.
struct SplitScaleRule: View {

    private let stops = 4

    var body: some View {
        GeometryReader { proxy in
            Path { path in
                for stop in 0...stops {
                    let x = proxy.size.width * CGFloat(stop) / CGFloat(stops)
                    // Nudged inward at the ends so the outermost ticks aren't
                    // half-clipped by the frame.
                    let clamped = Swift.min(Swift.max(x, 0.5), proxy.size.width - 0.5)
                    path.move(to: CGPoint(x: clamped, y: 0))
                    path.addLine(to: CGPoint(x: clamped, y: proxy.size.height))
                }
            }
            // Brighter and taller than a hairline: at `hairline` weight over 4pt
            // these read as dust on the panel rather than as a scale.
            .stroke(BP.Color.accent.opacity(0.35), lineWidth: 1)
        }
        .frame(height: 7)
    }
}
