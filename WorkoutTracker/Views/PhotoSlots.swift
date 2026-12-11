//
//  PhotoSlots.swift
//  WorkoutTracker
//

import PhotosUI
import SwiftUI

/// One progress photo in the shared 3:4 frame — a log-sheet slot, a calendar
/// day's preview, a compare column. Decoded off the main thread through
/// `PhotoImageCache` at the size asked for.
struct PhotoThumbnail: View {
    let filename: String?
    /// Top-left stamp, e.g. `FRNT`.
    var caption: String? = nil
    /// Shown centred when there's no photo.
    var emptyGlyph: String? = nil
    var highlighted = false
    var maxPixel: CGFloat = BP.Photo.thumbnailPixels
    /// `.fill` crops to the frame (slots, grids); `.fit` shows the whole
    /// photo (the full-screen viewer).
    var contentMode: ContentMode = .fill

    @State private var image: UIImage?

    var body: some View {
        Rectangle()
            .fill(BP.Color.well)
            .aspectRatio(BP.Photo.aspect, contentMode: .fit)
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: contentMode)
                        // `.fill` overflows the frame; clipping hides that
                        // but doesn't stop it catching taps (it was stealing
                        // the pose picker's taps on Compare).
                        .allowsHitTesting(false)
                } else if filename == nil, let emptyGlyph {
                    Text(emptyGlyph)
                        .font(BP.Font.title)
                        .foregroundStyle(BP.Color.textTertiary)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: BP.Radius.control))
            .contentShape(.rect)
            .overlay(
                RoundedRectangle(cornerRadius: BP.Radius.control)
                    .strokeBorder(highlighted ? BP.Color.accent : BP.Color.hairlineFaint, lineWidth: 1)
            )
            .overlay(alignment: .topLeading) {
                if let caption {
                    Text(caption)
                        .font(BP.Font.micro)
                        .tracking(1.2)
                        .foregroundStyle(highlighted ? BP.Color.accent : BP.Color.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .padding(.horizontal, BP.Space.xs)
                        .background(BP.Color.base.opacity(0.75))
                        .padding(BP.Space.xs)
                }
            }
            .task(id: "\(filename ?? "")#\(maxPixel)") { await load() }
    }

    private func load() async {
        guard let filename, let url = PhotoStore.shared.url(for: filename) else {
            image = nil
            return
        }
        let px = maxPixel
        image = await Task.detached(priority: .userInitiated) {
            PhotoImageCache.shared.image(for: url, maxPixel: px)
        }.value
    }
}

/// A photo filling the screen, whole (not cropped). Tap anywhere to close.
struct PhotoViewer: View {
    let filename: String
    let title: String

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: BP.Space.md) {
            HStack {
                Text(title).bpLabel(BP.Color.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: BP.Space.sm)
                Text("[X]")
                    .font(BP.Font.readout)
                    .foregroundStyle(BP.Color.textSecondary)
            }
            PhotoThumbnail(filename: filename,
                           maxPixel: CGFloat(PhotoStore.maxPixel),
                           contentMode: .fit)
            Spacer(minLength: 0)
        }
        .padding(BP.Space.lg)
        .bpScreen()
        .contentShape(.rect)
        .onTapGesture { dismiss() }
    }
}

/// The log sheet's FRNT / SIDE / BACK row. Tap a slot to select it; the
/// actions for that slot appear underneath — Camera / Library when empty,
/// Retake / Library / Remove when filled. An inline row rather than a menu:
/// `confirmationDialog` brings stock chrome, and the row keeps the choice
/// next to the slot it acts on.
struct PhotoSlots: View {
    @Binding var photos: [PhotoPose: String]
    /// `nil` hides Camera/Retake (no camera wired up).
    let onCamera: ((PhotoPose) -> Void)?
    /// Every newly staged filename, so the sheet can clean it up.
    let onStaged: (String) -> Void

    @State private var selected: PhotoPose?
    @State private var pickingFor: PhotoPose?
    @State private var showingPicker = false
    @State private var pickerItem: PhotosPickerItem?
    @State private var loading: PhotoPose?
    @State private var failure: String?

    var body: some View {
        VStack(alignment: .leading, spacing: BP.Space.sm) {
            Text("Photos").bpLabel()
            Text("Same spot, same light, same time of day — relaxed, arms at your sides.")
                .font(BP.Font.micro)
                .foregroundStyle(BP.Color.textTertiary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: BP.Space.sm) {
                ForEach(PhotoPose.allCases) { pose in
                    slot(pose)
                }
            }

            if let pose = selected { actions(for: pose) }

            if let failure {
                Text(failure).bpLabel(BP.Color.textSecondary)
            }
        }
        .photosPicker(isPresented: $showingPicker, selection: $pickerItem, matching: .images)
        .onChange(of: pickerItem) { _, item in
            guard let item, let pose = pickingFor else { return }
            Task { await load(item, into: pose) }
        }
    }

    private func slot(_ pose: PhotoPose) -> some View {
        Button {
            withAnimation(.snappy(duration: 0.2)) {
                selected = selected == pose ? nil : pose
            }
        } label: {
            PhotoThumbnail(filename: photos[pose],
                           caption: pose.short,
                           emptyGlyph: loading == pose ? "…" : "+",
                           highlighted: selected == pose)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(pose.title) photo\(photos[pose] == nil ? ", empty" : "")")
    }

    private func actions(for pose: PhotoPose) -> some View {
        let filled = photos[pose] != nil
        return HStack(spacing: BP.Space.sm) {
            if let onCamera {
                Button(filled ? "Retake" : "Camera") {
                    selected = nil
                    onCamera(pose)
                }
                .buttonStyle(.bp)
            }
            Button("Library") {
                selected = nil
                pickingFor = pose
                showingPicker = true
            }
            .buttonStyle(.bp)
            if filled {
                Button("Remove") {
                    photos[pose] = nil
                    selected = nil
                }
                .buttonStyle(.bpDestructive)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private func load(_ item: PhotosPickerItem, into pose: PhotoPose) async {
        loading = pose
        defer {
            loading = nil
            pickerItem = nil
        }
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                throw PhotoStore.Failure.undecodable
            }
            let name = try await Task.detached(priority: .userInitiated) {
                try PhotoStore.shared.stage(data)
            }.value
            onStaged(name)
            photos[pose] = name
            failure = nil
        } catch {
            failure = "Couldn't read that photo — try another"
        }
    }
}
