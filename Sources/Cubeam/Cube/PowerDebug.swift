#if DEBUG
import AppKit
import CubeamCore
import QuartzCore

/// What the window costs, one state after the other: `CUBEAM_WALK=home:results CUBEAM_SANDBOX=… CUBEAM_HAND=power`, `CUBEAM_ROUNDS=2`.
/// Each state is written as a line with its beginning and end, so that a meter outside can say what the processor, the graphics and the screen used meanwhile.
/// Build it with `swift build -c release -Xswiftc -DDEBUG`: an ordinary debug build is many times slower.
@MainActor enum PowerDebug {
    private static func find(_ v: NSView?) -> CubeCanvas? { (v as? CubeCanvas) ?? v?.subviews.lazy.compactMap(find).first }
    private static func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
    private static func say(_ s: String) { print(s); fflush(stdout) }

    /// As many rows as a real Mac has. The files are not there, and nothing here cleans.
    static func fill(_ model: AppModel, rows: Int) {
        func more(_ i: CleanItem, _ n: Int) -> CleanItem {
            CleanItem(url: n == 0 ? i.url : i.url.appending(path: "nusxa-\(n)"), kind: i.kind, name: n == 0 ? i.name : "\(i.name) \(n)", group: i.group, note: i.note, size: max(1, i.size / Int64(n + 1)), lastUsed: i.lastUsed, verdict: i.verdict, preselected: i.preselected)
        }
        for part in model.parts where model[part].phase == .results && !model[part].items.isEmpty && model[part].apps.isEmpty {
            // What is known by something else than its place would be there twice.
            let all = model[part].items, plain = all.filter { $0.id == $0.url.path }
            guard !plain.isEmpty else { continue }
            var made = all
            for n in 1...max(1, rows / plain.count) { made += plain.map { more($0, n) } }
            model[part].show(made)
        }
    }

    /// Asks the main thread for a word every four milliseconds: how long it did not answer is how long nothing could be drawn. Works for a covered window too.
    private final class Pulse: @unchecked Sendable {
        private let lock = NSLock(), queue = DispatchQueue(label: "pulse", qos: .userInteractive)
        private var all: [(at: Double, long: Double)] = [], isOver = false
        init() { queue.async { [self] in
            while !lock.withLock({ isOver }) {
                let asked = CACurrentMediaTime()
                DispatchQueue.main.sync {}
                let took = CACurrentMediaTime() - asked
                if took > 0.008 { lock.withLock { all.append((asked, took)) } }
                usleep(4000)
            }
        } }
        /// The silences above 8 ms since the last question, and when each began.
        func read() -> [(at: Double, long: Double)] { lock.withLock { defer { all = [] }; return all } }
        func end() { lock.withLock { isOver = true } }
    }

    /// `CUBEAM_HAND=steps`, `CUBEAM_ROUNDS=8`: only into each section and back, and how long the main thread is held.
    static func steps(_ model: AppModel) async {
        guard let window = NSApp.windows.first(where: \.canBecomeMain), let canvas = find(window.contentView) else { say("no cube"); exit(1) }
        fill(model, rows: 1500)
        await wait(3)
        let pulse = Pulse(), rounds = ProcessInfo.processInfo.environment["CUBEAM_ROUNDS"].flatMap(Int.init) ?? 4
        var all: [String: [Double]] = [:]
        for round in 0...rounds {
            for part in model.parts where model[part].phase == .results {
                guard let piece = CubePart(part) else { continue }
                for way in ["in", "out"] {
                    _ = pulse.read()
                    let from = CACurrentMediaTime()
                    if way == "in" { canvas.press?(.piece(piece)) } else { model.goHome() }
                    await wait(way == "in" ? 1.4 : 1.2)
                    // The first 0.35 seconds are those in which the pieces move.
                    let held = pulse.read().map { (at: $0.at - from, long: $0.long * 1000) }
                    let early = held.filter { $0.at < 0.35 }.map(\.long).max() ?? 0, later = held.filter { $0.at >= 0.35 }.map(\.long).max() ?? 0
                    // The first time of all makes what is kept afterwards.
                    if round > 0 { all["\(way) \(part.rawValue)", default: []].append(early); all["\(way) later", default: []].append(later) }
                    say("\(round) \(way) \(part.rawValue): " + held.map { "\(Int($0.long))@\(Int($0.at * 1000))" }.joined(separator: " "))
                }
            }
        }
        pulse.end()
        for (name, ms) in all.sorted(by: { $0.key < $1.key }) { let s = ms.sorted(); say(String(format: "%@: median %.0f, most %.0f ms (%d)", name, s[s.count / 2], s.last ?? 0, s.count)) }
        say("END")
        exit(0)
    }

    static func run(_ model: AppModel) async {
        guard let window = NSApp.windows.first(where: \.canBecomeMain), let canvas = find(window.contentView), let body = canvas.renderer?.body else { say("no cube"); exit(1) }
        // As for a person: a window nobody sees draws nothing.
        CubeSurface.drawsWhenCovered = false
        let rounds = ProcessInfo.processInfo.environment["CUBEAM_ROUNDS"].flatMap(Int.init) ?? 1
        fill(model, rows: 1500)
        await wait(3)
        func state(_ name: String, _ what: () async -> Void) async {
            let (pictures, gaps, began, at) = (CubeSurface.pictures, CubeSurface.gaps.count, CACurrentMediaTime(), Date.now.timeIntervalSince1970)
            await what()
            let took = CACurrentMediaTime() - began
            let late = CubeSurface.gaps.dropFirst(gaps).map { Int($0.long * 1000) }
            say("STATE\t\(name)\t\(at)\t\(Date.now.timeIntervalSince1970)\t\(Double(CubeSurface.pictures - pictures) / took)\t\(canvas.canBeSeen)\t\(late.map(String.init).joined(separator: ","))")
        }
        for round in 1...rounds {
            say("ROUND \(round) low power \(ProcessInfo.processInfo.isLowPowerModeEnabled) window \(window.frame.size) seen \(canvas.canBeSeen)")
            canvas.wake(); await wait(1)
            await state("breathing") { await wait(12) }
            await wait(max(0, CubeSurface.patience - 11))
            await state("asleep") { await wait(12) }
            await state("moving") {
                let end = CACurrentMediaTime() + 14
                while CACurrentMediaTime() < end {
                    let one = LayerTurn(1, 1, 1)
                    canvas.fling(one, way: [1, 0], walk: CubeTurn.walks(from: one)[0])
                    await wait(0.1)
                    while body.turn.isRunning, CACurrentMediaTime() < end { await wait(0.02) }
                }
            }
            await wait(2)
            await state("in and out") {
                for part in model.parts where model[part].phase == .results {
                    guard let piece = CubePart(part) else { continue }
                    // The way in and the way back apart: a gap is told with the press it follows.
                    for way in ["in", "out"] {
                        let from = CACurrentMediaTime(), n = CubeSurface.gaps.count, before = CubeSurface.pictures
                        if way == "in" { canvas.press?(.piece(piece)) } else { model.goHome() }
                        await wait(way == "in" ? 1.6 : 1.3)
                        let mine = CubeSurface.gaps.dropFirst(n).filter { $0.at + $0.long > from }
                        say("STEP\t\(way)\t\(part.rawValue)\t\(model[part].items.count)\t\(CubeSurface.pictures - before)\t\(mine.map { "\(Int($0.long * 1000))@\(Int(($0.at - from) * 1000))" }.joined(separator: ","))")
                    }
                }
            }
            await wait(1.5)
            // Without another window the app would quit.
            let other = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1, height: 1), styleMask: .borderless, backing: .buffered, defer: false)
            (other.isReleasedWhenClosed, other.alphaValue) = (false, 0)
            other.orderBack(nil)
            window.orderOut(nil); await wait(2)
            await state("hidden") { await wait(12) }
            window.orderBack(nil); other.orderOut(nil); await wait(1)
        }
        say("END")
        exit(0)
    }
}
#endif
