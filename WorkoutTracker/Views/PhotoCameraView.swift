//
//  PhotoCameraView.swift
//  WorkoutTracker
//

import SwiftUI

/// The progress camera, opened full-screen from a log-sheet slot.
///
/// Three things make two dates' photos comparable, and they're all here:
/// - **Ghost** — the last photo of this pose, faint over the preview, so you
///   stand where you stood last time.
/// - **Timer** — 3 or 10 seconds, because a back photo can't be taken holding
///   the phone.
/// - **One pass** — after USE it moves to the next empty pose, so front, side
///   and back are taken in the same light, minutes apart.
///
/// Every shot goes through `PhotoStore.stage` and is reported with
/// `onStaged` before anything else, so the log sheet's staging session owns
/// it even if the camera is closed mid-review.
struct PhotoCameraView: View {

    let startPose: PhotoPose
    /// Poses already filled in the sheet — skipped by auto-advance.
    let filled: Set<PhotoPose>
    let ghostFor: (PhotoPose) -> String?
    let onStaged: (String) -> Void
    let onUse: (PhotoPose, String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    @AppStorage("photo-ghost") private var showGhost = true
    @AppStorage("photo-timer") private var timerSeconds = 0
    /// Also copy each USE'd shot to the camera roll. Off by default: progress
    /// photos are private, and the app keeps its own copy either way.
    @AppStorage("photo-save-to-library") private var saveToLibrary = false

    @State private var camera = CameraSession()
    @State private var pose: PhotoPose
    @State private var done: Set<PhotoPose>
    /// A shot waiting for RETAKE / USE.
    @State private var review: String?
    @State private var countdown: Int?
    @State private var shooting: Task<Void, Never>?
    @State private var failure: String?

    init(startPose: PhotoPose, filled: Set<PhotoPose>,
         ghostFor: @escaping (PhotoPose) -> String?,
         onStaged: @escaping (String) -> Void,
         onUse: @escaping (PhotoPose, String) -> Void) {
        self.startPose = startPose
        self.filled = filled
        self.ghostFor = ghostFor
        self.onStaged = onStaged
        self.onUse = onUse
        _pose = State(initialValue: startPose)
        // The start pose is being (re)taken, so it doesn't count as done.
        _done = State(initialValue: filled.subtracting([startPose]))
    }

    var body: some View {
        VStack(spacing: BP.Space.md) {
            topBar
            frame
            if review == nil { controls }
            if let failure { Text(failure).bpLabel(BP.Color.textSecondary) }
            Spacer(minLength: 0)
            bottomBar
        }
        .padding(.horizontal, BP.Space.lg)
        .padding(.vertical, BP.Space.md)
        .bpScreen()
        .task { await camera.start() }
        .onDisappear {
            shooting?.cancel()
            camera.stop()
        }
        .statusBarHidden()
    }

    // MARK: - Top

    private var topBar: some View {
        HStack(spacing: BP.Space.sm) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Progress Photo").bpLabel()
                Text(pose.title.uppercased())
                    .font(BP.Font.title)
                    .foregroundStyle(BP.Color.accent)
            }
            Spacer(minLength: BP.Space.sm)
            Text(progressStamp)
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textTertiary)
            Button { dismiss() } label: {
                Text("[DONE]")
                    .font(BP.Font.readout)
                    .foregroundStyle(BP.Color.accent)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    /// `FRNT ✓ SIDE · BACK ·`
    private var progressStamp: String {
        PhotoPose.allCases
            .map { "\($0.short) \(done.contains($0) ? "✓" : "·")" }
            .joined(separator: " ")
    }

    // MARK: - Frame

    private var frame: some View {
        Rectangle()
            .fill(BP.Color.well)
            .aspectRatio(BP.Photo.aspect, contentMode: .fit)
            .overlay { frameContent }
            .clipShape(RoundedRectangle(cornerRadius: BP.Radius.control))
            .overlay(
                RoundedRectangle(cornerRadius: BP.Radius.control)
                    .strokeBorder(BP.Color.hairline, lineWidth: 1)
            )
            .bpCornerMarks()
            .overlay(alignment: .topLeading) {
                Text(pose.short)
                    .font(BP.Font.micro)
                    .tracking(1.2)
                    .foregroundStyle(BP.Color.accent)
                    .padding(.horizontal, BP.Space.xs)
                    .background(BP.Color.base.opacity(0.75))
                    .padding(BP.Space.md)
            }
            // Leaves room for the controls on an SE without scrolling.
            .layoutPriority(-1)
    }

    @ViewBuilder
    private var frameContent: some View {
        if let review {
            PhotoThumbnail(filename: review, maxPixel: CGFloat(PhotoStore.maxPixel))
        } else {
            switch camera.state {
            case .starting:
                Text("Starting camera…").bpLabel(BP.Color.textTertiary)
            case .unavailable:
                notice("No camera here",
                       "This device has no camera — close this and use Library instead.")
            case .denied:
                VStack(spacing: BP.Space.md) {
                    notice("Camera access is off",
                           "Allow it in Settings to take progress photos, or use Library.")
                    Button("Open Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .buttonStyle(.bp)
                    .padding(.horizontal, BP.Space.lg)
                }
            case .ready:
                ZStack {
                    CameraPreview(session: camera.session)
                    if showGhost, let ghost = ghostFor(pose) {
                        PhotoThumbnail(filename: ghost, maxPixel: CGFloat(PhotoStore.maxPixel))
                            // The front preview is a mirror; the ghost has to
                            // be one too, or you'd line up the wrong way round.
                            .scaleEffect(x: camera.isFront ? -1 : 1)
                            .opacity(BP.Photo.ghostOpacity)
                            .allowsHitTesting(false)
                    }
                    if let countdown {
                        Text("\(countdown)")
                            .font(BP.Font.figure)
                            .foregroundStyle(BP.Color.accent)
                            .padding(BP.Space.lg)
                            .background(BP.Color.base.opacity(0.6))
                            .contentTransition(.numericText(countsDown: true))
                    }
                }
            }
        }
    }

    private func notice(_ title: String, _ body: String) -> some View {
        VStack(spacing: BP.Space.sm) {
            Text(title).bpLabel(BP.Color.accent)
            Text(body)
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(BP.Space.lg)
    }

    // MARK: - Controls

    private var controls: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            BPSegmented(options: [(0, "No timer"), (3, "3s"), (10, "10s")],
                        selection: $timerSeconds)
            // Wraps on an SE rather than clipping the third chip.
            BPFlow(spacing: BP.Space.sm) {
                BPChip(label: "Ghost", isActive: showGhost) { showGhost.toggle() }
                    .opacity(ghostFor(pose) == nil ? 0.5 : 1)
                BPChip(label: camera.isFront ? "Front cam" : "Rear cam",
                       isActive: false) { camera.flip() }
                    .disabled(camera.state != .ready || countdown != nil)
                BPChip(label: "Save to Photos", isActive: saveToLibrary) { toggleSaveToLibrary() }
            }
            if ghostFor(pose) == nil {
                Text("No earlier \(pose.title.lowercased()) photo to line up with yet")
                    .font(BP.Font.micro)
                    .foregroundStyle(BP.Color.textTertiary)
            }
        }
    }

    // MARK: - Bottom

    @ViewBuilder
    private var bottomBar: some View {
        if let review {
            HStack(spacing: BP.Space.sm) {
                Button("Retake") { self.review = nil }
                    .buttonStyle(.bp)
                Button(nextPose == nil ? "Use" : "Use · Next \(nextPose!.short)") { use(review) }
                    .buttonStyle(.bpFilled)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        } else {
            Button(countdown == nil ? "Take Photo" : "Cancel Timer") { shutter() }
                .buttonStyle(.bpFilled)
                .disabled(camera.state != .ready)
                .opacity(camera.state == .ready ? 1 : 0.5)
        }
    }

    /// The next pose after this one that isn't done yet, wrapping once.
    private var nextPose: PhotoPose? {
        let all = PhotoPose.allCases
        guard let i = all.firstIndex(of: pose) else { return nil }
        return (1..<all.count)
            .map { all[(i + $0) % all.count] }
            .first { !done.contains($0) }
    }

    private func shutter() {
        if shooting != nil {
            shooting?.cancel()
            shooting = nil
            countdown = nil
            return
        }
        failure = nil
        shooting = Task {
            defer { shooting = nil; countdown = nil }
            var left = timerSeconds
            while left > 0 {
                withAnimation { countdown = left }
                try? await Task.sleep(for: .seconds(1))
                if Task.isCancelled { return }
                left -= 1
            }
            countdown = nil
            do {
                let data = try await camera.capture()
                let name = try await Task.detached(priority: .userInitiated) {
                    try PhotoStore.shared.stage(data)
                }.value
                onStaged(name)
                review = name
            } catch {
                failure = "Couldn't take that photo — try again"
            }
        }
    }

    /// Asks for access when turned on, so a refusal shows here — not later,
    /// after the camera has closed and nobody would see the message.
    private func toggleSaveToLibrary() {
        if saveToLibrary {
            saveToLibrary = false
            return
        }
        Task {
            if await PhotoStore.requestCameraRollAccess() {
                saveToLibrary = true
                failure = nil
            } else {
                failure = "Photos access is off — allow it in Settings to save copies"
            }
        }
    }

    private func use(_ name: String) {
        onUse(pose, name)
        if saveToLibrary {
            // Detached from the view: the copy finishes even if this was the
            // last pose and the camera closes now.
            Task.detached { await PhotoStore.shared.copyToCameraRoll(name) }
        }
        done.insert(pose)
        review = nil
        if let next = nextPose {
            pose = next
        } else {
            dismiss()
        }
    }
}
