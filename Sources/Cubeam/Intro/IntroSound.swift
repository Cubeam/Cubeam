import AVFAudio
import CubeamCore
import QuartzCore

/// The tune of the intro with a close of its own, and a note for each window the light reaches. Made off the main thread, because reading them takes a moment.
/// Heard under the same rules as the music of a clean-up: never over another app or a call, and as loud as the slider says.
final class IntroSound: @unchecked Sendable {
    private static let notes = 8
    private let tune: AVAudioPlayer, voices: [AVAudioPlayer], latency: Double
    private let lock = NSLock()
    private var level: Float, isOver = false

    /// nil where it may not be heard, or cannot be.
    init?(level: Double) {
        var level = level
        #if DEBUG
        if MusicPlayer.isMute { level = 0 } else if level <= 0 { return nil }
        let isFree = MusicPlayer.isMute || !Loudspeaker.isSilent() && Loudspeaker.others().isEmpty
        #else
        let isFree = level > 0 && !Loudspeaker.isSilent() && Loudspeaker.others().isEmpty
        #endif
        func read(_ name: String) -> AVAudioPlayer? { MusicPlayer.file(name).flatMap { try? AVAudioPlayer(contentsOf: $0) } }
        guard isFree, let tune = read("Cubeam-kirish") else { return nil }
        (self.tune, voices, self.level, latency) = (tune, (0..<Self.notes).compactMap { read("Cubeam-oyna\($0)") }, Float(level * level), Loudspeaker.latency())
        for p in [tune] + voices { p.prepareToPlay() }
        tune.volume = self.level
    }

    /// `start`: when the film began, in seconds of uptime. Waking the loudspeaker takes a moment, so the tune is set by the clock of the film and not played as soon as it can be.
    func begin(_ start: Double) {
        lock.withLock {
            guard !isOver else { return }
            let device = tune.deviceCurrentTime, s = IntroTune.start(since: CACurrentMediaTime() - start, latency: latency)
            tune.currentTime = s.at
            tune.play(atTime: device + s.wait)
        }
    }
    /// The notes ring from the first window that lights up to the last.
    func ring(_ opening: IntroOpening, start: Double) {
        lock.withLock {
            guard !isOver else { return }
            for (v, e) in zip(voices, opening.edges.sorted { $0.lights < $1.lights }) {
                v.volume = level * Float(0.9 / Double(max(4, opening.edges.count)).squareRoot())
                v.play(atTime: v.deviceCurrentTime + max(0, start + e.lights * IntroFilm.bar - latency - CACurrentMediaTime()))
            }
        }
    }
    /// How long the tune still goes on, in seconds. Nothing once it is over or fading.
    var left: Double { lock.withLock { isOver || !tune.isPlaying ? 0 : tune.duration - tune.currentTime } }
    /// Somebody moves the slider.
    func turn(_ level: Double) {
        #if DEBUG
        if MusicPlayer.isMute { return }
        #endif
        lock.withLock {
            guard !isOver else { return }
            self.level = Float(level * level)
            tune.volume = self.level
        }
    }
    /// Left alone it rings out by itself.
    func end(_ seconds: Double = 0.5) {
        lock.withLock {
            guard !isOver else { return }
            isOver = true
            for p in [tune] + voices { p.setVolume(0, fadeDuration: seconds) }
        }
        #if DEBUG
        IntroDebug.say(String(format: "the sound fades for %.1f s", seconds))
        #endif
        DispatchQueue.global().asyncAfter(deadline: .now() + seconds + 0.05) { [self] in
            for p in [tune] + voices { p.stop() }
            #if DEBUG
            IntroDebug.say("the sound is silent")
            #endif
        }
    }

    #if DEBUG
    /// How far the tune is ahead of the film, in seconds.
    func ahead(of film: Double) -> Double { lock.withLock { tune.currentTime - latency - film } }
    var facts: String { lock.withLock { String(format: "at %.2f of %.2f s, %@, latency %.1f ms", tune.currentTime, tune.duration, tune.isPlaying ? "plays" : "silent", latency * 1000) } }
    deinit { IntroDebug.say("the sound is let go of") }
    #endif
}
