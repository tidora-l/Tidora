//
//  MLPluginService.swift
//  Tidora
//
//  Swift port of KFTFLiteModule / KFNsfwManager / NsfwModelDataHandler / face recognition entry.
//  Face detection uses Vision. NSFW runs the bundled `nsfw.tflite` with TensorFlow Lite.
//

import AVFoundation
import TensorFlowLiteC
import UIKit
import Vision

@MainActor
final class MLPluginService {
    static let shared = MLPluginService()

    private var faceController: FaceCaptureViewController?

    private init() {}

    func nsfwScore(filePath rawPath: String?, completion: @escaping ([String: Any]) -> Void) {
        var path = rawPath ?? ""
        if path.hasPrefix("file") {
            path = String(path.dropFirst("file://".count))
        }
        guard let image = UIImage(contentsOfFile: path) else {
            completion(["success": false, "nsfwScore": 0, "sfwScore": 0])
            return
        }
        guard let classifier = NSFWClassifier.shared else {
            AppLogger.error("MLPluginService: failed to load nsfw.tflite interpreter")
            return
        }
        classifier.classify(image: image) { result in
            guard let result else {
                completion(["success": false, "nsfwScore": 0, "sfwScore": 0])
                return
            }
            completion(["success": true, "nsfwScore": result.nsfw, "sfwScore": result.sfw])
        }
    }

    func faceDetector(filePath rawPath: String, completion: @escaping (Int) -> Void) {
        guard let image = loadImage(path: rawPath), let cgImage = image.cgImage else {
            completion(0)
            return
        }
        let request = VNDetectFaceRectanglesRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
            completion(request.results?.count ?? 0)
        } catch {
            AppLogger.error("MLPluginService faceDetector failed: \(error.localizedDescription)")
            completion(0)
        }
    }

    func showFaceVideoView(options: [String: Any], keepAlive: Bool, callback: WXModuleKeepAliveCallback?) {
        guard let presenter = topViewController() else {
            callback?(["code": 0, "message": "no presenter"], false)
            return
        }
        let controller = FaceCaptureViewController()
        controller.onResult = { [weak self] result in
            callback?(result, keepAlive)
            if !keepAlive {
                self?.faceController = nil
            }
        }
        controller.modalPresentationStyle = .fullScreen
        faceController = controller
        presenter.present(controller, animated: true)
        _ = options
    }

    func dismissFaceVideoView() {
        faceController?.dismiss(animated: true)
        faceController = nil
    }

    private func loadImage(path rawPath: String) -> UIImage? {
        var path = rawPath
        if path.hasPrefix("file://") {
            path = String(path.dropFirst("file://".count))
        }
        return UIImage(contentsOfFile: path)
    }

    private func topViewController() -> UIViewController? {
        let root = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }.first?.rootViewController
        var current = root
        while let presented = current?.presentedViewController {
            current = presented
        }
        return current
    }
}

nonisolated struct NSFWResult: Sendable {
    let nsfw: Double
    let sfw: Double
}

nonisolated final class NSFWClassifier: @unchecked Sendable {
    static let shared = NSFWClassifier()

    private let model: OpaquePointer
    private let interpreter: OpaquePointer
    private let inputImageWidth: Int
    private let inputImageHeight: Int
    // Interpreter is not thread-safe, so inference calls are serialized.
    private let queue = DispatchQueue(label: "com.tidora.ml.nsfw", qos: .background)

    private init?(threadCount: Int32 = 10) {
        guard let modelPath = Bundle.main.path(forResource: "nsfw", ofType: "tflite") else {
            AppLogger.error("NSFWClassifier: nsfw.tflite not found in bundle")
            return nil
        }
        guard let model = TfLiteModelCreateFromFile(modelPath) else {
            AppLogger.error("NSFWClassifier: failed to load model")
            return nil
        }
        let options = TfLiteInterpreterOptionsCreate()
        TfLiteInterpreterOptionsSetNumThreads(options, threadCount)
        let interpreter = TfLiteInterpreterCreate(model, options)
        TfLiteInterpreterOptionsDelete(options)
        guard let interpreter,
              TfLiteInterpreterAllocateTensors(interpreter) == kTfLiteOk,
              let input = TfLiteInterpreterGetInputTensor(interpreter, 0),
              TfLiteTensorNumDims(input) >= 3
        else {
            AppLogger.error("NSFWClassifier: failed to create interpreter")
            if let interpreter { TfLiteInterpreterDelete(interpreter) }
            TfLiteModelDelete(model)
            return nil
        }
        self.model = model
        self.interpreter = interpreter
        inputImageWidth = Int(TfLiteTensorDim(input, 1))
        inputImageHeight = Int(TfLiteTensorDim(input, 2))
    }

    deinit {
        TfLiteInterpreterDelete(interpreter)
        TfLiteModelDelete(model)
    }

    private enum InferenceError: Error {
        case allocate, copyInput, invoke, readOutput
    }

    private func run(input: Data) throws -> Data {
        guard TfLiteInterpreterAllocateTensors(interpreter) == kTfLiteOk,
              let inputTensor = TfLiteInterpreterGetInputTensor(interpreter, 0)
        else { throw InferenceError.allocate }
        let copyStatus = input.withUnsafeBytes { buffer in
            TfLiteTensorCopyFromBuffer(inputTensor, buffer.baseAddress, buffer.count)
        }
        guard copyStatus == kTfLiteOk else { throw InferenceError.copyInput }
        guard TfLiteInterpreterInvoke(interpreter) == kTfLiteOk else { throw InferenceError.invoke }
        guard let outputTensor = TfLiteInterpreterGetOutputTensor(interpreter, 0),
              let raw = TfLiteTensorData(outputTensor)
        else { throw InferenceError.readOutput }
        return Data(bytes: raw, count: TfLiteTensorByteSize(outputTensor))
    }

    func classify(image: UIImage, completion: @escaping @MainActor (NSFWResult?) -> Void) {
        queue.async {
            let width = self.inputImageWidth
            let height = self.inputImageHeight
            let results: [Float32]
            do {
                guard
                    let rgbData = Self.scaledData(of: image, size: CGSize(width: 224, height: 224)),
                    rgbData.count >= 4 * ((width - 1) * width + height)
                else {
                    DispatchQueue.main.async { completion(nil) }
                    return
                }
                let bytes = [UInt8](rgbData)
                var floats = [Float32]()
                floats.reserveCapacity(width * height * 3)
                // Bitmap bytes are BGRA; the model expects BGR minus Caffe channel means.
                for row in 0..<width {
                    for col in 0..<height {
                        let offset = 4 * (row * width + col)
                        floats.append(Float32(bytes[offset]) - 104)
                        floats.append(Float32(bytes[offset + 1]) - 117)
                        floats.append(Float32(bytes[offset + 2]) - 123)
                    }
                }
                let inputData = floats.withUnsafeBufferPointer { Data(buffer: $0) }
                let outputData = try self.run(input: inputData)
                var array = [Float32](repeating: 0, count: outputData.count / MemoryLayout<Float32>.stride)
                _ = array.withUnsafeMutableBytes { outputData.copyBytes(to: $0) }
                results = array
            } catch {
                AppLogger.error("NSFWClassifier: inference failed: \(error.localizedDescription)")
                DispatchQueue.main.async { completion(nil) }
                return
            }
            guard results.count >= 2 else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            let result = NSFWResult(nsfw: Double(results[1]), sfw: Double(results[0]))
            DispatchQueue.main.async { completion(result) }
        }
    }

    private static func scaledData(of image: UIImage, size: CGSize) -> Data? {
        guard let cgImage = image.cgImage, cgImage.width > 0, cgImage.height > 0 else { return nil }
        let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        let width = Int(size.width)
        guard let context = CGContext(
            data: nil,
            width: width,
            height: Int(size.height),
            bitsPerComponent: cgImage.bitsPerComponent,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }
        context.draw(cgImage, in: CGRect(origin: .zero, size: size))
        return context.makeImage()?.dataProvider?.data as Data?
    }
}

@MainActor
private final class FaceCaptureViewController: UIViewController, AVCapturePhotoCaptureDelegate {
    private let session = AVCaptureSession()
    private let preview = AVCaptureVideoPreviewLayer()
    private let closeButton = UIButton(type: .system)
    private let captureButton = UIButton(type: .system)
    private let output = AVCapturePhotoOutput()
    var onResult: (([String: Any]) -> Void)?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        preview.session = session
        preview.videoGravity = .resizeAspectFill
        view.layer.addSublayer(preview)

        closeButton.setTitle("Close", for: .normal)
        closeButton.setTitleColor(.white, for: .normal)
        closeButton.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)
        captureButton.setTitle("Capture", for: .normal)
        captureButton.setTitleColor(.white, for: .normal)
        captureButton.addTarget(self, action: #selector(captureTapped), for: .touchUpInside)
        closeButton.translatesAutoresizingMaskIntoConstraints = false
        captureButton.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(closeButton)
        view.addSubview(captureButton)
        NSLayoutConstraint.activate([
            closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            captureButton.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24),
            captureButton.centerXAnchor.constraint(equalTo: view.centerXAnchor)
        ])
        configureCamera()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        preview.frame = view.bounds
    }

    private func configureCamera() {
        session.beginConfiguration()
        session.sessionPreset = .high
        guard
            let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
            let input = try? AVCaptureDeviceInput(device: device),
            session.canAddInput(input)
        else {
            session.commitConfiguration()
            return
        }
        session.addInput(input)
        if session.canAddOutput(output) {
            session.addOutput(output)
        }
        session.commitConfiguration()
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.session.startRunning()
        }
    }

    @objc private func closeTapped() {
        onResult?(["code": 0, "message": "cancelled"])
        dismiss(animated: true)
    }

    @objc private func captureTapped() {
        output.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
    }

    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        Task { @MainActor in
            if let error {
                self.onResult?(["code": 0, "message": error.localizedDescription])
                self.dismiss(animated: true)
                return
            }
            guard let data = photo.fileDataRepresentation() else {
                self.onResult?(["code": 0, "message": "empty photo"])
                self.dismiss(animated: true)
                return
            }
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent("face_\(UUID().uuidString).jpg")
            try? data.write(to: url)
            var faceCount = 0
            if let image = UIImage(data: data), let cgImage = image.cgImage {
                let request = VNDetectFaceRectanglesRequest()
                let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                try? handler.perform([request])
                faceCount = request.results?.count ?? 0
            }
            self.onResult?([
                "code": 1,
                "path": url.path,
                "faceCount": faceCount
            ])
            self.dismiss(animated: true)
        }
    }
}
