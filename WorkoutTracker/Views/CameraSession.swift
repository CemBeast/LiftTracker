//
//  CameraSession.swift
//  WorkoutTracker
//

@preconcurrency import AVFoundation
import SwiftUI

/// The progress camera's AVFoundation side: one capture session, a photo
/// output, front/rear switching. The view only sees `state`, `position`,
/// `flip()` and `capture()`.
///
/// Built on AVFoundation rather than `UIImagePickerController` because the
/// stock picker can't draw the ghost of your last shot over its preview — and
/// lining up against that ghost is what makes two dates comparable.
@Observable
final class CameraSession: NSObject {

    enum State: Equatable { case starting, ready, unavailable, denied }

    private(set) var state: State = .starting
    private(set) var position: AVCaptureDevice.Position = .back
    /// The selfie camera — its preview (and the ghost) are mirrored.
    var isFront: Bool { position == .front }

    @ObservationIgnored let session = AVCaptureSession()
    @ObservationIgnored private let output = AVCapturePhotoOutput()
    /// AVFoundation wants start/stop off the main thread.
    @ObservationIgnored private let queue = DispatchQueue(label: "progress-camera.session")
    @ObservationIgnored private var input: AVCaptureDeviceInput?
    @ObservationIgnored private var pending: CheckedContinuation<Data, Error>?

    enum Failure: Error { case noData, busy }

    func start() async {
        // No camera at all (the simulator) is a different problem from a
        // refused permission, and asking for access first would say the wrong one.
        let hasCamera = [.back, .front].contains { (p: AVCaptureDevice.Position) in
            AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: p) != nil
        }
        guard hasCamera else {
            state = .unavailable
            return
        }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            break
        case .notDetermined:
            guard await AVCaptureDevice.requestAccess(for: .video) else {
                state = .denied
                return
            }
        default:
            state = .denied
            return
        }
        guard configure(position) else {
            state = .unavailable
            return
        }
        let session = session
        await withCheckedContinuation { done in
            queue.async {
                session.startRunning()
                done.resume()
            }
        }
        state = .ready
    }

    func stop() {
        let session = session
        queue.async { session.stopRunning() }
    }

    /// Swaps cameras. Stays on the old one if the other doesn't exist.
    func flip() {
        let next: AVCaptureDevice.Position = position == .back ? .front : .back
        if configure(next) { position = next }
    }

    /// Takes one photo: JPEG/HEIC data, upright, never mirrored — the front
    /// camera's preview is mirrored (that's what a mirror looks like) but the
    /// stored photo is the true orientation, so front and rear shots compare.
    func capture() async throws -> Data {
        guard pending == nil else { throw Failure.busy }
        return try await withCheckedThrowingContinuation { continuation in
            pending = continuation
            if let connection = output.connection(with: .video) {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = false
                if connection.isVideoRotationAngleSupported(90) { connection.videoRotationAngle = 90 }
            }
            output.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
        }
    }

    private func configure(_ position: AVCaptureDevice.Position) -> Bool {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
              let newInput = try? AVCaptureDeviceInput(device: device)
        else { return false }

        session.beginConfiguration()
        defer { session.commitConfiguration() }
        // 4:3 stills — portrait 3:4, the frame every photo screen uses.
        if session.canSetSessionPreset(.photo) { session.sessionPreset = .photo }
        if let input { session.removeInput(input) }
        guard session.canAddInput(newInput) else {
            if let input { session.addInput(input) }
            return false
        }
        session.addInput(newInput)
        input = newInput
        if !session.outputs.contains(output), session.canAddOutput(output) {
            session.addOutput(output)
        }
        return true
    }

    fileprivate func finish(_ result: Result<Data, Error>) {
        pending?.resume(with: result)
        pending = nil
    }
}

extension CameraSession: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(_ output: AVCapturePhotoOutput,
                                 didFinishProcessingPhoto photo: AVCapturePhoto,
                                 error: Error?) {
        let result: Result<Data, Error>
        if let error {
            result = .failure(error)
        } else if let data = photo.fileDataRepresentation() {
            result = .success(data)
        } else {
            result = .failure(Failure.noData)
        }
        Task { @MainActor in self.finish(result) }
    }
}

/// The live preview, aspect-filled into whatever frame it's given.
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ view: PreviewView, context: Context) {}

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }

        /// The connection only exists once the session runs, and is rebuilt
        /// on a flip — every layout pass re-pins it upright (the app is
        /// portrait-only).
        override func layoutSubviews() {
            super.layoutSubviews()
            if let connection = previewLayer.connection,
               connection.isVideoRotationAngleSupported(90) {
                connection.videoRotationAngle = 90
            }
        }
    }
}
