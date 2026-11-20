//
//  RecordAndPlayHostView.swift
//  Tidora
//
//  Simplified camera record + playback host for nav-video-read-after style flows.
//

import AVFoundation
import UIKit

final class RecordAndPlayHostView: UIView {
    private let previewLayer = AVCaptureVideoPreviewLayer()
    private let session = AVCaptureSession()
    private var movieOutput = AVCaptureMovieFileOutput()
    private var playerLayer: AVPlayerLayer?
    private var player: AVPlayer?
    private var maxSeconds: Double = 60
    private var outputURL: URL?

    var onEvent: ((String, [String: Any]) -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .black
        previewLayer.session = session
        previewLayer.videoGravity = .resizeAspectFill
        layer.addSublayer(previewLayer)
        configureSession()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        previewLayer.frame = bounds
        playerLayer?.frame = bounds
    }

    func configure(params: [String: Any]) {
        if let max = (params["maxTime"] as? NSNumber)?.doubleValue {
            maxSeconds = max
        }
    }

    func startPreview() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.session.startRunning()
        }
    }

    func stopPreview() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.session.stopRunning()
        }
    }

    func startRecord() {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("record_\(UUID().uuidString).mp4")
        outputURL = url
        if movieOutput.isRecording {
            movieOutput.stopRecording()
        }
        movieOutput.startRecording(to: url, recordingDelegate: self)
        onEvent?("recordstart", [:])
        DispatchQueue.main.asyncAfter(deadline: .now() + maxSeconds) { [weak self] in
            self?.stopRecord()
        }
    }

    func stopRecord() {
        guard movieOutput.isRecording else { return }
        movieOutput.stopRecording()
    }

    func play() {
        guard let outputURL else { return }
        previewLayer.isHidden = true
        let player = AVPlayer(url: outputURL)
        let layer = AVPlayerLayer(player: player)
        layer.frame = bounds
        layer.videoGravity = .resizeAspectFill
        self.layer.addSublayer(layer)
        playerLayer = layer
        self.player = player
        player.play()
        onEvent?("play", ["path": outputURL.path])
    }

    func pause() {
        player?.pause()
    }

    func replay() {
        player?.seek(to: .zero)
        player?.play()
    }

    func setMuted(_ muted: Bool) {
        player?.isMuted = muted
    }

    private func configureSession() {
        session.beginConfiguration()
        session.sessionPreset = .high
        guard
            let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
            let videoInput = try? AVCaptureDeviceInput(device: camera),
            session.canAddInput(videoInput)
        else {
            session.commitConfiguration()
            return
        }
        session.addInput(videoInput)
        if let audio = AVCaptureDevice.default(for: .audio),
           let audioInput = try? AVCaptureDeviceInput(device: audio),
           session.canAddInput(audioInput) {
            session.addInput(audioInput)
        }
        if session.canAddOutput(movieOutput) {
            session.addOutput(movieOutput)
        }
        session.commitConfiguration()
        startPreview()
    }
}

extension RecordAndPlayHostView: AVCaptureFileOutputRecordingDelegate {
    func fileOutput(
        _ output: AVCaptureFileOutput,
        didFinishRecordingTo outputFileURL: URL,
        from connections: [AVCaptureConnection],
        error: Error?
    ) {
        if let error {
            onEvent?("recorderror", ["message": error.localizedDescription])
            return
        }
        outputURL = outputFileURL
        onEvent?("recordend", ["path": outputFileURL.path])
    }
}
