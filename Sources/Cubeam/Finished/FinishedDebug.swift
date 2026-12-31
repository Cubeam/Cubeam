#if DEBUG
import AppKit
import CubeamCore
import SwiftUI

/// Trying out the whole way without a menu bar item and without a window.
enum FinishedDebug {
    static var play: String? { ProcessInfo.processInfo.environment["CUBEAM_FINISHED"] }
    private static let began = Date.now
    static func say(_ s: String) { FileHandle.standardError.write(Data((String(format: "%7.1f  ", Date.now.timeIntervalSince(began)) + s + "\n").utf8)) }

    /// `CUBEAM_FINISHED="free 13; until room 60; list; yes; until done 60; undo; until back 60"`, with `CUBEAM_SANDBOX` and with `CUBEAM_STORE` for settings of its own.
    /// `watch 900` only looks on and says what would be asked. Without a sandbox nothing can be erased: the main program refuses.
    @MainActor static func run(_ play: String) -> Never {
        if play.hasPrefix("pictures ") { draw(into: String(play.dropFirst(9))) }
        let g = FinishedGuard(), store = g.store
        var free: Int64?, last = ""
        g.show = { say("window: \(words(g))") }
        g.hide = { say("window closed, icon \(g.isApart ? "apart" : "whole")") }
        g.changed = { let now = g.isApart ? "apart" : "whole"; if now != last { last = now; say("icon \(now)") } }
        Task { @MainActor in
            let ticking = Task { while !Task.isCancelled { g.tick(free: free ?? DiskSpace.current(at: .homeDirectory)?.free); try? await Task.sleep(for: .seconds(20)) } }
            for step in play.split(separator: ";").map({ $0.split(separator: " ").map(String.init) }) where !step.isEmpty {
                let number = step.last.flatMap(Double.init) ?? 0
                switch step[0] {
                case "on": store.isOn = true; g.reload()
                case "set":
                    for w in step.dropFirst() {
                        let on = !w.hasPrefix("-")
                        switch w.trimmingCharacters(in: ["-"]) { case "asks": store.asks = on; case "merged": store.goesWhenMerged = on; case "room": store.tellsRoom = on; default: store.limit = Int(w) ?? 15 }
                    }
                    g.reload()
                case "free": free = Int64(number * 1e9); g.tick(free: free)
                case "wait": try? await Task.sleep(for: .seconds(number))
                case "until":
                    let end = Date.now.addingTimeInterval(number)
                    while Date.now < end, kind(g.scene) != step[1] { try? await Task.sleep(for: .milliseconds(100)) }
                    say(kind(g.scene) == step[1] ? "\(step[1]) is here" : "NO \(step[1]) after \(Int(number)) s, but \(kind(g.scene))")
                case "list": g.isList = true
                case "yes": say("yes"); g.yes()
                case "later": say("later"); g.later()
                case "always": say("always"); g.always()
                case "undo": say("undo"); g.undo()
                case "click": say("click on the icon"); g.bringBack()
                case "sh": say("$ " + step.dropFirst().joined(separator: " ")); _ = OwnName.run("/bin/sh", ["-c", step.dropFirst().joined(separator: " ")], limit: 60)
                case "report": await report(store)
                case "first": await first(store, step.last ?? "")
                case "watch":
                    let end = Date.now.addingTimeInterval(number)
                    while Date.now < end { try? await Task.sleep(for: .seconds(min(300, max(1, end.timeIntervalSinceNow)))); spent() }
                default: say("? \(step[0])")
                }
            }
            ticking.cancel()
            spent()
            exit(0)
        }
        RunLoop.main.run()
        exit(0)
    }

    /// The settings page as somebody sees it who switches it on for the first time: `first quit`, `first later`, `first clean`.
    @MainActor private static func first(_ store: FinishedStore, _ answer: String) async {
        let c = FinishedChoice()
        c.read()
        c.isOn = true
        try? await Task.sleep(for: .milliseconds(300))
        while c.isLooking || c.pile?.isBusy == true { try? await Task.sleep(for: .milliseconds(100)) }
        say("GitHub \(c.link), no answer about \(c.silent), offered before \(store.hasOffered), pile \(c.pile.map { p in p.projects.map { "\($0.name) \($0.works.map(\.name))" }.joined(separator: ", ") + "; \(p.unfinished) unfinished, \(Format.size(p.freed))" } ?? "none")")
        switch answer {
        case "later": c.leavePile()
        case "clean":
            c.cleanPile()
            while c.pile?.isBusy == true { try? await Task.sleep(for: .milliseconds(100)) }
            if let out = c.pile?.outcome { let w = FinishedText.done(out); say("\(w.title) / \(w.line) \(out.failed)") }
            c.leavePile()
        default: break
        }
        say("then: offered \(store.hasOffered), \(store.repositories.count) projects known, \(c.gone.count) gone, book \(store.book)".prefix(700).description)
    }

    private static func spent() {
        var own = rusage(), children = rusage()
        getrusage(RUSAGE_SELF, &own); getrusage(RUSAGE_CHILDREN, &children)
        func seconds(_ r: rusage) -> Double { Double(r.ru_utime.tv_sec + r.ru_stime.tv_sec) + Double(r.ru_utime.tv_usec + r.ru_stime.tv_usec) / 1e6 }
        say(String(format: "processor: %.1f s here, %.1f s in the main program and git; memory %d MB here, at most %d MB there", seconds(own), seconds(children), own.ru_maxrss >> 20, children.ru_maxrss >> 20))
    }
    /// What is there and what each of the three ways would do with it. Nothing is erased, and names stay on this Mac.
    @MainActor private static func report(_ store: FinishedStore) async {
        guard let look: FinishedDesk.Look = await FinishedWords.ask(.look, store.repositories) else { return say("no answer") }
        say("\(store.repositories.count) projects, \(look.pulls.count) with worktrees of agents, \(look.silent.count) not known to GitHub; \(look.works.count) worktrees")
        let judged: [FinishedWork] = await FinishedWords.ask(.judge, look.works, limit: 1800) ?? []
        for w in judged.sorted(by: { ($0.repository, $0.name) < ($1.repository, $1.name) }) {
            say("  \(URL(filePath: w.repository).lastPathComponent)/\(w.name): \(w.stage.map { "\($0)" } ?? "not sent") PR \(w.pull.map { "\($0.number)" } ?? "-"), stays: \(w.stay.map { "\($0)" } ?? "-"), quiet \(Int(w.quiet(at: .now) / 60)) min, only here \(w.onlyHere.count) (\(Format.size(w.onlyHere.reduce(0) { $0 + $1.size })))")
            for f in w.onlyHere.prefix(4) { say("      \(f.path)\(f.isFolder ? "/" : "") \(Format.size(f.size))") }
        }
        for way in [FinishedWay.listed, .asked, .merged] { say("\(way): \(judged.filter { way.allows($0) && (way != .merged || $0.stage == .merged) }.count)") }
        guard let o: RoomOffer = await FinishedWords.ask(.room, FinishedWords.Room(works: look.works, goal: 500_000_000_000), limit: 1800) else { return }
        say("offer: \(o.works.count) worktrees, \(Format.size(o.sizes.freed(Set(o.works.map(\.path))))) (each alone \(Format.size(o.sizes.own.values.reduce(0, +)))), caches \(Format.size(o.cacheBytes)) [\(FinishedText.names(o.caches))]")
        for w in o.unfinished { say("  left alone: \(w.name) \(Format.size(w.size ?? 0)), \(FinishedText.why(w))") }
    }

    private static func kind(_ s: FinishedGuard.Scene?) -> String {
        switch s { case .room: "room"; case .ask: "ask"; case .onlyHere: "only"; case .busy: "busy"; case .done: "done"; case .back: "back"; case .trouble: "trouble"; case .left: "left"; case nil: "nothing" }
    }
    @MainActor private static func words(_ g: FinishedGuard) -> String {
        switch g.scene {
        case .room(let word, let free, let o):
            let w = FinishedText.room(word, free: free, o, chosen: g.chosen, withCaches: g.withCaches, isList: g.isList)
            return "\(w.title) / \(w.line) [\(o.works.map { "\($0.name) \(FinishedText.state($0)) \(Format.size(o.sizes.own[$0.path] ?? 0))" }.joined(separator: ", ")); \(FinishedText.names(o.caches)); \(o.unfinished.map { "\($0.name): \(FinishedText.why($0))" }.joined(separator: ", "))]"
        case .ask(let all): let w = FinishedText.ask(all); return "\(w.title) / \(w.line) [\(all.map { "\($0.name) \(FinishedText.state($0))" }.joined(separator: ", "))]"
        case .onlyHere(let one): let w = FinishedText.onlyHere(one); return "\(w.title) / \(w.line)"
        case .busy(let isBack): return isBack ? "bringing back" : "cleaning"
        case .done(let out): let w = FinishedText.done(out); return "\(w.title) / \(w.line) \(out.failed)"
        case .back(let names, let withFiles): let w = FinishedText.back(names, withFiles: withFiles); return "\(w.title) / \(w.line)"
        case .trouble(_, let why): return "trouble: \(why)"
        case .left: return "an app in the Trash"
        case nil: return "nothing"
        }
    }

    // MARK: Pictures

    /// Drawn without appearing on the screen.
    @MainActor static func shoot(_ file: String, _ view: some View, _ width: CGFloat, _ appearance: NSAppearance) {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: 900), styleMask: [.borderless], backing: .buffered, defer: true)
        window.appearance = appearance
        let host = NSHostingView(rootView: view)
        window.contentView = host
        RunLoop.main.run(until: .now + 0.25)
        window.setContentSize(NSSize(width: width, height: host.fittingSize.height))
        RunLoop.main.run(until: .now + 0.35)
        host.layoutSubtreeIfNeeded()
        let size = host.bounds.size
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * 2), pixelsHigh: Int(size.height * 2), bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return }
        rep.size = size
        appearance.performAsCurrentDrawingAppearance { host.cacheDisplay(in: host.bounds, to: rep) }
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(filePath: file))
    }
    /// `CUBEAM_FINISHED="pictures /folder"` draws every window and page into files, light and dark. Nothing appears on the screen.
    @MainActor static func draw(into folder: String) -> Never {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let gb = { (n: Double) in Int64(n * 1e9) }, repo = "/x/shop-api"
        func work(_ name: String, _ number: Int, _ stage: FinishedWork.Stage?, _ size: Double, _ stay: FinishedWork.Stay? = nil) -> FinishedWork {
            FinishedWork(path: "/x/w/" + name, repository: repo, branch: name, head: "a", pull: Pull(number: number, state: .open, head: "a", branch: name), stage: stage, stay: stay, size: gb(size))
        }
        let three = [work("login-fix", 128, .merged, 3.6), work("search-filter", 131, .sent, 2.3), work("dark-theme", 133, .sent, 1.4)]
        func offer(_ works: [FinishedWork], shared: Double = 0, cache: Double = 0, unfinished: [FinishedWork] = []) -> RoomOffer {
            var o = RoomOffer()
            o.works = works; o.sizes = TogetherSize(own: Dictionary(uniqueKeysWithValues: works.map { ($0.path, $0.size!) }), together: gb(shared)); o.chosen = Set(works.map(\.path)); o.unfinished = unfinished
            if cache > 0 { o.caches = zip(["npm", "Xcode", "Gradle"], [0.2, 0.5, 0.3]).map { CleanItem(url: URL(filePath: "/x/" + $0), kind: .developer, name: $0, group: "", size: gb(cache * $1), verdict: .safe) } }
            return o
        }
        func gone(_ name: String, _ project: String, _ size: Double, _ days: Int, back: Bool = false) -> GoneWorktree { .pretend(path: "/x/w/" + name, repository: "/x/" + project, size: gb(size), at: Calendar.current.date(byAdding: .day, value: -days, to: .now)!, isBack: back) }
        var made = FinishedOutcome(), held = FinishedOutcome()
        (made.gone, made.erased, made.before, made.after) = ([gone("a", "shop-api", 1, 0), gone("b", "shop-api", 1, 0), gone("c", "shop-api", 1, 0)], gb(8.2), gb(13), gb(21.2))
        held = made; (held.after, held.isHeld) = (gb(13), true)
        var alone = work("login-fix", 1, .sent, 3.6)
        alone.onlyHere = [.init(path: "demo.mov", size: gb(1.8))]
        let low = offer(three, shared: 0.9), short = offer([work("login-fix", 128, .merged, 1.5)], cache: 7.1, unfinished: [work("payment-api", 1, nil, 6.4, .unsaved(3)), work("chat-ui", 2, nil, 3.9, .working)])
        let scenes: [(String, FinishedGuard.Scene, Bool)] = [
            ("joy-1", .room(.low, free: gb(13), low), false), ("joy-2-royxat", .room(.low, free: gb(13), low), true), ("joy-3-kesh", .room(.low, free: gb(13), short), true),
            ("joy-4-tez", .room(.fast(lost: gb(6)), free: gb(19), low), false), ("joy-5-tang", .room(.tight, free: gb(4.6), offer(three, shared: 0.9, cache: 7.5)), false),
            ("joy-6-keyin", .done(made), false), ("joy-7-held", .done(held), false),
            ("pr-1", .ask([work("login-fix", 128, .sent, 3.6)]), false), ("pr-2-three", .ask(three), false), ("pr-3-merge", .ask([three[0]]), false), ("pr-4-fayl", .onlyHere(alone), false),
            ("pr-5-band", .busy(isBack: false), false), ("pr-6-qaytdi", .back(["login-fix"], withFiles: true), false), ("pr-7-uzun", .ask([work("zealous-hopper-81adc9-mobile-onboarding", 128, .sent, 3.6)]), false)]
        for look in ["light", "dark"] {
            let appearance = NSAppearance(named: look == "light" ? .aqua : .darkAqua)!, ground = look == "light" ? Color(hex: 0xa2bbe8) : Color(hex: 0x26355a)
            func shoot(_ name: String, _ view: some View, _ width: CGFloat) { Self.shoot("\(folder)/\(name)-\(look).png", view, width, appearance) }
            for (name, scene, isList) in scenes {
                let g = FinishedGuard()
                g.pretend(scene, isList: isList, step: (2, 6))
                shoot(name, FinishedView().environment(g).environment(LeftGuard(g)).padding(20).background(ground), FinishedPanel.width + 40)
            }
            let app = AppModel()
            let list = [gone("login-fix", "shop-api", 3.6, 0), gone("search-filter", "shop-api", 2.3, 0), gone("dark-theme", "shop-api", 1.4, 0, back: true), gone("onboarding", "mobile-app", 2.6, 1), gone("price-table", "landing", 4.8, 4)]
            let pages: [(String, (FinishedChoice) -> Void)] = [
                ("sozlama-1-off", { $0.pretend(isOn: false, asks: false, merged: false, limit: 15, always: [], gone: [], link: .ready) }),
                ("sozlama-2-yoqildi", { $0.pretend(isOn: true, asks: false, merged: false, limit: 15, always: [], gone: [], link: .ready) }),
                ("sozlama-3-hammasi", { $0.pretend(isOn: true, asks: true, merged: true, limit: 20, always: ["/x/shop-api", "/x/landing"], gone: list, link: .ready) }),
                ("sozlama-5-jim", { $0.pretend(isOn: true, asks: true, merged: true, limit: 15, always: [], gone: [], link: .ready, silent: ["gitlab-app", "crm", "landing", "bot", "shop"]) }),
                ("sozlama-4-gh", { $0.pretend(isOn: true, asks: true, merged: false, limit: 15, always: [], gone: [], link: .missing) })]
            for (name, set) in pages {
                let choice = FinishedChoice()
                set(choice)
                shoot(name, SettingsView.worktreesPage.environment(choice).environment(app).font(.ui(.body)).toggleStyle(.switch).background(Ground(light: 0.957, dark: 0.088)), 520)
            }
            let choice = FinishedChoice()
            func many(_ project: String, _ n: Int, _ stage: FinishedWork.Stage, _ size: Double) -> FinishedChoice.Pile.Project { .init(path: "/x/" + project, works: (0..<n).map { i in var w = work("\(project)\(i)", i, stage, size / Double(n)); w.small = i == 0 ? 3 : 0; return w }) }
            let projects = [many("shop-api", 7, .merged, 18.4), many("mobile-app", 4, .sent, 10.2), many("landing", 1, .merged, 2.8)], all = projects.flatMap(\.works)
            choice.pretend(isOn: true, asks: false, merged: false, limit: 15, always: [], gone: list, link: .ready,
                           pile: .init(projects: projects, sizes: TogetherSize(own: Dictionary(uniqueKeysWithValues: all.map { ($0.path, $0.size!) })), chosen: Set(projects.map(\.path)), unfinished: 5))
            shoot("first", PileSheet().environment(choice).background(.dialog), 520)
            shoot("gone", GoneSheet().environment(choice).background(.dialog), 520)
            shoot("github", ConnectingGitHub(link: .missing).background(.dialog), 340)
        }
        exit(0)
    }
}
#endif
