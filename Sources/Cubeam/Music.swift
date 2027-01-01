import AppKit
import AVFAudio
import CubeamCore
import Observation
import SwiftUI

/// The music of a clean-up. Without one Cubeam is silent. It begins with "Tozala", goes with the work, and reaches its light when there is really more room.
/// Heard only by somebody who is here, with the app in front and its window seen. Where another app plays something or a call is on, it stays silent.
@MainActor @Observable
final class Music {
    static let shared = Music()
    private static let off = "music.off", level = "music.level"

    var isOn = !UserDefaults.standard.bool(forKey: off) { didSet { UserDefaults.standard.set(!isOn, forKey: Self.off); settle() } }
    /// 0…1, as the slider has it.
    var level = UserDefaults.standard.object(forKey: level) as? Double ?? 0.75 { didSet { UserDefaults.standard.set(level, forKey: Self.level); settle() } }
    /// The whole piece is being played, because somebody has asked for it.
    private(set) var isListening = false

    /// What is being cleaned or erased. The first one leads, if there are several.
    private struct Work { let section: Section; var meter: EraseMeter, isErasing: Bool; let isForGood: Bool, free: Int64? }
    @ObservationIgnored private var work: Work?
    /// macOS gives some of the room back late, and the music waits with it.
    @ObservationIgnored private var hope: Task<Void, Never>?
    @ObservationIgnored private var isSounding = false
    /// The light behind the cube is about to come, and it has come.
    @ObservationIgnored private var isDawnNear = false
    @ObservationIgnored private var isDawning = false
    @ObservationIgnored private var isAlone = false
    @ObservationIgnored private var hadOthers = false
    @ObservationIgnored private var watch: Task<Void, Never>?
    @ObservationIgnored private let player = MusicPlayer()
    /// The close of the intro's tune, which still rings over the home page.
    @ObservationIgnored private var tail: IntroSound?
    @ObservationIgnored private var isTailFading = false

    private init() {
        for name in [NSApplication.didBecomeActiveNotification, NSApplication.didResignActiveNotification, NSWindow.didChangeOcclusionStateNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.settle() } }
        }
        player.told = { [weak self] on in
            guard let self else { return }
            isSounding = on
            if !on, isListening { isListening = false }
            if !on { isDawning = false }
            settle()
        }
    }

    // MARK: The work

    /// Asked whenever a stretch of work begins or ends.
    func follow(_ app: AppModel) {
        if let w = work {
            let next = app[w.section].meter
            if next === w.meter { return }
            if let next, w.isForGood, !w.isErasing {
                // One yes for the whole way, so the erasing is the second half of the same work.
                work?.meter = next
                work?.isErasing = true
                return player.goOn(next)
            }
            work = nil
            end(w, app)
        }
        guard work == nil, let section = app.labour.keys.min(by: { $0.rawValue < $1.rawValue }), let meter = app[section].meter else { return settle() }
        let model = app[section], isErasing = model.isErasing
        hope?.cancel()
        hope = nil
        work = Work(section: section, meter: meter, isErasing: isErasing, isForGood: model.isForGood && !isErasing, free: DiskSpace.current(at: app.workspace.home)?.free)
        if isListening { isListening = false }
        player.begin(meter, isErasing ? .erase : model.isForGood ? .forGood : .clean)
        settle()
    }

    private func end(_ w: Work, _ app: AppModel) {
        let model = app[w.section], all = model.outcome.removed
        if w.meter.wasStopped { return player.finish(.stopped) }
        if all.isEmpty { return player.finish(.nothing) }
        if !w.isErasing, !w.isForGood, !model.outcome.trashed.isEmpty { return player.finish(.trash) }
        // The light is for room that macOS really counts, as the words are. What went without the Trash has not been measured by anybody yet.
        func hasRoom() -> Bool {
            if model.outcome.room != nil { return model.outcome.hasMadeRoom }
            guard let before = w.free, let now = DiskSpace.current(at: app.workspace.home)?.free else { return false }
            return now > before && now - before >= model.outcome.cleared / 2
        }
        if hasRoom() { return player.finish(.free) }
        if !w.isErasing, !model.outcome.trashed.isEmpty { return player.finish(.trash) }
        // After an ordinary erasing the app has waited for the room already.
        if w.isErasing, !w.isForGood { return player.finish(.nothing) }
        hope = Task {
            for _ in 0..<16 {
                try? await Task.sleep(for: .milliseconds(250))
                guard !Task.isCancelled else { return }
                if hasRoom() { break }
            }
            hope = nil
            player.finish(hasRoom() ? .free : .nothing)
        }
    }

    /// "Musiqani eşitiş": the whole piece, or silence again.
    func listen() {
        guard work == nil else { return }
        isListening.toggle()
        player.listen(isListening)
        settle()
    }

    // MARK: The light behind the cube

    /// It takes a moment to find out whether anything else is heard, so this is asked a little before.
    func dawnIsNear(_ on: Bool) {
        guard on != isDawnNear else { return }
        isDawnNear = on
        settle()
    }
    /// `heard`: when the first bar comes out of the loudspeaker, in seconds of uptime. Nothing if there is to be no music.
    func dawn(_ heard: @escaping @MainActor (Double?) -> Void) {
        guard isOn, work == nil, hope == nil else {
            dawnIsNear(false)
            return heard(nil)
        }
        isListening = false
        isDawning = true
        settle()
        Task {
            for _ in 0..<8 where !isAlone && isDawning { try? await Task.sleep(for: .milliseconds(50)) }
            isDawnNear = false
            guard isAlone, isDawning else {
                isDawning = false
                settle()
                return heard(nil)
            }
            settle()
            player.dawn(heard)
        }
    }
    /// Somebody has ended it. Left alone it rings out by itself.
    func endDawn() {
        guard isDawning else { return }
        isDawning = false
        player.leaveDawn()
        settle()
    }

    // MARK: The close of the intro

    /// It goes out by itself. Nothing waits for it, and whatever ends it lets it fade.
    func ringOut(_ sound: IntroSound) {
        let left = sound.left
        guard left > 0 else { return }
        endTail()
        // Nobody else was heard when it began, and a short ping since then does not count.
        (tail, isAlone, hadOthers) = (sound, true, false)
        settle()
        Task {
            try? await Task.sleep(for: .seconds(left + 0.2))
            guard tail === sound else { return }
            tail = nil
            settle()
        }
    }
    func endTail() {
        guard let old = tail else { return }
        tail = nil
        old.end(0.6)
        isTailFading = true
        Task {
            try? await Task.sleep(for: .seconds(0.65))
            isTailFading = false
        }
        settle()
    }
    /// The app goes with its last window, but not in the middle of that fade. True when it has to wait, and then it is told.
    func waits(_ silent: @escaping @MainActor () -> Void) -> Bool {
        guard isTailFading else { return false }
        Task {
            try? await Task.sleep(for: .seconds(0.75))
            silent()
        }
        return true
    }

    // MARK: Whether it may be heard

    private var isHere: Bool {
        #if DEBUG
        // A test copy is never in front.
        if StayBehind.isOn { return MusicPlayer.isMute }
        #endif
        return NSApp.isActive && NSApp.windows.contains { $0.isVisible && $0.occlusionState.contains(.visible) }
    }

    private func settle() {
        if let tail {
            if IntroTune.hasToGo(isOn: isOn, isOtherWanted: work != nil || hope != nil || isListening || isDawning, isAlone: isAlone) { return endTail() }
            tail.turn(level)
        }
        // The picture goes on without it, and coming back later the music would be behind.
        if isDawning, isSounding, !isHere { return endDawn() }
        let isBusy = work != nil || hope != nil || isSounding || isDawning, isHere = isHere, wanted = isBusy && isOn && !isListening && isHere, looks = wanted || isDawnNear && isOn && isHere || tail != nil
        if looks, watch == nil { watch = Task { [weak self] in while !Task.isCancelled, let self { await self.look(); try? await Task.sleep(for: .seconds(2), tolerance: .seconds(0.3)) } } }
        if !looks {
            watch?.cancel()
            watch = nil
            isAlone = false
        }
        let plays = isHere && (isListening || wanted && isAlone)
        // As it is heard, not as it is reckoned: half way up is about half as loud.
        player.play(plays ? Float(level * level) : 0, leaving: isHere && isOn ? 2.5 : 0.5)
    }

    /// Asked every two seconds, and only while there is something to play.
    private func look() async {
        let (others, isSilent) = await Task.detached(priority: .utility) { (Loudspeaker.others(), Loudspeaker.isSilent()) }.value
        guard !Task.isCancelled else { return }
        var isBusy = !others.isEmpty || NSWorkspace.shared.isVoiceOverEnabled
        #if DEBUG
        // `CUBEAM_MUSIC=mute:alone`: whatever else is heard on this Mac.
        if ProcessInfo.processInfo.environment["CUBEAM_MUSIC"] == "mute:alone" { isBusy = false }
        #endif
        let wasAlone = isAlone
        // A short ping from a messenger does not stop what is being played.
        isAlone = !isSilent && (!isBusy || wasAlone && !hadOthers)
        hadOthers = isBusy
        #if DEBUG
        if MusicPlayer.isMute, wasAlone != isAlone { MusicPlayer.say("alone: \(isAlone), others: \(others), silent: \(isSilent)") }
        #endif
        settle()
    }

    #if DEBUG
    /// `CUBEAM_MUSIC=mute:200:free|trash|nothing|stopped`: work of so many seconds that is only acted, and touches nothing. `mute:listen` presses "Musiqani eşitiş".
    func act() {
        guard MusicPlayer.isMute, let words = ProcessInfo.processInfo.environment["CUBEAM_MUSIC"]?.split(separator: ":"), words.count > 1 else { return }
        if words[1] == "listen" { return listen() }
        guard let secs = Double(words[1]) else { return }
        let how = words.count > 2 ? words[2] : "free", began = ProcessInfo.processInfo.systemUptime
        isAlone = true
        isSounding = true
        player.act(secs, how == "trash" ? .clean : .forGood)
        settle()
        Task {
            try? await Task.sleep(for: .seconds(secs))
            MusicPlayer.say("work ends after \(Int(ProcessInfo.processInfo.systemUptime - began)) s: \(how)")
            player.finish(how == "trash" ? .trash : how == "nothing" ? .nothing : how == "stopped" ? .stopped : .free)
        }
    }
    #endif
}

extension AppModel {
    /// Where something is being cleaned or erased. The freezer presses projects and is no clean-up.
    var labour: [Section: ObjectIdentifier] { sections.filter { $0.key != .freezer }.compactMapValues { $0.meter.map(ObjectIdentifier.init) } }
}

struct FollowedByMusic: ViewModifier {
    @Environment(AppModel.self) private var app
    func body(content: Content) -> some View {
        content.onChange(of: app.labour, initial: true) { Music.shared.follow(app) }
        #if DEBUG
            .task { Music.shared.act() }
        #endif
    }
}

/// Plays it, on a queue of its own. Without anything to play the loudspeaker is let go of, so that the Mac can sleep.
final class MusicPlayer: @unchecked Sendable {
    /// Pieces that lie ready, a fifth of a second.
    private static let ahead = 3, piece = MusicMixer.most
    /// The score is asked twice in each piece.
    private static let step = piece / 2

    /// A stretch of work and what part of the whole it is.
    private struct Stretch {
        let began = ProcessInfo.processInfo.systemUptime, look: @Sendable () -> (done: Double, wasStopped: Bool)
        var from = 0.0, to = 1.0
        var done: Double { from + (to - from) * look().done }
    }

    /// Whether anything is being played. Set once, before the first note.
    @MainActor var told: @MainActor (Bool) -> Void = { _ in }

    // All the rest belongs to the queue.
    private let queue = DispatchQueue(label: "music", qos: .userInitiated)
    private var mixer: MusicMixer?, score = MusicScore()
    private var engine: AVAudioEngine?, node = AVAudioPlayerNode()
    private var buffers: [AVAudioPCMBuffer] = [], turn = 0, waiting = 0
    /// Frames made so far. This is the clock of the music.
    private var frame = 0
    /// The first of them that this loudspeaker has got.
    private var began = 0
    /// Goes up when the loudspeaker is let go of: what the old one still has to say does not count.
    private var life = 0
    private var loud: Float = 0, aim: Float = 0, pace: Float = 0
    private var stretch: Stretch?, kind = MusicWork.clean
    private var observer: (any NSObjectProtocol)?
    /// While a long clean-up is silent, nothing is sent to the loudspeaker.
    private var nap: (any DispatchSourceTimer)?, napped = 0.0
    private var failures = 0, wasPlaying = false

    #if DEBUG
    /// `CUBEAM_MUSIC=mute`: everything works, and nothing is heard. Without it a debug build has no music at all.
    static let isMute = ProcessInfo.processInfo.environment["CUBEAM_MUSIC"]?.hasPrefix("mute") == true
    static func say(_ s: String) { FileHandle.standardError.write(Data("Music \(String(format: "%.1f", ProcessInfo.processInfo.systemUptime)): \(s)\n".utf8)) }
    private var said = 0
    /// Seconds of the music's own clock.
    private func at(_ frame: Int) -> String { String(format: "%.1f", Double(frame) / MusicScore.rate) }
    private func tell() {
        while said < score.way.count {
            let (at, part) = score.way[said]
            said += 1
            Self.say("\(self.at(at)) \(part)")
        }
    }
    func act(_ secs: Double, _ work: MusicWork) {
        let began = ProcessInfo.processInfo.systemUptime
        queue.async { [self] in open(Stretch(look: { (min(1, (ProcessInfo.processInfo.systemUptime - began) / secs), false) }), work) }
    }
    #endif

    // MARK: What is asked of it

    func begin(_ meter: EraseMeter, _ work: MusicWork) {
        queue.async { [self] in
            // Moving to the Trash is quick, and most of the time is taken by the erasing that follows.
            open(Stretch(look: { (meter.progress.done, meter.wasStopped) }, to: work == .forGood ? 0.15 : 1), work)
        }
    }
    func goOn(_ meter: EraseMeter) {
        queue.async { [self] in stretch = Stretch(look: { (meter.progress.done, meter.wasStopped) }, from: 0.15) }
    }
    func finish(_ how: MusicEnding) {
        queue.async { [self] in
            stretch = nil
            guard score.isWorking else { return }
            end(how)
            wake()
        }
    }
    private func end(_ how: MusicEnding) {
        score.finish(how, frame)
        #if DEBUG
        if Self.isMute { Self.say("\(at(frame)) \(how)") }
        #endif
    }
    func listen(_ on: Bool) {
        queue.async { [self] in
            guard on else { return score.leave(frame, 0.4) }
            guard prepare() else { return giveUp() }
            score.playAll(frame)
            wake()
        }
    }
    func dawn(_ heard: @escaping @MainActor (Double?) -> Void) {
        queue.async { [self] in
            @Sendable func tell(_ time: Double?) { DispatchQueue.main.async { MainActor.assumeIsolated { heard(time) } } }
            guard prepare() else { tell(nil); return giveUp() }
            let first = score.playDawn(frame)
            wake()
            hear(first, tries: 20, tell)
        }
    }
    func leaveDawn() { queue.async { [self] in score.leave(frame, 0.35) } }
    /// When a frame that has been sent is heard: the loudspeaker says so once it has begun.
    private func hear(_ first: Int, tries: Int, _ tell: @escaping @Sendable (Double?) -> Void) {
        guard let engine, tries > 0 else { return tell(nil) }
        if let now = node.lastRenderTime, now.isHostTimeValid, now.isSampleTimeValid, let own = node.playerTime(forNodeTime: now), own.sampleTime > 0 {
            let ahead = Double(first - began) - Double(own.sampleTime)
            return tell(AVAudioTime.seconds(forHostTime: now.hostTime) + ahead / MusicScore.rate + engine.outputNode.presentationLatency)
        }
        queue.asyncAfter(deadline: .now() + 0.02) { [weak self] in self?.hear(first, tries: tries - 1, tell) }
    }
    func play(_ goal: Float, leaving seconds: Double) {
        queue.async { [self] in
            guard goal != aim else { return }
            let isNew = aim == 0 && engine == nil
            // Joined halfway it comes in softly, but the first beat of a clean-up is not faded in.
            if isNew { loud = stretch.map { ProcessInfo.processInfo.systemUptime - $0.began >= 2 } == true ? 0 : goal }
            aim = goal
            pace = abs(goal - loud) / Float(max(1, (goal > 0 ? 0.4 : seconds) / (Double(Self.piece) / MusicScore.rate)))
            guard isNew else { return }
            if stretch != nil, !score.isWorking { start() }
            wake()
        }
    }

    private func open(_ s: Stretch, _ work: MusicWork) {
        (stretch, kind) = (s, work)
        // Who may not be heard yet joins later, see `play`.
        if engine != nil || aim > 0 { start(); wake() }
    }
    private func start() {
        guard prepare() else { return }
        score.begin(kind, frame)
        #if DEBUG
        said = 0
        if Self.isMute { Self.say("\(at(frame)) begins: \(kind)") }
        #endif
    }

    // MARK: Playing

    private func prepare() -> Bool {
        if mixer != nil { return true }
        guard failures < 3 else { return false }
        do {
            let m = try MusicMixer(Self.file)
            (mixer, score, buffers) = (m, MusicScore(), (0...Self.ahead).map { _ in MusicMixer.buffer(Self.piece) })
            return true
        } catch {
            failures += 1
            return false
        }
    }

    /// Begins to send sound, if there is any.
    private func wake() {
        // What fades out ends by itself, in `feed` or in the nap.
        guard aim > 0 else { return }
        nap?.cancel()
        nap = nil
        guard failures < 3 else { return giveUp() }
        if score.isOver(frame) {
            if waiting == 0 { close() }
            return
        }
        do {
            if let engine { if !engine.isRunning { try engine.start(); node.play() } } else {
                let engine = AVAudioEngine()
                node = AVAudioPlayerNode()
                engine.attach(node)
                engine.connect(node, to: engine.mainMixerNode, format: MusicMixer.format)
                #if DEBUG
                if Self.isMute { engine.mainMixerNode.outputVolume = 0 }
                #endif
                // Nobody waits for a sound of this kind, so the Mac is woken for it a quarter as often.
                if let unit = engine.outputNode.audioUnit {
                    var frames: UInt32 = 2048
                    AudioUnitSetProperty(unit, kAudioDevicePropertyBufferFrameSize, kAudioUnitScope_Global, 0, &frames, UInt32(MemoryLayout<UInt32>.size))
                }
                // Headphones were put on or taken off.
                observer = NotificationCenter.default.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: nil) { [weak self] _ in
                    guard let self else { return }
                    queue.async { self.changeOver() }
                }
                self.engine = engine
                began = frame
                try engine.start()
                node.play()
            }
            feed()
        } catch {
            failures += 1
            letGo()
            return giveUp()
        }
        tellMain()
    }

    private func letGo() {
        life += 1
        nap?.cancel()
        nap = nil
        if let observer { NotificationCenter.default.removeObserver(observer) }
        observer = nil
        node.stop()
        engine?.stop()
        engine = nil
        waiting = 0
        #if DEBUG
        if Self.isMute { Self.say("\(at(frame)) lets go of the loudspeaker") }
        #endif
    }
    /// Whoever comes back finds the work, not the music that was left.
    private func close() {
        letGo()
        (mixer, score) = (nil, MusicScore())
        tellMain()
    }
    private func changeOver() {
        guard engine != nil else { return }
        // It was fading out, and there is nothing to come back to.
        guard aim > 0 else { return close() }
        letGo()
        wake()
    }
    private func tellMain() {
        let on = engine != nil
        guard on != wasPlaying else { return }
        wasPlaying = on
        DispatchQueue.main.async { MainActor.assumeIsolated { self.told(on) } }
    }
    /// It did not work, so nobody waits for the music any more. After three times it is not tried again.
    private func giveUp() {
        wasPlaying = true
        tellMain()
    }

    private func tick() {
        // The music ends when the button is pressed, not when the thing under way is done.
        if stretch?.look().wasStopped == true {
            stretch = nil
            end(.stopped)
        }
        score.tick(frame, done: stretch?.done)
        #if DEBUG
        if Self.isMute { tell() }
        #endif
    }

    private func feed() {
        guard engine != nil, nap == nil, let mixer else { return }
        while waiting < Self.ahead {
            if loud == 0 && aim == 0 || score.isOver(frame) {
                guard waiting == 0 else { return }
                return close()
            }
            if score.isQuiet, score.isStill(frame) {
                if waiting == 0 { rest() }
                return
            }
            let next = loud < aim ? min(aim, loud + pace) : max(aim, loud - pace), buffer = buffers[turn], life = life
            turn = (turn + 1) % buffers.count
            do {
                for i in 0..<Self.piece / Self.step {
                    tick()
                    let a = Float(i * Self.step) / Float(Self.piece), z = Float((i + 1) * Self.step) / Float(Self.piece)
                    try mixer.fill(buffer, at: i * Self.step, score, start: frame, frames: Self.step, from: loud + (next - loud) * a, to: loud + (next - loud) * z)
                    frame += Self.step
                }
            } catch {
                failures = 3
                letGo()
                return giveUp()
            }
            loud = next
            waiting += 1
            node.scheduleBuffer(buffer, completionCallbackType: .dataConsumed) { [weak self] _ in
                guard let self else { return }
                queue.async {
                    guard self.life == life else { return }
                    self.waiting -= 1
                    self.feed()
                }
            }
        }
    }

    /// The silence of a long clean-up may last minutes. The loudspeaker rests, and only the clock goes on.
    private func rest() {
        engine?.pause()
        #if DEBUG
        if Self.isMute { Self.say("\(at(frame)) rests") }
        #endif
        napped = ProcessInfo.processInfo.systemUptime
        let t = DispatchSource.makeTimerSource(queue: queue)
        t.schedule(deadline: .now() + 0.1, repeating: 0.1, leeway: .milliseconds(20))
        t.setEventHandler { [weak self] in
            guard let self, nap != nil else { return }
            // In whole steps, so that the seams that come later lie evenly on them.
            let steps = Int((ProcessInfo.processInfo.systemUptime - napped) * MusicScore.rate) / Self.step
            frame += steps * Self.step
            napped += Double(steps * Self.step) / MusicScore.rate
            tick()
            if aim == 0 || score.isOver(frame) { close() } else if !score.isQuiet { wake() }
        }
        nap = t
        t.resume()
    }

    static func file(_ name: String) -> URL? {
        if let url = Bundle.main.url(forResource: name, withExtension: "m4a") { return url }
        #if DEBUG
        return URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../Resources/Music/\(name).m4a").standardizedFileURL
        #else
        return nil
        #endif
    }
}

/// On and off, in the corner of "Umumiy": whoever does not want to hear it must not have to look for this.
struct MusicButton: View {
    @State private var music = Music.shared
    @State private var hovering = false
    var body: some View {
        Button { music.isOn.toggle() } label: {
            Image(systemName: music.isOn ? "speaker.wave.2" : "speaker.slash")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(hovering ? AnyShapeStyle(.primary) : AnyShapeStyle(.soft))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 28, height: 22)
                .background(.primary.opacity(hovering ? 0.09 : 0.05), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(music.isOn ? tr("Tozalaş musiqasini öçiriş") : tr("Tozalaş musiqasini yoqiş"))
        .accessibilityLabel(tr("Tozalaş musiqasi"))
        .accessibilityValue(music.isOn ? tr("Yoqilgan") : tr("Öçiq"))
    }
}
