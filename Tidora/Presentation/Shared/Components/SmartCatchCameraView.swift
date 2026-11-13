import ARKit
import SceneKit
import SwiftUI
import UIKit

struct SmartCatchCameraResult {
    let image: UIImage
    let measuredLengthCm: Double?
}

/// ARKit camera that captures a photo and optionally estimates length via scene depth.
struct SmartCatchCameraView: UIViewControllerRepresentable {
    var onCapture: (SmartCatchCameraResult) -> Void
    var onCancel: () -> Void

    func makeUIViewController(context: Context) -> SmartCatchCameraViewController {
        let controller = SmartCatchCameraViewController()
        controller.onCapture = onCapture
        controller.onCancel = onCancel
        return controller
    }

    func updateUIViewController(_ uiViewController: SmartCatchCameraViewController, context: Context) {}
}

final class SmartCatchCameraViewController: UIViewController, ARSessionDelegate {
    var onCapture: ((SmartCatchCameraResult) -> Void)?
    var onCancel: (() -> Void)?

    private let sceneView = ARSCNView(frame: .zero)
    private let session = ARSession()
    private var latestFrame: ARFrame?
    private var isCapturing = false

    private let hintLabel = UILabel()
    private let captureButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        sceneView.translatesAutoresizingMaskIntoConstraints = false
        sceneView.session = session
        sceneView.delegate = nil
        sceneView.autoenablesDefaultLighting = true
        view.addSubview(sceneView)

        hintLabel.translatesAutoresizingMaskIntoConstraints = false
        hintLabel.textColor = .white
        hintLabel.font = .systemFont(ofSize: 14, weight: .semibold)
        hintLabel.numberOfLines = 0
        hintLabel.textAlignment = .center
        hintLabel.text = CatchARLengthEstimator.supportsSceneDepth
            ? "Fill the frame with the fish.\nCapture to suggest species and length."
            : "Fill the frame with the fish.\nCapture to suggest species (length needs LiDAR)."
        view.addSubview(hintLabel)

        cancelButton.translatesAutoresizingMaskIntoConstraints = false
        cancelButton.setTitle("Cancel", for: .normal)
        cancelButton.setTitleColor(.white, for: .normal)
        cancelButton.titleLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        cancelButton.addTarget(self, action: #selector(cancelTapped), for: .touchUpInside)
        view.addSubview(cancelButton)

        captureButton.translatesAutoresizingMaskIntoConstraints = false
        captureButton.backgroundColor = UIColor.white
        captureButton.layer.cornerRadius = 34
        captureButton.layer.borderWidth = 4
        captureButton.layer.borderColor = UIColor.white.withAlphaComponent(0.35).cgColor
        captureButton.addTarget(self, action: #selector(captureTapped), for: .touchUpInside)
        view.addSubview(captureButton)

        NSLayoutConstraint.activate([
            sceneView.topAnchor.constraint(equalTo: view.topAnchor),
            sceneView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            sceneView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            sceneView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            cancelButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            cancelButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),

            hintLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            hintLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            hintLabel.bottomAnchor.constraint(equalTo: captureButton.topAnchor, constant: -18),

            captureButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            captureButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),
            captureButton.widthAnchor.constraint(equalToConstant: 68),
            captureButton.heightAnchor.constraint(equalToConstant: 68)
        ])
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        startSession()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        session.pause()
    }

    private func startSession() {
        guard ARWorldTrackingConfiguration.isSupported else {
            onCancel?()
            return
        }
        let config = ARWorldTrackingConfiguration()
        if CatchARLengthEstimator.supportsSceneDepth {
            config.frameSemantics.insert(.sceneDepth)
        }
        session.delegate = self
        session.run(config, options: [.resetTracking, .removeExistingAnchors])
    }

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        latestFrame = frame
    }

    @objc private func cancelTapped() {
        session.pause()
        onCancel?()
    }

    @objc private func captureTapped() {
        guard !isCapturing, let frame = latestFrame else { return }
        isCapturing = true
        captureButton.isEnabled = false

        let lengthCm = CatchARLengthEstimator.estimateLengthCm(from: frame)
        let image = imageFrom(pixelBuffer: frame.capturedImage, orientation: .right)
            ?? imageFrom(pixelBuffer: frame.capturedImage, orientation: .up)

        session.pause()

        guard let image else {
            isCapturing = false
            captureButton.isEnabled = true
            startSession()
            return
        }

        onCapture?(SmartCatchCameraResult(image: image, measuredLengthCm: lengthCm))
    }

    private func imageFrom(pixelBuffer: CVPixelBuffer, orientation: CGImagePropertyOrientation) -> UIImage? {
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer).oriented(orientation)
        let context = CIContext()
        guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else { return nil }
        return UIImage(cgImage: cgImage, scale: 1, orientation: .up)
    }
}
