import AVFoundation
import Foundation

/// Loops the outbound ringback tone until the peer joins or the call ends.
@MainActor
final class CallRingtonePlayer {
    private var player: AVAudioPlayer?

    func start() {
        stop()
        guard let url = Bundle.main.url(forResource: "call_ringtone", withExtension: "wav") else {
            AppLogger.error("Missing call ringtone: call_ringtone.wav")
            return
        }

        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(
                .playAndRecord,
                mode: .voiceChat,
                options: [.defaultToSpeaker, .allowBluetooth]
            )
            try session.setActive(true, options: [])

            let ringtone = try AVAudioPlayer(contentsOf: url)
            ringtone.numberOfLoops = -1
            ringtone.volume = 0.85
            ringtone.prepareToPlay()
            ringtone.play()
            player = ringtone
        } catch {
            AppLogger.error("Failed to start call ringtone: \(error.localizedDescription)")
            player = nil
        }
    }

    func stop() {
        player?.stop()
        player = nil
    }
}
