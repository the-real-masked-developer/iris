import SwiftUI
import AVFoundation

protocol PhotoSource: AnyObject {
    func shoot(angle: CGFloat, completion: @escaping (Result<Data, Error>) -> Void)
}

// Session, configuration et rappel de prise sont sérialisés sur la même file.
final class Camera: NSObject, ObservableObject, PhotoSource, AVCapturePhotoCaptureDelegate {
    let session = AVCaptureSession()
    private let queue = DispatchQueue(label: "iris.camera")
    private let output = AVCapturePhotoOutput()
    private var pending: ((Result<Data, Error>) -> Void)?
    @Published private(set) var ready = false
    @Published private(set) var message = "Ouverture…"
    private var revision = 0

    func configure(active: Bool, tele: Bool) {
        revision += 1
        let token = revision
        ready = false
        message = "Ouverture…"
        queue.async {
            self.session.stopRunning()
            guard active else { return }
            if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined {
                AVCaptureDevice.requestAccess(for: .video) { _ in
                    DispatchQueue.main.async {
                        if self.revision == token { self.configure(active: true, tele: tele) }
                    }
                }
                return
            }
            let error = self.start(tele: tele)
            DispatchQueue.main.async {
                guard self.revision == token else { return }
                self.message = error ?? "Caméra active"
                self.ready = error == nil
            }
        }
    }

    private func start(tele: Bool) -> String? {
        guard AVCaptureDevice.authorizationStatus(for: .video) == .authorized else {
            return "Autorise la caméra dans Réglages."
        }
        guard let device = AVCaptureDevice.default(tele ? .builtInTelephotoCamera : .builtInWideAngleCamera,
                                                   for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: device) else {
            return tele ? "Téléobjectif indisponible. Reviens à ×1." : "Caméra arrière indisponible."
        }
        session.beginConfiguration()
        session.inputs.forEach { session.removeInput($0) }
        guard session.canAddInput(input) else {
            session.commitConfiguration()
            return "Objectif inaccessible."
        }
        session.addInput(input)
        session.sessionPreset = .photo
        if session.outputs.isEmpty {
            guard session.canAddOutput(output) else {
                session.commitConfiguration()
                return "Capture indisponible."
            }
            session.addOutput(output)
        }
        if let size = device.activeFormat.supportedMaxPhotoDimensions.last {
            output.maxPhotoDimensions = size
        }
        session.commitConfiguration()
        session.startRunning()
        return session.isRunning ? nil : "Démarrage impossible."
    }

    func shoot(angle: CGFloat, completion: @escaping (Result<Data, Error>) -> Void) {
        queue.async {
            guard self.pending == nil, self.session.isRunning,
                  let link = self.output.connection(with: .video), link.isActive,
                  link.isVideoRotationAngleSupported(angle) else {
                completion(.failure(CocoaError(.fileReadUnknown)))
                return
            }
            self.pending = completion
            link.videoRotationAngle = angle
            let settings = AVCapturePhotoSettings()
            settings.maxPhotoDimensions = self.output.maxPhotoDimensions
            self.output.capturePhoto(with: settings, delegate: self)
        }
    }

    private func finish(_ result: Result<Data, Error>) {
        queue.async {
            let handler = self.pending
            self.pending = nil
            handler?(result)
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto,
                     error: Error?) {
        if let data = photo.fileDataRepresentation(), error == nil { finish(.success(data)) }
        else { finish(.failure(error ?? CocoaError(.fileReadCorruptFile))) }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings,
                     error: Error?) {
        if let error { finish(.failure(error)) }
    }
}

final class Viewfinder: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    var angle: CGFloat {
        switch window?.windowScene?.interfaceOrientation {
        case .landscapeLeft: return 180
        case .landscapeRight: return 0
        case .portraitUpsideDown: return 270
        default: return 90
        }
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        if let c = preview.connection, c.isVideoRotationAngleSupported(angle) {
            c.videoRotationAngle = angle
        }
    }
}

struct Preview: UIViewRepresentable {
    let view: Viewfinder
    let session: AVCaptureSession
    let ready: Bool
    func makeUIView(context: Context) -> Viewfinder {
        view.preview.session = session
        view.preview.videoGravity = .resizeAspect
        return view
    }
    func updateUIView(_ uiView: Viewfinder, context: Context) { uiView.setNeedsLayout() }
}
