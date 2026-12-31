import SwiftUI
import UIKit
import AVFoundation

/// Lets SwiftUI's shutter button reach the AVFoundation view controller.
final class CameraController: ObservableObject {
    weak var scanner: ScannerViewController?
    func capture() { scanner?.capturePhoto() }
}

/// AVCaptureSession scanner: live barcode detection (EAN-13 / EAN-8 / UPC-A / UPC-E / CODE-128)
/// and a photo output for nutrition-label OCR (handled by AppModel through Vision).
final class ScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate, AVCapturePhotoCaptureDelegate {
    var onBarcode: ((String) -> Void)?
    var onPhoto: ((UIImage) -> Void)?

    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "com.hosungna.caloriecalc.camera")
    private let photoOutput = AVCapturePhotoOutput()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var configured = false
    private var captured = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        configureIfNeeded()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        startSession()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopSession()
    }

    private func configureIfNeeded() {
        guard !configured else { return }
        configured = true
        session.beginConfiguration()
        if let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
           let input = try? AVCaptureDeviceInput(device: device),
           session.canAddInput(input) {
            session.addInput(input)
        }
        let metadata = AVCaptureMetadataOutput()
        if session.canAddOutput(metadata) {
            session.addOutput(metadata)
            metadata.setMetadataObjectsDelegate(self, queue: .main)
            // UPC-A barcodes are reported by AVFoundation as EAN-13 (leading 0), so .ean13 covers them.
            let wanted: [AVMetadataObject.ObjectType] = [.ean13, .ean8, .upce, .code128]
            let available = metadata.availableMetadataObjectTypes
            let usable = wanted.filter { available.contains($0) }
            if !usable.isEmpty {
                metadata.metadataObjectTypes = usable
            }
        }
        if session.canAddOutput(photoOutput) {
            session.addOutput(photoOutput)
        }
        session.commitConfiguration()

        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        previewLayer = layer
    }

    func startSession() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    func stopSession() {
        sessionQueue.async { [weak self] in
            guard let self = self else { return }
            if self.session.isRunning { self.session.stopRunning() }
        }
    }

    func capturePhoto() {
        guard !captured else { return }
        let settings = AVCapturePhotoSettings()
        photoOutput.capturePhoto(with: settings, delegate: self)
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard !captured else { return }
        for obj in metadataObjects {
            if let code = obj as? AVMetadataMachineReadableCodeObject, let value = code.stringValue, !value.isEmpty {
                captured = true
                onBarcode?(value)
                return
            }
        }
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil, let data = photo.fileDataRepresentation(), let image = UIImage(data: data) else { return }
        captured = true
        onPhoto?(image)
    }
}

struct CameraScannerView: UIViewControllerRepresentable {
    let controller: CameraController
    let onBarcode: (String) -> Void
    let onPhoto: (UIImage) -> Void

    func makeUIViewController(context: Context) -> ScannerViewController {
        let vc = ScannerViewController()
        vc.onBarcode = onBarcode
        vc.onPhoto = onPhoto
        controller.scanner = vc
        return vc
    }

    func updateUIViewController(_ uiViewController: ScannerViewController, context: Context) {}
}

/// Full-screen SwiftUI camera screen: preview + hint + shutter, with a permission-denied state.
struct CameraScreen: View {
    let s: Strings
    let onClose: () -> Void
    let onBarcode: (String) -> Void
    let onPhoto: (UIImage) -> Void

    @StateObject private var controller = CameraController()
    @State private var status: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var finished = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if status == .authorized {
                CameraScannerView(controller: controller, onBarcode: { code in
                    guard !finished else { return }
                    finished = true
                    onBarcode(code)
                }, onPhoto: { image in
                    guard !finished else { return }
                    finished = true
                    onPhoto(image)
                })
                .ignoresSafeArea()

                VStack(spacing: 0) {
                    HStack(spacing: 12) {
                        Button(action: onClose) {
                            Text("✕")
                                .font(.system(size: 17, weight: .semibold))
                                .foregroundColor(.white)
                                .frame(width: 40, height: 40)
                                .background(Color.black.opacity(0.6))
                                .clipShape(Circle())
                        }
                        Text(s.camTitle)
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white)
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)

                    Spacer()

                    Text(finished ? s.camReading : s.camHint)
                        .font(.system(size: 13))
                        .foregroundColor(.white)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 24)

                    Button(action: { controller.capture() }) {
                        ZStack {
                            Circle()
                                .stroke(Color.white, lineWidth: 4)
                                .frame(width: 78, height: 78)
                            Circle()
                                .fill(Color(hex: 0xB93822))
                                .frame(width: 58, height: 58)
                        }
                    }
                    .disabled(finished)
                    .padding(.top, 16)
                    .padding(.bottom, 26)
                }
            } else if status == .denied || status == .restricted {
                VStack(spacing: 14) {
                    Text(s.camDeniedTitle)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(.white)
                    Text(s.camDeniedBody)
                        .font(.system(size: 14))
                        .foregroundColor(Color(hex: 0xD9D2CB))
                        .multilineTextAlignment(.center)
                    HStack(spacing: 12) {
                        Button(action: openSettings) {
                            Text(s.camOpenSettings)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 11)
                                .background(Color(hex: 0xB93822))
                                .clipShape(Capsule())
                        }
                        Button(action: onClose) {
                            Text(s.camBack)
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 11)
                                .overlay(Capsule().stroke(Color.white.opacity(0.4), lineWidth: 1))
                        }
                    }
                    .padding(.top, 8)
                }
                .padding(28)
            }
        }
        .onAppear { requestIfNeeded() }
    }

    private func requestIfNeeded() {
        status = AVCaptureDevice.authorizationStatus(for: .video)
        if status == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    status = granted ? .authorized : AVCaptureDevice.authorizationStatus(for: .video)
                }
            }
        }
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) {
            UIApplication.shared.open(url)
        }
    }
}
