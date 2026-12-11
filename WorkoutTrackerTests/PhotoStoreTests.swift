//
//  PhotoStoreTests.swift
//  WorkoutTrackerTests
//

import Foundation
import ImageIO
import Testing
import UIKit
@testable import WorkoutTracker

/// Pins the photo file lifecycle: nothing lands in `photos/` until Save,
/// nothing is left behind after a cancel, a replace or a delete.
struct PhotoStoreTests {

    private let root = URL.temporaryDirectory.appending(path: "PhotoStoreTests-\(UUID().uuidString)")
    private var photosDir: URL { root.appending(path: "photos") }
    private var stagingDir: URL { root.appending(path: "staging") }

    private func makeStore() -> PhotoStore {
        PhotoStore(photosDirectory: photosDir, stagingDirectory: stagingDir)
    }

    private func png(width: Int, height: Int) -> Data {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
            .pngData { ctx in
                UIColor.gray.setFill()
                ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
            }
    }

    private func exists(_ name: String, in dir: URL) -> Bool {
        FileManager.default.fileExists(atPath: dir.appending(path: name).path)
    }

    private func files(in dir: URL) -> Set<String> {
        Set((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? [])
    }

    private func entry(_ filename: String, pose: PhotoPose = .front) -> MeasurementEntry {
        var e = MeasurementEntry()
        e.setPhoto(filename, for: pose)
        return e
    }

    @Test func stageWritesNormalizedJPEG() throws {
        let store = makeStore()
        let name = try store.stage(png(width: 4000, height: 3000))
        #expect(name.hasSuffix(".jpg"))
        #expect(exists(name, in: stagingDir))
        let source = try #require(CGImageSourceCreateWithURL(stagingDir.appending(path: name) as CFURL, nil))
        let props = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        #expect(props[kCGImagePropertyPixelWidth] as? Int == 2048)
        #expect(props[kCGImagePropertyPixelHeight] as? Int == 1536)
    }

    @Test func stageRejectsUndecodableData() {
        let store = makeStore()
        #expect(throws: PhotoStore.Failure.undecodable) { try store.stage(Data("nope".utf8)) }
        #expect(files(in: stagingDir).isEmpty)
    }

    @Test func commitMovesStagedFilesIntoPhotos() throws {
        let store = makeStore()
        let name = try store.stage(png(width: 30, height: 40))
        store.commit(entry(name), replacing: nil)
        #expect(exists(name, in: photosDir))
        #expect(!exists(name, in: stagingDir))
        #expect(store.url(for: name) == photosDir.appending(path: name))
    }

    @Test func commitDeletesDroppedFiles() throws {
        let store = makeStore()
        let a = try store.stage(png(width: 30, height: 40))
        let old = entry(a)
        store.commit(old, replacing: nil)

        let b = try store.stage(png(width: 30, height: 40))
        var new = old
        new.setPhoto(b, for: .front)
        store.commit(new, replacing: old)

        #expect(!exists(a, in: photosDir))
        #expect(exists(b, in: photosDir))
    }

    @Test func discardRemovesOnlyStagedFiles() throws {
        let store = makeStore()
        let a = try store.stage(png(width: 30, height: 40))
        store.commit(entry(a), replacing: nil)
        let b = try store.stage(png(width: 30, height: 40))

        store.discard([a, b])

        #expect(exists(a, in: photosDir))
        #expect(!exists(b, in: stagingDir))
    }

    @Test func deleteRemovesTheEntrysFiles() throws {
        let store = makeStore()
        let a = try store.stage(png(width: 30, height: 40))
        let e = entry(a)
        store.commit(e, replacing: nil)
        store.delete(e)
        #expect(files(in: photosDir).isEmpty)
        #expect(store.url(for: a) == nil)
    }

    @Test func sweepRemovesUnreferencedAndClearsStaging() throws {
        let store = makeStore()
        let a = try store.stage(png(width: 30, height: 40))
        let x = try store.stage(png(width: 30, height: 40))
        store.commit(entry(a), replacing: nil)
        store.commit(entry(x, pose: .back), replacing: nil)
        _ = try store.stage(png(width: 30, height: 40))

        store.sweep(keeping: [a])

        #expect(files(in: photosDir) == [a])
        #expect(files(in: stagingDir).isEmpty)
    }

    // MARK: Staging session

    @Test func stagingSessionDiscardsEverythingWhenDroppedUnsaved() throws {
        let store = makeStore()
        var name = ""
        do {
            let session = PhotoStagingSession(store: store)
            name = try store.stage(png(width: 30, height: 40))
            session.add(name)
        }
        #expect(store.url(for: name) == nil)
    }

    @Test func settledSessionKeepsWhatWasSaved() throws {
        let store = makeStore()
        let kept = try store.stage(png(width: 30, height: 40))
        let dropped = try store.stage(png(width: 30, height: 40))
        do {
            let session = PhotoStagingSession(store: store)
            session.add(kept)
            session.add(dropped)
            store.commit(entry(kept), replacing: nil)
            session.settle()
        }
        #expect(exists(kept, in: photosDir))
        #expect(store.url(for: dropped) == nil)
    }
}
