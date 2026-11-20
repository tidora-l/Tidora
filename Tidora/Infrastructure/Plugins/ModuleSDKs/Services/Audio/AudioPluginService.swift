//
//  AudioPluginService.swift
//  Tidora
//

import AVFoundation
import Foundation

@MainActor
final class AudioPluginService {
    static let shared = AudioPluginService()

    private var ringPlayer: AVAudioPlayer?
    private var soundPlayer: AVAudioPlayer?

    private init() {}

    func startRing(path: String?, repeat repeatPlayback: Bool, speakerOut: Bool) {
        stopRing(isConnectCall: false)
        let resolved = resolveSoundPath(path, fallbackName: "voip_call", ext: "mp3")
        guard let resolved, let url = URL(string: resolved) ?? URL(fileURLWithPath: resolved) as URL? else {
            AppLogger.error("AudioPluginService: ring path missing")
            return
        }
        let fileURL = url.isFileURL ? url : URL(fileURLWithPath: resolved)
        do {
            try configureSession(speakerOut: speakerOut)
            let player = try AVAudioPlayer(contentsOf: fileURL)
            player.numberOfLoops = repeatPlayback ? -1 : 0
            player.prepareToPlay()
            player.play()
            ringPlayer = player
        } catch {
            AppLogger.error("AudioPluginService startRing failed: \(error.localizedDescription)")
        }
    }

    func stopRing(isConnectCall: Bool) {
        ringPlayer?.stop()
        ringPlayer = nil
        if isConnectCall {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    func playSound(path: String?) {
        let resolved = resolveSoundPath(path, fallbackName: "msg_sound", ext: "amr")
            ?? resolveSoundPath(path, fallbackName: "mute", ext: "caf")
        guard let resolved else { return }
        let fileURL = URL(fileURLWithPath: resolved)
        do {
            let player = try AVAudioPlayer(contentsOf: fileURL)
            player.prepareToPlay()
            player.play()
            soundPlayer = player
        } catch {
            AppLogger.error("AudioPluginService playSound failed: \(error.localizedDescription)")
        }
    }

    func setAudioSessionActive(_ active: Bool) {
        do {
            if active {
                try AVAudioSession.sharedInstance().setActive(true)
            } else {
                try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            }
        } catch {
            AppLogger.error("AudioPluginService setAudioSessionActive failed: \(error.localizedDescription)")
        }
    }

    func setAudioSession(category: String?) {
        let session = AVAudioSession.sharedInstance()
        do {
            switch category?.lowercased() {
            case "playback":
                try session.setCategory(.playback, mode: .default)
            case "record":
                try session.setCategory(.record, mode: .default)
            case "playandrecord", "playAndRecord":
                try session.setCategory(.playAndRecord, mode: .voiceChat, options: [.allowBluetooth, .defaultToSpeaker])
            default:
                try session.setCategory(.soloAmbient, mode: .default)
            }
        } catch {
            AppLogger.error("AudioPluginService setAudioSession failed: \(error.localizedDescription)")
        }
    }

    func ringPath() -> String {
        resolveSoundPath(nil, fallbackName: "voip_call", ext: "mp3") ?? ""
    }

    private func configureSession(speakerOut: Bool) throws {
        let session = AVAudioSession.sharedInstance()
        var options: AVAudioSession.CategoryOptions = [.allowBluetooth]
        if speakerOut {
            options.insert(.defaultToSpeaker)
        }
        try session.setCategory(.playAndRecord, mode: .voiceChat, options: options)
        try session.setActive(true)
    }

    private func resolveSoundPath(_ path: String?, fallbackName: String, ext: String) -> String? {
        if let path, !path.isEmpty {
            if FileManager.default.fileExists(atPath: path) {
                return path
            }
            if let url = Bundle.main.url(forResource: path, withExtension: nil) {
                return url.path
            }
        }
        if let url = Bundle.main.url(forResource: fallbackName, withExtension: ext, subdirectory: "Sounds") {
            return url.path
        }
        if let url = Bundle.main.url(forResource: fallbackName, withExtension: ext) {
            return url.path
        }
        return Bundle.main.path(forResource: fallbackName, ofType: ext)
    }
}
