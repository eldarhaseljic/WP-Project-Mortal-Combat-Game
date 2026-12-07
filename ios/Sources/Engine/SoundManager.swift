import AVFoundation

/// Plays the converted `.m4a` sound effects and looping music from the `Sounds` folder reference.
final class SoundManager {
    static let shared = SoundManager()

    private var effectPlayers: [String: [AVAudioPlayer]] = [:]
    private var musicPlayer: AVAudioPlayer?
    private var currentMusic: String?

    private init() {
        try? AVAudioSession.sharedInstance().setCategory(.ambient, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    private func url(for name: String) -> URL? {
        let url = Bundle.main.bundleURL.appendingPathComponent("GameAssets/Sounds").appendingPathComponent("\(name).m4a")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func play(_ name: String, volume: Float = 1.0) {
        guard let url = url(for: name) else { return }
        var pool = effectPlayers[name] ?? []
        if let idle = pool.first(where: { !$0.isPlaying }) {
            idle.volume = volume
            idle.currentTime = 0
            idle.play()
            return
        }
        guard let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.volume = volume
        player.prepareToPlay()
        player.play()
        pool.append(player)
        effectPlayers[name] = pool
    }

    func playMusic(_ name: String, volume: Float = 0.6) {
        if currentMusic == name, musicPlayer?.isPlaying == true { return }
        stopMusic()
        guard let url = url(for: name), let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.numberOfLoops = -1
        player.volume = volume
        player.prepareToPlay()
        player.play()
        musicPlayer = player
        currentMusic = name
    }

    func stopMusic() {
        musicPlayer?.stop()
        musicPlayer = nil
        currentMusic = nil
    }
}
