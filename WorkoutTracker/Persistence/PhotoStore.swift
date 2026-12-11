//
//  PhotoStore.swift
//  WorkoutTracker
//

import Foundation
import ImageIO
import Photos
import UniformTypeIdentifiers

/// The progress-photo files. `measurements.json` holds only filenames; the
/// JPEGs live here, in two folders:
///
/// - **staging** (in `tmp/`): a photo taken or picked in the log sheet before
///   Save. Cancel deletes it; nothing saved points at it.
/// - **photos** (in Documents): committed. Only `commit` moves a file in, and
///   `commit`/`delete`/`sweep` are the only ways one leaves.
///
/// That split is what lets the log sheet keep its "nothing saved until Save"
/// rule for photos, which unlike numbers can't sit in `@State`.
///
/// `nonisolated` and stateless beyond two URLs, so the camera can stage from
/// a background task.
nonisolated final class PhotoStore: Sendable {

    enum Failure: Error, Equatable {
        /// ImageIO couldn't read the data as an image.
        case undecodable
    }

    static let shared = PhotoStore(
        photosDirectory: URL.documentsDirectory.appending(path: "photos"),
        stagingDirectory: URL.temporaryDirectory.appending(path: "photo-staging"))

    /// Long edge of a stored photo. A phone screen is ~1300 px tall in a
    /// side-by-side column; 2048 leaves room to look closer without keeping
    /// a 12 MP original (~400 KB instead of ~4 MB).
    static let maxPixel = 2048
    static let quality = 0.8

    private let photosDirectory: URL
    private let stagingDirectory: URL

    init(photosDirectory: URL, stagingDirectory: URL) {
        self.photosDirectory = photosDirectory
        self.stagingDirectory = stagingDirectory
    }

    private var fm: FileManager { .default }

    // MARK: - Encoding

    /// Any image ImageIO reads (JPEG, HEIC, PNG…) → an upright JPEG no longer
    /// than `maxPixel`. The thumbnail call bakes the EXIF orientation into the
    /// pixels, so the stored file never depends on a rotation flag.
    static func normalizedJPEG(from data: Data, maxPixel: Int = maxPixel) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetCount(source) > 0 else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }

        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(dest, image,
                                   [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return out as Data
    }

    // MARK: - Lifecycle

    /// Normalizes `data` and writes it to staging. Returns the new filename.
    func stage(_ data: Data) throws -> String {
        guard let jpeg = Self.normalizedJPEG(from: data) else { throw Failure.undecodable }
        try fm.createDirectory(at: stagingDirectory, withIntermediateDirectories: true)
        let name = "\(UUID().uuidString).jpg"
        try jpeg.write(to: stagingDirectory.appending(path: name), options: .atomic)
        return name
    }

    /// Where a file is right now — staging first, so a sheet's fresh photo
    /// shows before Save. `nil` if it's in neither.
    func url(for filename: String) -> URL? {
        for dir in [stagingDirectory, photosDirectory] {
            let url = dir.appending(path: filename)
            if fm.fileExists(atPath: url.path) { return url }
        }
        return nil
    }

    /// Called on Save, before the JSON is written: staged files `new` uses
    /// move into photos; files `old` used that `new` doesn't are deleted.
    func commit(_ new: MeasurementEntry, replacing old: MeasurementEntry?) {
        try? fm.createDirectory(at: photosDirectory, withIntermediateDirectories: true)
        for name in new.photoFilenames {
            let staged = stagingDirectory.appending(path: name)
            guard fm.fileExists(atPath: staged.path) else { continue }
            let target = photosDirectory.appending(path: name)
            try? fm.removeItem(at: target)
            try? fm.moveItem(at: staged, to: target)
        }
        for name in (old?.photoFilenames ?? []).subtracting(new.photoFilenames) {
            try? fm.removeItem(at: photosDirectory.appending(path: name))
        }
    }

    /// Cancel: deletes these names from staging only. A committed file with
    /// the same name is someone's saved photo and is left alone.
    func discard(_ filenames: Set<String>) {
        for name in filenames {
            try? fm.removeItem(at: stagingDirectory.appending(path: name))
        }
    }

    func delete(_ entry: MeasurementEntry) {
        for name in entry.photoFilenames {
            try? fm.removeItem(at: photosDirectory.appending(path: name))
        }
    }

    // MARK: - Camera roll

    /// Asks for add-only Photos access — the mild prompt that can't read the
    /// library. A named album would need full access, so there isn't one.
    static func requestCameraRollAccess() async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        return status == .authorized || status == .limited
    }

    /// Copies a photo into the camera roll. Best effort: the photo is already
    /// safe in the app, so a failure here is only a missed copy.
    func copyToCameraRoll(_ filename: String) async {
        guard let url = url(for: filename),
              await Self.requestCameraRollAccess() else { return }
        try? await PHPhotoLibrary.shared().performChanges {
            PHAssetCreationRequest.forAsset().addResource(with: .photo, fileURL: url, options: nil)
        }
    }

    /// Launch cleanup: anything in photos no entry references (a crash
    /// between the move and the JSON write) goes, and staging is emptied.
    func sweep(keeping: Set<String>) {
        let names = (try? fm.contentsOfDirectory(atPath: photosDirectory.path)) ?? []
        for name in names where !keeping.contains(name) {
            try? fm.removeItem(at: photosDirectory.appending(path: name))
        }
        try? fm.removeItem(at: stagingDirectory)
    }
}

/// The staged photos of one open log sheet, cleaned up when the sheet goes.
///
/// Held in the sheet's `@State`, so `deinit` runs however the sheet closes:
/// `[X]`, swipe-down, Delete. `onDisappear` can't do this job — it also fires
/// when a full-screen cover (the camera, a `bpConfirm`) opens on top, which
/// would delete photos the sheet is still showing.
///
/// After Save, whatever the entry used has already moved out of staging, so
/// discarding every name is correct either way: only leftovers (a photo taken
/// and then replaced before Save) are still there to delete.
nonisolated final class PhotoStagingSession {
    private let store: PhotoStore
    private var names: Set<String> = []

    init(store: PhotoStore = .shared) {
        self.store = store
    }

    func add(_ filename: String) {
        names.insert(filename)
    }

    /// Call right after Save's commit: deletes the leftovers now rather than
    /// whenever SwiftUI frees the state.
    func settle() {
        store.discard(names)
        names = []
    }

    deinit {
        store.discard(names)
    }
}
