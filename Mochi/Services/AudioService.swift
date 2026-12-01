import Foundation
import AVFoundation

/// Plays optional cat sounds respecting user volume settings.
@MainActor
final class AudioService {
    private var players: [String: AVAudioPlayer] = [:]

    func preload() {
        let names = ["meow_soft", "purr_loop", "stretch", "footstep"]
        for name in names {
            guard let url = Bundle.main.url(forResource: name, withExtension: "caf") else { continue }
            if let player = try? AVAudioPlayer(contentsOf: url) {
                player.prepareToPlay()
                players[name] = player
            }
        }
    }

    func play(_ name: String, loop: Bool = false, volume: Double, enabled: Bool) {
        guard enabled, volume > 0, let player = players[name] else { return }
        player.numberOfLoops = loop ? -1 : 0
        player.volume = Float(volume)
        player.currentTime = 0
        player.play()
    }

    func stop(_ name: String) {
        players[name]?.stop()
    }
}
