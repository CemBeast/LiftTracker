//
//  StartWorkoutView.swift
//  WorkoutTracker
//
//  Created by Cem Beyenal on 8/4/26.
//

import SwiftUI

/// Shown in the Workout tab when no session is in progress.
/// Tapping a split starts the workout immediately — no confirm step.
///
/// `[EDIT]` in the header puts the grid into a single edit mode, the way the
/// home screen does: one toggle, and inside it delete (the `[X]` in each card's
/// trailing corner), edit (tapping the card) and reorder (dragging it) are all
/// live at once. Splitting those into separate top-level buttons would be three
/// modes to be lost between instead of one.
struct StartWorkoutView: View {

    @Environment(WorkoutViewModel.self) private var vm

    /// One optional drives both sheets — `nil` closes, `.new` composes, and
    /// `.existing` edits. Two independent booleans could both be true at once,
    /// which `.sheet` resolves by silently dropping one.
    @State private var editorTarget: EditorTarget?
    @State private var pendingDeletion: Split?
    @State private var isEditing = false

    /// Every card's *slot* in `gridSpace`, measured before the drag offset is
    /// applied. Reorder hit-tests against these rather than doing arithmetic on
    /// the drag translation: grid rows are as tall as their tallest card, so
    /// there is no single row height to divide by.
    @State private var frames: [String: CGRect] = [:]
    @State private var draggingID: String?
    @State private var dragOffset: CGSize = .zero
    /// Where inside the card the finger landed, captured on the first drag
    /// update and held for the rest of it.
    @State private var grabDelta: CGSize?
    /// When the last swap fired, so a swap animation can finish before another
    /// one is allowed to start.
    @State private var lastSwap = Date.distantPast
    /// Bumped on every swap purely to drive a haptic tick.
    @State private var swapTick = 0

    /// One number for the swap animation and the cooldown that gates it — they
    /// have to agree or the thrash comes back.
    private static let swapDuration: TimeInterval = 0.26

    private static let gridSpace = "splitGrid"

    private enum EditorTarget: Identifiable {
        case new
        case existing(Split)

        var id: String {
            switch self {
            case .new: "new"
            case .existing(let split): split.id
            }
        }
    }

    /// Two explicit columns rather than `.adaptive(minimum: 150)`. Adaptive
    /// landed on two everywhere from an SE to a Pro Max anyway, but it decided
    /// that at layout time — pinning it makes the column count a constant the
    /// reorder code can rely on instead of something to measure back out.
    private let columns = [GridItem(.flexible(), spacing: BP.Space.md),
                           GridItem(.flexible(), spacing: BP.Space.md)]

    var body: some View {
        NavigationStack {
            ScrollView {
                if vm.splits.isEmpty {
                    emptyState
                } else {
                    grid
                }
            }
            // Once a card is lifted the gesture belongs to it; disabling scroll
            // stops a lost gesture from turning into a page scroll mid-drag.
            .scrollDisabled(draggingID != nil)
            .safeAreaInset(edge: .top, spacing: 0) { header }
            .bpScreen()
            .toolbar(.hidden, for: .navigationBar)
            // Nothing left to edit — drop the mode rather than leave the user
            // staring at a `[DONE]` over an empty screen.
            .onChange(of: vm.splits.isEmpty) { _, empty in
                if empty { isEditing = false }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: draggingID)
            .sensoryFeedback(.selection, trigger: swapTick)
            .sheet(item: $editorTarget) { target in
                switch target {
                case .new:
                    SplitEditorView { name, groups in
                        vm.addSplit(name: name, muscleGroups: groups)
                    }
                case .existing(let split):
                    SplitEditorView(editing: split) { name, groups in
                        vm.updateSplit(split.id, name: name, muscleGroups: groups)
                    }
                }
            }
            .bpConfirm(
                "Delete \(pendingDeletion?.name ?? "this split")?",
                message: "Workouts you've already logged with it are kept.",
                confirm: "Delete",
                cancel: "Keep",
                isPresented: .init(get: { pendingDeletion != nil },
                                   set: { if !$0 { pendingDeletion = nil } })
            ) { [target = pendingDeletion] in
                // Captured, not read: the action runs after the dialog dismisses,
                // and dismissing is what clears `pendingDeletion`.
                guard let target else { return }
                // Drop its measured slot too, or a dead rect keeps swallowing
                // drop targets in that corner of the grid.
                frames[target.id] = nil
                withAnimation(.snappy(duration: 0.2)) { vm.deleteSplit(target.id) }
            }
        }
    }

    // MARK: - Grid

    private var grid: some View {
        LazyVGrid(columns: columns, spacing: BP.Space.md) {
            ForEach(Array(vm.splits.enumerated()), id: \.element.id) { index, split in
                let isDragging = draggingID == split.id

                ZStack {
                    // The measuring probe, and the reason it isn't the card
                    // itself: `.offset` moves a view's reported frame in a
                    // named coordinate space. Measuring the card meant the
                    // drag offset was inside the reading used to *compute* the
                    // drag offset, so each frame cancelled the last one out and
                    // the card shook between two positions. This fills the same
                    // slot and is never offset, so it reports where the card
                    // belongs rather than where the finger has taken it.
                    Color.clear
                        .onGeometryChange(for: CGRect.self) {
                            $0.frame(in: .named(Self.gridSpace))
                        } action: {
                            frames[split.id] = $0
                        }

                    card(for: split, index: index + 1)
                        .contentShape(.rect)
                        .scaleEffect(isDragging ? 1.06 : 1)
                        .offset(isDragging ? dragOffset : .zero)
                        // A tap gesture rather than wrapping the card in a
                        // Button: the delete badge is itself a Button, and a
                        // Button inside a Button's label has famously
                        // unreliable hit-testing. A descendant Button beats an
                        // ancestor's tap gesture cleanly.
                        .onTapGesture {
                            guard draggingID == nil else { return }
                            if isEditing {
                                editorTarget = .existing(split)
                            } else {
                                vm.startWorkout(split: split)
                            }
                        }
                        .gesture(reorderGesture(for: split), isEnabled: isEditing)
                        // The held card stops jiggling — the same thing the
                        // home screen does. A card that both wobbles and tracks
                        // your finger reads as broken, not as picked up.
                        .modifier(Jiggle(active: isEditing && !isDragging,
                                         seed: Double(index % 3) / 3))
                }
                // Lifted cell floats over its neighbours as they slide.
                .zIndex(isDragging ? 1 : 0)
                // Applied to the whole cell, probe included, so the card and
                // its own measurement never disagree about where the slot is.
                // While held, that slot is still being animated out from under
                // it by every swap; the offset already pins the card to the
                // finger, so the slot underneath may as well move instantly.
                .transaction { if isDragging { $0.animation = nil } }
            }
        }
        .padding(.horizontal, BP.Space.lg)
        .padding(.vertical, BP.Space.md)
        .coordinateSpace(.named(Self.gridSpace))
    }

    private var emptyState: some View {
        VStack(spacing: BP.Space.sm) {
            Text("No Splits")
                .font(BP.Font.heading)
                .textCase(.uppercase)
                .tracking(0.8)
                .foregroundStyle(BP.Color.textSecondary)

            Text("Add one above to start logging.")
                .font(BP.Font.body)
                .foregroundStyle(BP.Color.textTertiary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .bpPanel(padding: BP.Space.xl)
        .padding(.horizontal, BP.Space.lg)
        .padding(.vertical, BP.Space.md)
    }

    // MARK: - Reorder

    /// A long press ahead of the drag, not a bare `DragGesture`. The grid lives
    /// in a `ScrollView`, which wins any race for an immediate pan — 0.18s is
    /// short enough to feel instant but long enough to claim the gesture.
    private func reorderGesture(for split: Split) -> some Gesture {
        LongPressGesture(minimumDuration: 0.18)
            .sequenced(before: DragGesture(coordinateSpace: .named(Self.gridSpace)))
            .onChanged { value in
                switch value {
                case .first(true):
                    draggingID = split.id
                case .second(_, let drag):
                    guard let drag else { return }
                    handleDrag(drag, of: split)
                default:
                    break
                }
            }
            .onEnded { _ in
                withAnimation(.snappy(duration: 0.22)) {
                    draggingID = nil
                    dragOffset = .zero
                }
                grabDelta = nil
            }
    }

    private func handleDrag(_ drag: DragGesture.Value, of split: Split) {
        guard let slot = frames[split.id] else { return }

        // Remember where inside the card the finger actually landed. Without
        // this the card centres itself on the finger the instant it lifts, so
        // grabbing a corner throws it half a card sideways before you've moved.
        let grab = grabDelta ?? CGSize(width: drag.location.x - slot.midX,
                                       height: drag.location.y - slot.midY)
        if grabDelta == nil { grabDelta = grab }

        // Measured against the slot rather than accumulated from
        // `drag.translation`: the slot moves out from under the card on every
        // swap, and a translation would drift by exactly that much.
        dragOffset = CGSize(width: drag.location.x - slot.midX - grab.width,
                            height: drag.location.y - slot.midY - grab.height)

        // A swap animates every card to a new slot, and `frames` reports those
        // positions as they animate — so without a cooldown the neighbours
        // sliding past the stationary finger each trigger another swap, and the
        // grid shakes itself apart. One swap per animation.
        guard Date.now.timeIntervalSince(lastSwap) > Self.swapDuration else { return }

        // Search `splits`, not `frames`, so a stale rect can never be a target.
        guard let target = vm.splits.first(where: {
                  $0.id != split.id && $0.dropRegion(in: frames)?.contains(drag.location) == true
              }),
              let from = vm.splits.firstIndex(where: { $0.id == split.id }),
              let to = vm.splits.firstIndex(where: { $0.id == target.id })
        else { return }

        lastSwap = .now
        withAnimation(.snappy(duration: Self.swapDuration)) {
            vm.moveSplit(from: from, to: to)
        }
        swapTick += 1
    }

    // MARK: - Header

    /// The add button rides *inside* the pinned header block rather than at the
    /// top of the scroll content, so it stays reachable once the list of splits
    /// grows past a screen.
    private var header: some View {
        VStack(spacing: BP.Space.md) {
            BPHeader(title: "Start", subtitle: subtitle) {
                HStack(spacing: BP.Space.md) {
                    BPStamp(text: Date.now.bpStamp)
                    // Hidden rather than removed when there's nothing to edit,
                    // so the datestamp doesn't slide sideways as splits come
                    // and go.
                    editToggle.opacity(vm.splits.isEmpty ? 0 : 1)
                        .allowsHitTesting(!vm.splits.isEmpty)
                }
            }

            Button("+ Add Split") { editorTarget = .new }
                .buttonStyle(.bp)
                .padding(.horizontal, BP.Space.lg)
        }
        .padding(.bottom, BP.Space.sm)
        .background(BP.Color.base.opacity(0.97).ignoresSafeArea(edges: .top))
    }

    /// The subtitle is the only place the drag is explained — a jiggling card
    /// says "you can delete this", not "you can move this".
    private var subtitle: String {
        isEditing ? "Tap to edit · hold to reorder" : "Select a split"
    }

    /// Same bracketed-token idiom as `[<]` and `[X]` elsewhere, so it reads as
    /// existing vocabulary rather than a new kind of control.
    private var editToggle: some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) { isEditing.toggle() }
        } label: {
            Text(isEditing ? "[DONE]" : "[EDIT]")
                .font(BP.Font.readout)
                .foregroundStyle(isEditing ? BP.Color.accent : BP.Color.textSecondary)
                .lineLimit(1)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Card

    private func card(for split: Split, index: Int) -> some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {

            // Index / count line — the drafting-sheet touch that makes the card
            // read as a catalogued item rather than a button.
            HStack(spacing: BP.Space.xs) {
                Text(String(format: "%02d", index))
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.accent.opacity(0.75))
                    // Reorder mutates the array under the finger, so this is the
                    // running position, not a snapshot. The numeric transition
                    // rolls the digits instead of hard-cutting them.
                    .contentTransition(.numericText())

                Spacer(minLength: 0)

                countOrDelete(for: split)
            }

            Text(split.name)
                .font(BP.Font.heading)
                .textCase(.uppercase)
                .tracking(0.8)
                .foregroundStyle(BP.Color.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .fixedSize(horizontal: false, vertical: true)

            BPRule(faint: true)

            Text(muscleSummary(for: split))
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textSecondary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        // maxHeight fills the row's height, so both cards in a row match even
        // when one has a longer muscle list.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .bpPanel()
        .bpCornerMarks(isEditing ? BP.Color.danger : BP.Color.accent)
    }

    /// Delete takes over the group counter's corner rather than the index's.
    /// The index has to stay visible and keep counting while you drag a card
    /// around, and the group count is the one thing on the card you don't need
    /// while rearranging.
    private func countOrDelete(for split: Split) -> some View {
        ZStack(alignment: .trailing) {
            Text("\(split.muscleGroups.count) GRP")
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textTertiary)
                .lineLimit(1)
                .opacity(isEditing ? 0 : 1)

            Button {
                pendingDeletion = split
            } label: {
                Text("[X]")
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.danger)
                    // Padded out to a usable target, then pulled back out of the
                    // layout so the row keeps its height. The extra area grows
                    // into the panel's own inset, so `bpPanel`'s clip never eats
                    // it.
                    .padding(BP.Space.sm)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .padding(-BP.Space.sm)
            .opacity(isEditing ? 1 : 0)
            .allowsHitTesting(isEditing)
        }
    }

    private func muscleSummary(for split: Split) -> String {
        if split.muscleGroups.count == MuscleGroup.allCases.count {
            return "All groups"
        }
        return split.muscleGroups.map(\.displayName).joined(separator: " · ")
    }
}

private extension Split {

    /// A card's slot shrunk to its middle. Requiring the finger to reach the
    /// centre of a neighbour before swapping gives the reorder hysteresis: a
    /// finger resting near a boundary can't flip back and forth across it, and
    /// after a swap the finger is deep inside the card's *own* new slot rather
    /// than still grazing the neighbour it just displaced.
    func dropRegion(in frames: [String: CGRect]) -> CGRect? {
        guard let frame = frames[id] else { return nil }
        return frame.insetBy(dx: frame.width * 0.28, dy: frame.height * 0.28)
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

#Preview {
    StartWorkoutView()
        .environment(WorkoutViewModel())
}
