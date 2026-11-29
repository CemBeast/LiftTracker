//
//  BPReorder.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/24/26.
//

import SwiftUI

/// Drag-to-reorder for a grid of cards, in the home-screen idiom: hold a card
/// until it lifts, drag it over a neighbour to displace it, let go to drop.
///
/// Hand-rolled rather than `.draggable`/`.dropDestination`, whose system lift
/// preview — rounded rect, system shadow, springboard bounce — is the one piece
/// of chrome that can't be restyled, and would break the theme every time you
/// picked something up.
///
/// Usage: one `BPReorder` per grid, held by the screen as `@State`; wrap each
/// cell in a `BPReorderCell`; put `.bpReorderSpace(reorder)` on the grid so the
/// cells share a coordinate space to measure themselves in.
@Observable
final class BPReorder {

    /// Every cell's *slot*, keyed by id. Reorder hit-tests against these rather
    /// than doing arithmetic on the drag translation: grid rows are as tall as
    /// their tallest card, so there is no single row height to divide by.
    fileprivate var frames: [String: CGRect] = [:]

    fileprivate(set) var draggingID: String?
    fileprivate var dragOffset: CGSize = .zero
    /// Where inside the card the finger landed, captured on the first drag
    /// update and held for the rest of it.
    fileprivate var grabDelta: CGSize?
    /// When the last swap fired, so a swap animation can finish before another
    /// one is allowed to start.
    fileprivate var lastSwap: Date = .distantPast
    /// Bumped on every swap purely to drive a haptic tick.
    fileprivate var swapTick = 0

    var isDragging: Bool { draggingID != nil }

    /// One number for the swap animation and the cooldown that gates it — they
    /// have to agree or the thrash comes back.
    static let swapDuration: TimeInterval = 0.26
    static let space = "bpReorder"

    /// Picks a card up. Called once the hold is recognised.
    func lift(_ id: String) {
        draggingID = id
    }

    /// Puts the lifted card down, whatever ended the gesture. Safe to call
    /// twice or with nothing lifted.
    func endDrag() {
        withAnimation(.snappy(duration: 0.22)) {
            draggingID = nil
            dragOffset = .zero
        }
        grabDelta = nil
    }

    /// Call when a card is removed, or its dead rect keeps swallowing drop
    /// targets in that corner of the grid.
    func forget(_ id: String) {
        frames[id] = nil
    }

    /// A card's slot shrunk to its middle. Requiring the finger to reach the
    /// centre of a neighbour before swapping gives the reorder hysteresis: a
    /// finger resting near a boundary can't flip back and forth across it, and
    /// after a swap the finger is deep inside the card's *own* new slot rather
    /// than still grazing the neighbour it just displaced.
    fileprivate func dropRegion(of id: String) -> CGRect? {
        guard let frame = frames[id] else { return nil }
        return frame.insetBy(dx: frame.width * 0.28, dy: frame.height * 0.28)
    }
}

extension View {

    /// Put this on the grid itself. It names the coordinate space the cells
    /// measure themselves in, and carries the two haptics — a tick on lift and
    /// drop, a lighter one on each swap.
    func bpReorderSpace(_ reorder: BPReorder) -> some View {
        coordinateSpace(.named(BPReorder.space))
            .sensoryFeedback(.impact(weight: .light), trigger: reorder.draggingID)
            .sensoryFeedback(.selection, trigger: reorder.swapTick)
    }
}

// MARK: - Cell

/// One draggable cell. Owns the lift, the jiggle and the hit-testing; the
/// content is whatever card the screen wants to show.
struct BPReorderCell<Content: View>: View {

    let id: String
    /// The ids in their current order, for resolving a drop into indices.
    let order: [String]
    let isEditing: Bool
    /// 0...1, detunes this card's jiggle so the grid doesn't rock in lockstep.
    let seed: Double
    let reorder: BPReorder
    let onMove: (Int, Int) -> Void
    @ViewBuilder var content: Content

    /// True for as long as a finger is on this cell's gesture. SwiftUI resets
    /// it however the gesture finishes — ended, failed *or cancelled* — which
    /// `onEnded` doesn't cover: a sequenced gesture whose drag never starts
    /// (hold until it lifts, let go without moving) or that is switched off
    /// mid-hold (tapping Done) is cancelled, not ended. Before this, either
    /// left the card lifted and the screen's scrolling disabled for good.
    @GestureState private var isHeld = false

    private var isDragging: Bool { reorder.draggingID == id }

    var body: some View {
        ZStack {
            // The measuring probe, and the reason it isn't the card itself:
            // `.offset` moves a view's reported frame in a named coordinate
            // space. Measuring the card would put the drag offset inside the
            // reading used to *compute* the drag offset, so each frame cancels
            // the last one out and the card shakes between two positions. This
            // fills the same slot and is never offset, so it reports where the
            // card belongs rather than where the finger has taken it.
            Color.clear
                .onGeometryChange(for: CGRect.self) {
                    $0.frame(in: .named(BPReorder.space))
                } action: {
                    reorder.frames[id] = $0
                }

            content
                .scaleEffect(isDragging ? 1.06 : 1)
                .offset(isDragging ? reorder.dragOffset : .zero)
                .gesture(gesture, isEnabled: isEditing)
                .onChange(of: isHeld) { _, held in
                    if !held && isDragging { reorder.endDrag() }
                }
                // Done while a card is up: drop it rather than leave it
                // floating over a list that's no longer being edited.
                .onChange(of: isEditing) { _, editing in
                    if !editing && isDragging { reorder.endDrag() }
                }
                // The held card stops jiggling — the same thing the home screen
                // does. A card that both wobbles and tracks your finger reads as
                // broken, not as picked up.
                .modifier(Jiggle(active: isEditing && !isDragging, seed: seed))
        }
        // Lifted cell floats over its neighbours as they slide.
        .zIndex(isDragging ? 1 : 0)
        // Applied to the whole cell, probe included, so the card and its own
        // measurement never disagree about where the slot is. While held, that
        // slot is still being animated out from under it by every swap; the
        // offset already pins the card to the finger, so the slot underneath
        // may as well move instantly.
        .transaction { if isDragging { $0.animation = nil } }
    }

    // MARK: Gesture

    /// A long press ahead of the drag, not a bare `DragGesture`. These grids
    /// live in a `ScrollView`, which wins any race for an immediate pan — 0.18s
    /// is short enough to feel instant but long enough to claim the gesture.
    private var gesture: some Gesture {
        LongPressGesture(minimumDuration: 0.18)
            .sequenced(before: DragGesture(coordinateSpace: .named(BPReorder.space)))
            .updating($isHeld) { _, held, _ in held = true }
            .onChanged { value in
                switch value {
                case .first(true):
                    reorder.lift(id)
                case .second(_, let drag):
                    guard let drag else { return }
                    handleDrag(drag)
                default:
                    break
                }
            }
            .onEnded { _ in reorder.endDrag() }
    }

    private func handleDrag(_ drag: DragGesture.Value) {
        guard let slot = reorder.frames[id] else { return }

        // Remember where inside the card the finger actually landed. Without
        // this the card centres itself on the finger the instant it lifts, so
        // grabbing a corner throws it half a card sideways before you've moved.
        let grab = reorder.grabDelta ?? CGSize(width: drag.location.x - slot.midX,
                                               height: drag.location.y - slot.midY)
        if reorder.grabDelta == nil { reorder.grabDelta = grab }

        // Measured against the slot rather than accumulated from
        // `drag.translation`: the slot moves out from under the card on every
        // swap, and a translation would drift by exactly that much.
        reorder.dragOffset = CGSize(width: drag.location.x - slot.midX - grab.width,
                                    height: drag.location.y - slot.midY - grab.height)

        // A swap animates every card to a new slot, and the probes report those
        // positions as they animate — so without a cooldown the neighbours
        // sliding past the stationary finger each trigger another swap, and the
        // grid shakes itself apart. One swap per animation.
        guard Date.now.timeIntervalSince(reorder.lastSwap) > BPReorder.swapDuration else { return }

        guard let targetID = order.first(where: {
                  $0 != id && reorder.dropRegion(of: $0)?.contains(drag.location) == true
              }),
              let from = order.firstIndex(of: id),
              let to = order.firstIndex(of: targetID)
        else { return }

        reorder.lastSwap = .now
        withAnimation(.snappy(duration: BPReorder.swapDuration)) { onMove(from, to) }
        reorder.swapTick += 1
    }
}

// MARK: - Jiggle

/// The home-screen wobble. Amplitude is deliberately tiny — a blueprint card is
/// a drawing pinned to a board, and the 3° swing iOS uses on app icons reads as
/// slapstick against straight hairlines and monospaced type.
private struct Jiggle: ViewModifier {

    let active: Bool
    /// 0...1. Detunes each card's period slightly so they drift out of phase
    /// with each other — cards rocking in lockstep look like one animated sheet
    /// rather than a set of loose objects.
    let seed: Double

    @State private var angle: Double = 0

    private let amplitude: Double = 0.55

    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(angle))
            .onChange(of: active, initial: true) { _, isActive in
                if isActive {
                    angle = -amplitude
                    withAnimation(.easeInOut(duration: 0.14 + seed * 0.04)
                        .repeatForever(autoreverses: true)) {
                        angle = amplitude
                    }
                } else {
                    // A plain animation replaces the repeating one; without this
                    // the card keeps rocking after `[DONE]`.
                    withAnimation(.easeOut(duration: 0.12)) { angle = 0 }
                }
            }
    }
}
