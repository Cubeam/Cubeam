import Accelerate
import AVFAudio
import Foundation

/// Makes the sound of a `MusicScore`, a stretch at a time. Everything is read from its file while it is heard: as a whole the music would take more than a hundred megabytes of memory.
public final class MusicMixer {
    public static let format = AVAudioFormat(standardFormatWithSampleRate: MusicScore.rate, channels: 2)!
    public static func buffer(_ frames: Int) -> AVAudioPCMBuffer { AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))! }
    /// The most that is made at once, and how often the loudness of a voice is looked at.
    public static let most = 3200
    private static let grain = 64

    private let urls: [String: URL]
    /// One for each voice, and those that wait for the next.
    private var open: [Int: (name: String, file: AVAudioFile)] = [:], idle: [String: [AVAudioFile]] = [:]
    private let page = MusicMixer.buffer(most), sum = MusicMixer.buffer(most)

    public init(_ find: (String) -> URL?) throws {
        var urls: [String: URL] = [:]
        for name in MusicSound.files {
            guard let url = find(name) else { throw CocoaError(.fileNoSuchFile) }
            let file = try AVAudioFile(forReading: url)
            guard file.processingFormat == Self.format else { throw CocoaError(.fileReadCorruptFile) }
            (urls[name], idle[name]) = (url, [file])
        }
        self.urls = urls
    }

    /// The frames from `start` on, counted by the clock of the music, with the loudness going from `from` to `to`.
    public func fill(_ out: AVAudioPCMBuffer, at offset: Int = 0, _ score: MusicScore, start: Int, frames: Int, from: Float, to: Float) throws {
        for c in 0..<2 { vDSP_vclr(sum.floatChannelData![c], 1, vDSP_Length(frames)) }
        for v in score.voices { try add(v, start, frames) }
        for id in open.keys where !score.voices.contains(where: { $0.id == id && $0.end > start }) { close(id) }
        for c in 0..<2 {
            var a = from, step = (to - from) / Float(frames)
            vDSP_vrampmul(sum.floatChannelData![c], 1, &a, &step, out.floatChannelData![c] + offset, 1, vDSP_Length(frames))
        }
        out.frameLength = AVAudioFrameCount(offset + frames)
    }

    private func add(_ v: MusicVoice, _ start: Int, _ frames: Int) throws {
        let a = max(start, v.start), z = min(start + frames, v.end)
        guard a < z else { return }
        let file = try open[v.id]?.file ?? take(v)
        let at = AVAudioFramePosition(v.sound.place.from + v.from + a - v.start)
        guard at < file.length else { return }
        if file.framePosition != at { file.framePosition = at }
        try file.read(into: page, frameCount: AVAudioFrameCount(z - a))
        let there = Int(page.frameLength)
        var n = 0
        while n < there {
            let long = min(Self.grain, there - n), x = v.gain(a + n) * v.sound.volume, y = v.gain(a + n + long) * v.sound.volume
            for c in 0..<2 {
                var x = x, step = (y - x) / Float(long)
                vDSP_vrampmuladd(page.floatChannelData![c] + n, 1, &x, &step, sum.floatChannelData![c] + (a - start) + n, 1, vDSP_Length(long))
            }
            n += long
        }
    }
    private func take(_ v: MusicVoice) throws -> AVAudioFile {
        let name = v.sound.place.file, file = try idle[name]?.popLast() ?? AVAudioFile(forReading: urls[name]!)
        open[v.id] = (name, file)
        return file
    }
    private func close(_ id: Int) {
        guard let (name, file) = open.removeValue(forKey: id) else { return }
        idle[name, default: []].append(file)
    }
}
