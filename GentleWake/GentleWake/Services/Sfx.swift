import AVFoundation

/// Three soft, quiet UI sounds (gentle 8-bit style). Used sparingly.
@MainActor
enum Sfx: String {
    case tap = "sfx_tap"
    case check = "sfx_check"
    case complete = "sfx_complete"

    private static var players: [Sfx: AVAudioPlayer] = [:]

    func play() {
        let player: AVAudioPlayer
        if let cached = Self.players[self] {
            player = cached
        } else {
            guard let url = Bundle.main.url(forResource: rawValue, withExtension: "wav"),
                  let created = try? AVAudioPlayer(contentsOf: url)
            else { return }
            created.volume = 0.35
            created.prepareToPlay()
            Self.players[self] = created
            player = created
        }
        player.currentTime = 0
        player.play()
    }
}
