import AVFAudio
import CubeamCore
import QuartzCore

/// The first bars of the theme, and a note for each window the light reaches. Made off the main thread, because reading them takes a moment.
/// Heard under the same rules as the music of a clean-up: never over another app or a call, and as loud as the slider says.
final class IntroSound: @unchecked Sendable {
    private static let notes = 8
    private let tune: AVAudioPlayer, voices: [AVAudioPlayer], level: Float
    private let lock = NSLock()
    private var isOver = false

    /// nil where it may not be heard, or cannot be.
    init?(level: Double) {
        guard level > 0, !Loudspeaker.isSilent(), Loudspeaker.others().isEmpty else { return nil }
        func read(_ name: String) -> AVAudioPlayer? { Bundle.main.url(forResource: name, withExtension: "m4a").flatMap { try? AVAudioPlayer(contentsOf: $0) } }
        guard let tune = read("Cubeam-kirish") else { return nil }
        (self.tune, voices, self.level) = (tune, (0..<Self.notes).compactMap { read("Cubeam-oyna\($0)") }, Float(level * level))
        for p in [tune] + voices { p.prepareToPlay() }
        tune.volume = self.level
    }

    func begin() { lock.withLock { if !isOver { tune.play() } } }
    /// `start`: when the intro began, in seconds of uptime. The notes ring from the first window that lights up to the last.
    func ring(_ opening: IntroOpening, start: Double) {
        lock.withLock {
            guard !isOver else { return }
            for (v, e) in zip(voices, opening.edges.sorted { $0.lights < $1.lights }) {
                v.volume = level * Float(0.9 / Double(max(4, opening.edges.count)).squareRoot())
                v.play(atTime: v.deviceCurrentTime + max(0, start + e.lights * IntroFilm.bar - CACurrentMediaTime()))
            }
        }
    }
    /// Left alone it rings out by itself.
    func end(_ seconds: Double = 0.15) {
        lock.withLock {
            guard !isOver else { return }
            isOver = true
            for p in [tune] + voices { p.setVolume(0, fadeDuration: seconds) }
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + seconds + 0.05) { [self] in for p in [tune] + voices { p.stop() } }
    }
}
