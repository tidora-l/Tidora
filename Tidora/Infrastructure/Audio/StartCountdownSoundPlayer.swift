import AVFoundation
import UIKit

enum StartCountdownSoundPlayer {
    private static var tickPlayer: AVAudioPlayer?
    private static var goPlayer: AVAudioPlayer?
    private static var didPrepare = false

    static func prepareIfNeeded() {
        guard !didPrepare else { return }
        didPrepare = true

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.ambient, mode: .default, options: [.mixWithOthers])
            try session.setActive(true, options: [])
        } catch {
            AppLogger.error("Failed to activate countdown audio session: \(error.localizedDescription)")
        }

        tickPlayer = makePlayer(resource: "countdown_tick")
        goPlayer = makePlayer(resource: "countdown_go")
    }

    static func playTick() {
        prepareIfNeeded()
        play(tickPlayer)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    static func playGo() {
        prepareIfNeeded()
        play(goPlayer)
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    }

    private static func makePlayer(resource: String) -> AVAudioPlayer? {
        guard let url = Bundle.main.url(forResource: resource, withExtension: "wav") else {
            AppLogger.error("Missing countdown sound: \(resource).wav")
            return nil
        }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.prepareToPlay()
            return player
        } catch {
            AppLogger.error("Failed to load \(resource).wav: \(error.localizedDescription)")
            return nil
        }
    }

    private static func play(_ player: AVAudioPlayer?) {
        guard let player else { return }
        player.currentTime = 0
        player.play()
    }
}
