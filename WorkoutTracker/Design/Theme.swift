//
//  Theme.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/5/26.
//

import SwiftUI

// MARK: - Blueprint design system
//
// One fixed theme — dark navy, cyan hairlines, monospaced type. There is no
// light mode and no `Color(.systemBackground)` anywhere in this app: every
// surface is a literal from `BP.Color`, so the UI looks identical regardless of
// the device's appearance setting.
//
// Everything the UI needs to look consistent lives in this file. New screens
// should reach for these tokens rather than inventing values — see CLAUDE.md.

/// The theme's one piece of state: whether a session is being logged.
///
/// Observable so `BP.Color.accent` can be a plain computed token and still
/// redraw every view when it flips. Driven from `WorkoutTrackerApp` off
/// `WorkoutViewModel.activeWorkout`; nothing else should set it.
@Observable final class BPTheme {
    static let shared = BPTheme()
    var isLive = false
}

enum BP {

    // MARK: Color
    //
    // Hard-coded sRGB, not asset-catalog colors, precisely because they must
    // NOT adapt to light/dark.

    enum Color {
        /// Deepest layer — the screen itself, under the grid.
        static let base       = SwiftUI.Color(red: 0.039, green: 0.063, blue: 0.125)  // #0A1020
        /// Panels and cards sitting on the base.
        static let panel      = SwiftUI.Color(red: 0.055, green: 0.086, blue: 0.161)  // #0E1629
        /// Inputs and rows that need to read as recessed inside a panel.
        static let well       = SwiftUI.Color(red: 0.027, green: 0.047, blue: 0.098)  // #070C19

        /// The resting accent, and the first trace.
        static let cyan       = SwiftUI.Color(red: 0.302, green: 0.878, blue: 1.0)    // #4DE0FF
        /// The accent while a session is being logged — a running instrument's
        /// phosphor trace. Sits in the gap between lime and cyan, as far from
        /// `danger` as the wheel allows, so Discard stays the only red thing.
        static let live       = SwiftUI.Color(red: 0.239, green: 1.0,   blue: 0.659)  // #3DFFA8

        /// The one accent. Used for hairlines, active state, and key numbers.
        ///
        /// Cyan at rest, `live` green app-wide while a session is running, so
        /// you can tell from any screen that you're mid-workout. Computed
        /// rather than stored: every view that reads it is reading
        /// `BPTheme.isLive`, so Observation redraws it on the swap — no view
        /// has to know the mode exists.
        static var accent: SwiftUI.Color { BPTheme.shared.isLive ? live : cyan }
        /// Destructive actions — kept desaturated so it doesn't fight the cyan.
        static let danger     = SwiftUI.Color(red: 1.0,   green: 0.361, blue: 0.431)  // #FF5C6E

        static let textPrimary   = SwiftUI.Color(red: 0.867, green: 0.906, blue: 0.949) // #DDE7F2
        static let textSecondary = SwiftUI.Color(red: 0.494, green: 0.576, blue: 0.678) // #7E93AD
        static let textTertiary  = SwiftUI.Color(red: 0.290, green: 0.361, blue: 0.455) // #4A5C74

        /// Panel borders and dividers.
        static var hairline: SwiftUI.Color      { accent.opacity(0.22) }
        /// Fainter rule for dividing rows inside a panel.
        static var hairlineFaint: SwiftUI.Color { accent.opacity(0.10) }

        // MARK: Traces
        //
        // The only hues in the app besides the accent and `danger`, and they
        // exist under one rule:
        //
        //   **Hue is data. The accent is interface. Red is danger.**
        //
        // A trace may fill a chart segment, a calendar cell or a swatch. It may
        // never touch a border, button, header, hairline or icon — all of that
        // stays the accent, which is what keeps the theme from unravelling into a
        // colour-by-numbers app.
        //
        // These replaced an opacity ramp off the accent. Lightness is a
        // *sequential* channel: it says how much, not which one, and eight
        // splits separated by 10% alpha were indistinguishable at any size
        // smaller than the screen. Category is hue's job.
        //
        // Red is deliberately absent so nothing in a chart can be mistaken for
        // a destructive control, and every trace is a light tint chosen to
        // clear 4.5:1 against `base`.

        /// Categorical fills, in assignment order. Five is the ceiling: past
        /// that, tints on a dark navy ground start colliding for anyone, and
        /// collide immediately for a red-green colour-blind reader.
        static let traces: [SwiftUI.Color] = [
            // Literal cyan, not `accent`: a split's colour is data and must not
            // turn green because a session started.
            cyan,                                                      // #4DE0FF cyan
            SwiftUI.Color(red: 0.878, green: 0.694, blue: 0.376),      // #E0B160 amber
            SwiftUI.Color(red: 0.616, green: 0.545, blue: 0.851),      // #9D8BD9 violet
            SwiftUI.Color(red: 0.502, green: 0.769, blue: 0.435),      // #80C46F lime
            SwiftUI.Color(red: 0.867, green: 0.494, blue: 0.725),      // #DD7EB9 magenta
        ]

        /// A category with no rank at all — previews and empty states. A
        /// blueprint-pencil blue-grey, so it reads as "unclassified". Ranked
        /// categories never fall through to it; see `BP.TraceFill`.
        static let traceOther = SwiftUI.Color(red: 0.561, green: 0.663, blue: 0.788) // #8FA9C9

        /// The hue for category `index`. Cycles: the sixth category is cyan
        /// again, told apart from the first by its texture (`BP.TraceFill`).
        ///
        /// Never the *only* thing distinguishing two marks — every caller also
        /// stamps the split's token, so a colour-blind reader loses nothing.
        static func trace(_ index: Int) -> SwiftUI.Color {
            traces[index % traces.count]
        }

        // MARK: Recovery
        //
        // The muscle map's heat: how recently a muscle was trained. Red the
        // day it's hit, orange about halfway recovered, yellow nearly there,
        // then back to the plate's resting grey.
        //
        // Like the traces, these are data and only ever fill a muscle on the
        // map (or that map's legend swatch) — never a border, button, header or
        // icon. That's the one place red means something other than `danger`.
        //
        // A *sequential* ramp, unlike the traces: lightness climbs from red to
        // yellow, so "how recently" still reads in greyscale or for a red-green
        // colour-blind eye. All three are pure, saturated heat colours so they
        // can't be mistaken for the muted amber or lime traces, and the red
        // leans orange where `danger` leans pink, so a lit chest never reads as
        // a delete button.

        /// Just trained — the day it's hit.
        static let recoveryHit  = SwiftUI.Color(red: 1.0, green: 0.290, blue: 0.239)  // #FF4A3D
        /// About halfway recovered.
        static let recoveryMid  = SwiftUI.Color(red: 1.0, green: 0.604, blue: 0.239)  // #FF9A3D
        /// Nearly recovered.
        static let recoveryLate = SwiftUI.Color(red: 1.0, green: 0.894, blue: 0.361)  // #FFE45C

        // MARK: Goal progress
        //
        // How far a number has got toward its goal — today only Weekly Sets'
        // CUR column. Data, like the traces and recovery heat: these tint
        // that figure's text and nothing else, never a border, button,
        // header or icon, and are never used as `danger` or `accent`.
        //
        // Deliberately their own tokens even where a starting value sits near
        // `recovery*`, `danger` or `live`: tuning one must never move another.
        // The figure and its goal are always printed side by side, so the
        // tint is never the only way to read progress. Starting values —
        // shades are still to be tuned.

        /// Under ⅓ of the goal.
        static let goalLow  = SwiftUI.Color(red: 0.949, green: 0.329, blue: 0.239)  // #F2543D
        /// ⅓ to under ⅔.
        static let goalMid  = SwiftUI.Color(red: 0.961, green: 0.620, blue: 0.180)  // #F59E2E
        /// ⅔ to under the goal.
        static let goalNear = SwiftUI.Color(red: 0.949, green: 0.839, blue: 0.294)  // #F2D64B
        /// Goal met. A yellow-green, kept well away from `live`'s mint.
        static let goalMet  = SwiftUI.Color(red: 0.482, green: 0.878, blue: 0.353)  // #7BE05A
    }

    // MARK: Typography
    //
    // Monospaced everywhere — it's the whole point of the blueprint look, and
    // it gives tabular digits for free so weight/rep columns never jitter.
    //
    // These are built from *relative* text styles (.title2, .subheadline, …)
    // rather than fixed point sizes, so they scale with the user's Dynamic Type
    // setting. That's what keeps the layout honest on an SE at large text.

    /// Texture laid over a trace fill, so categories outlast the five hues.
    ///
    /// Hue alone tops out at five on this ground (see `Color.traces`), and a
    /// sixth hue would sit next to one of them. Texture is a second channel
    /// that adds no colour at all: categories 1–5 are solid, 6–10 hatched,
    /// 11–15 cross-hatched, 16–20 dotted, and only then does a fill repeat —
    /// with the token still telling the two apart. Hatching is drafting
    /// vocabulary, so it belongs on a blueprint more than a new colour would.
    enum TraceFill: CaseIterable {
        case solid, hatch, crosshatch, dots

        /// The texture for category `index`.
        static func pattern(_ index: Int) -> TraceFill {
            allCases[(index / Color.traces.count) % allCases.count]
        }

        /// Horizontal distance between hatch lines and between dots. Diagonal
        /// lines at this pitch sit ~4pt apart — dense enough to read as
        /// texture on a 20pt chip, open enough to leave a token legible.
        static let pitch: CGFloat = 6
        static let line: CGFloat = 1
        static let dot: CGFloat = 1.8
        /// Pattern strokes are the ground showing through, not a new colour.
        static let ink = Color.base.opacity(0.45)
    }

    enum Font {
        /// Screen titles.
        static let display = SwiftUI.Font.system(.title, design: .monospaced, weight: .bold)
        /// Section / panel titles.
        static let title   = SwiftUI.Font.system(.title3, design: .monospaced, weight: .semibold)
        /// Exercise names, row headings.
        static let heading = SwiftUI.Font.system(.subheadline, design: .monospaced, weight: .semibold)
        /// Default running text.
        static let body    = SwiftUI.Font.system(.subheadline, design: .monospaced, weight: .regular)
        /// Numeric readouts — weight, reps, volume.
        static let readout = SwiftUI.Font.system(.subheadline, design: .monospaced, weight: .medium)
        /// Big hero numbers on stat tiles.
        static let figure  = SwiftUI.Font.system(.largeTitle, design: .monospaced, weight: .bold)
        /// Uppercase tracked labels — use with `.bpLabel()`.
        static let label   = SwiftUI.Font.system(.caption, design: .monospaced, weight: .medium)
        /// Smallest supporting text.
        static let micro   = SwiftUI.Font.system(.caption2, design: .monospaced, weight: .regular)
    }

    // MARK: Metrics

    /// 4pt rhythm. Every gap and inset in the app should come from here.
    enum Space {
        static let xs: CGFloat  = 4
        static let sm: CGFloat  = 8
        static let md: CGFloat  = 12
        static let lg: CGFloat  = 16
        static let xl: CGFloat  = 24
        static let xxl: CGFloat = 32
    }

    /// Near-square corners. Blueprints don't have rounded rectangles.
    enum Radius {
        static let panel: CGFloat   = 2
        static let control: CGFloat = 2
    }

    /// Plot geometry for Swift Charts. Plot heights are fixed because a chart
    /// has no intrinsic size; the labels around them still scale with Dynamic
    /// Type.
    enum Chart {
        /// A trend line's plot.
        static let lineHeight: CGFloat = 132
        /// A count strip under a trend line.
        static let barHeight: CGFloat = 44
        /// Space between the two, which the count strip's caption sits in.
        static let bandGap: CGFloat = 24
        static let barWidth: CGFloat = 6
        static let stroke: CGFloat = 2
        /// Point marker area, in Swift Charts' `symbolSize` units (pt²).
        static let point: CGFloat = 36
        /// The side of a hand-drawn point (an estimate's hollow square),
        /// matching `point`'s area.
        static let pointSide: CGFloat = 6
        /// The tapped point: white over an accent edge this much bigger.
        static let selectedPoint: CGFloat = 90
        static let selectedEdge: CGFloat = 150
    }

    // MARK: Photo
    //
    // Progress photos. One frame shape everywhere — slot, calendar day,
    // compare column, camera — so a photo is never cropped two ways.

    /// Diet-phase bands behind the strength chart. Greys, not hues (rule 3:
    /// hue is data, and a diet isn't a category to colour) — each diet a
    /// different strength of the same grey, and always stamped, so the
    /// bands read in greyscale.
    enum Phase {
        static func fill(_ diet: Diet) -> SwiftUI.Color {
            switch diet {
            case .cut:      BP.Color.textSecondary.opacity(0.20)
            case .bulk:     BP.Color.textSecondary.opacity(0.11)
            case .maintain: BP.Color.textSecondary.opacity(0.05)
            case .noDiet:   BP.Color.textSecondary.opacity(0.0)
            }
        }
        /// The CUT / BULK stamp at a band's top-left.
        static let stamp = BP.Color.textTertiary
        /// Points outside the chosen diet filter.
        static let dimmed: Double = 0.25
    }

    enum Photo {
        /// Width ÷ height: portrait 3:4, the phone camera's native shape.
        static let aspect: CGFloat = 3.0 / 4.0
        /// The camera's ghost of your last shot: enough to line up a
        /// shoulder against, faint enough not to fight the live preview.
        static let ghostOpacity: Double = 0.3
        /// Pixel size a thumbnail is decoded at. Covers a third of a Pro Max
        /// width at 3×; the full-screen viewer asks for `PhotoStore.maxPixel`.
        static let thumbnailPixels: CGFloat = 600
    }

    /// The screen behind a pop-up that should stay recognisable: softened by
    /// `blur`, then dimmed by `scrim` of `base`. A system material did both at
    /// once but smeared the screen into flat grey. (`bpConfirm` uses a
    /// near-solid scrim instead.)
    enum Backdrop {
        static let blur: CGFloat = 7
        static let scrim: Double = 0.4
    }

    /// `BPWheel`, the spinning picker.
    enum Wheel {
        static let rowHeight: CGFloat = 34
        /// Rows visible on each side of the chosen one.
        static let rowsAbove = 2
    }

    /// Spacing of the background grid, in points.
    static let gridCell: CGFloat = 22
    /// Every Nth grid line is drawn brighter.
    static let gridMajorEvery = 4
}

// MARK: - Background

/// The navy field plus its faint drafting grid. Sits behind every screen.
///
/// Drawn as a `Shape` rather than a `Canvas` so SwiftUI can rasterize it once
/// and reuse it — it only changes when the accent does (a session starting or
/// ending), and it's covering the whole display.
struct BlueprintBackground: View {

    var body: some View {
        ZStack {
            BP.Color.base

            GridPattern(cell: BP.gridCell, majorEvery: BP.gridMajorEvery, major: false)
                .stroke(BP.Color.accent.opacity(0.045), lineWidth: 0.5)

            GridPattern(cell: BP.gridCell, majorEvery: BP.gridMajorEvery, major: true)
                .stroke(BP.Color.accent.opacity(0.075), lineWidth: 0.5)
        }
        .ignoresSafeArea()
    }
}

/// Straight ruled lines at a fixed pitch.
///
/// `major` splits the pattern in two passes: the minor pass skips the lines the
/// major pass draws, so the two strokes never overlap and double up.
private struct GridPattern: Shape {

    let cell: CGFloat
    let majorEvery: Int
    let major: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()

        var index = 0
        var x: CGFloat = 0
        while x <= rect.maxX {
            if isDrawn(index) {
                path.move(to: CGPoint(x: x, y: rect.minY))
                path.addLine(to: CGPoint(x: x, y: rect.maxY))
            }
            x += cell
            index += 1
        }

        index = 0
        var y: CGFloat = 0
        while y <= rect.maxY {
            if isDrawn(index) {
                path.move(to: CGPoint(x: rect.minX, y: y))
                path.addLine(to: CGPoint(x: rect.maxX, y: y))
            }
            y += cell
            index += 1
        }

        return path
    }

    private func isDrawn(_ index: Int) -> Bool {
        let isMajorLine = index % majorEvery == 0
        return major ? isMajorLine : !isMajorLine
    }
}

// MARK: - Surfaces

extension View {

    /// Standard panel: recessed fill, cyan hairline border, hard corners.
    func bpPanel(padding: CGFloat = BP.Space.md) -> some View {
        self
            .padding(padding)
            .background(BP.Color.panel.opacity(0.82))
            .overlay(
                RoundedRectangle(cornerRadius: BP.Radius.panel)
                    .strokeBorder(BP.Color.hairline, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: BP.Radius.panel))
    }

    /// Recessed field — text inputs and anything that should read as "inside".
    func bpWell(padding: CGFloat = BP.Space.sm) -> some View {
        self
            .padding(padding)
            .background(BP.Color.well)
            .overlay(
                RoundedRectangle(cornerRadius: BP.Radius.control)
                    .strokeBorder(BP.Color.hairlineFaint, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: BP.Radius.control))
    }

    /// Numeric entry field: recessed well, right-aligned so digits line up down
    /// a column of sets. Fixed width in a set row; `nil` lets a table column
    /// (Weekly Goals) size it instead.
    func bpField(width: CGFloat? = nil) -> some View {
        self
            .font(BP.Font.readout)
            .multilineTextAlignment(.trailing)
            .foregroundStyle(BP.Color.textPrimary)
            .frame(width: width)
            .bpWell(padding: BP.Space.xs)
    }

    /// Uppercase, tracked, secondary — the small caption above a value.
    func bpLabel(_ color: Color = BP.Color.textSecondary) -> some View {
        self
            .font(BP.Font.label)
            .textCase(.uppercase)
            .tracking(1.2)
            .foregroundStyle(color)
    }

    /// Applies the blueprint background and default text color to a screen.
    ///
    /// Apply this **inside** a `NavigationStack`, not around it: the stack and
    /// its scroll view paint their own opaque system background, which would
    /// cover the grid entirely. `scrollContentBackground(.hidden)` is bundled in
    /// for the same reason — it strips the default fill off any List/ScrollView
    /// below this point.
    func bpScreen() -> some View {
        self
            .scrollContentBackground(.hidden)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(BlueprintBackground())
            .foregroundStyle(BP.Color.textPrimary)
            .tint(BP.Color.accent)
    }
}

extension View {

    /// Drafting-style registration ticks in the four corners.
    ///
    /// Purely decorative, and the reason a panel reads as a technical drawing
    /// rather than a generic dark card. Use sparingly — on cards you can tap,
    /// not on every surface.
    func bpCornerMarks(_ color: Color = BP.Color.accent) -> some View {
        overlay(CornerMarks().stroke(color.opacity(0.5), lineWidth: 1))
    }
}

/// Four L-shaped ticks, inset from the corners of the frame.
private struct CornerMarks: Shape {

    var inset: CGFloat = 4
    var length: CGFloat = 7

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let r = rect.insetBy(dx: inset, dy: inset)

        // Each corner is drawn as two strokes meeting at a right angle.
        for corner in [(r.minX, r.minY, 1.0, 1.0),
                       (r.maxX, r.minY, -1.0, 1.0),
                       (r.minX, r.maxY, 1.0, -1.0),
                       (r.maxX, r.maxY, -1.0, -1.0)] {
            let (x, y, dx, dy) = corner
            path.move(to: CGPoint(x: x + length * dx, y: y))
            path.addLine(to: CGPoint(x: x, y: y))
            path.addLine(to: CGPoint(x: x, y: y + length * dy))
        }

        return path
    }
}

/// Full-width cyan rule. `faint` for row separators inside a panel.
struct BPRule: View {

    var faint = false

    var body: some View {
        Rectangle()
            .fill(faint ? BP.Color.hairlineFaint : BP.Color.hairline)
            .frame(height: 1)
    }
}

// MARK: - Controls

/// Outlined cyan button — the app's default action.
struct BPButtonStyle: ButtonStyle {

    var role: BPButtonRole = .normal
    var filled = false

    func makeBody(configuration: Configuration) -> some View {
        let color = role.color

        return configuration.label
            .font(BP.Font.label)
            .textCase(.uppercase)
            .tracking(1.2)
            .foregroundStyle(filled ? BP.Color.base : color)
            .padding(.horizontal, BP.Space.md)
            .padding(.vertical, BP.Space.sm)
            .frame(maxWidth: .infinity)
            .background(filled ? color : color.opacity(0.10))
            .overlay(
                RoundedRectangle(cornerRadius: BP.Radius.control)
                    .strokeBorder(color.opacity(filled ? 1 : 0.55), lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: BP.Radius.control))
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

enum BPButtonRole {
    case normal, destructive

    var color: Color {
        switch self {
        case .normal:      BP.Color.accent
        case .destructive: BP.Color.danger
        }
    }
}

extension ButtonStyle where Self == BPButtonStyle {
    static var bp: BPButtonStyle { BPButtonStyle() }
    static var bpFilled: BPButtonStyle { BPButtonStyle(filled: true) }
    static var bpDestructive: BPButtonStyle { BPButtonStyle(role: .destructive) }
    /// Solid red — the committing action in a confirmation, where the
    /// destructive choice has to be the loudest thing on screen.
    static var bpDestructiveFilled: BPButtonStyle {
        BPButtonStyle(role: .destructive, filled: true)
    }
}

// MARK: - Preview

#Preview {
    ScrollView {
        VStack(alignment: .leading, spacing: BP.Space.lg) {
            Text("PUSH").font(BP.Font.display)
            Text("Session").bpLabel()

            VStack(alignment: .leading, spacing: BP.Space.sm) {
                Text("BENCH_PRESS").font(BP.Font.heading)
                BPRule(faint: true)
                Text("01   135.0 lb  ×  08").font(BP.Font.readout)
                Text("02   135.0 lb  ×  08").font(BP.Font.readout)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .bpPanel()

            Button("Add Set") { }.buttonStyle(.bp)
            Button("Finish") { }.buttonStyle(.bpFilled)
            Button("Discard") { }.buttonStyle(.bpDestructive)
        }
        .padding()
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .bpScreen()
}

extension GoalProgress {
    /// The band's tint, for the progress figure's text only — see `BP.Color.goalLow`.
    var color: SwiftUI.Color {
        switch self {
        case .low:  BP.Color.goalLow
        case .mid:  BP.Color.goalMid
        case .near: BP.Color.goalNear
        case .met:  BP.Color.goalMet
        }
    }
}
