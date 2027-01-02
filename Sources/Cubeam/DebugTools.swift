#if DEBUG
import AppKit
import CubeamCore
import MetalKit
import SwiftUI

/// Only in debug builds: a scripted walk for screenshots, and measurements.
@MainActor enum DebugTools {
    static func runIfAsked() {
        let args = CommandLine.arguments
        if args.contains("--copies") { countCopies() }
        if args.contains("--agents") { countAgents() }
        if let i = args.firstIndex(of: "--apps"), args.count > i + 1 { countApps(URL(filePath: args[i + 1])) }
        if let i = args.firstIndex(where: { $0 == "--muzlat" || $0 == "--erit" }), args.count > i + 1 { freeze(args[i + 1], back: args[i] == "--erit") }
        if let i = args.firstIndex(of: "--history") { args.count > i + 1 ? carryOn(URL(filePath: args[i + 1]), seconds: args.count > i + 2 ? Double(args[i + 2]) ?? 60 : 60) : readHistory() }
        if let i = args.firstIndex(of: "--glyphs"), args.count > i + 1 { BarDebug.drawGlyphs(to: URL(filePath: args[i + 1])); exit(0) }
        if args.contains("--inside") { measureInside() }
        if let i = args.firstIndex(of: "--live"), args.count > i + 1 { timeLook(URL(filePath: args[i + 1])) }
        if args.contains("--names") { nameDisk() }
        if let i = args.firstIndex(of: "--cube"), args.count > i + 1 { CubeDebug.draw(to: URL(filePath: args[i + 1]), args.dropFirst(i + 2).map { $0 }) }
        if let i = args.firstIndex(of: "--intro"), args.count > i + 1 { IntroDebug.run(URL(filePath: args[i + 1]), args.dropFirst(i + 2).map { $0 }) }
        if let i = args.firstIndex(of: "--orbit-film"), args.count > i + 1 { OrbitFilm.run(URL(filePath: args[i + 1]), args.dropFirst(i + 2).map { $0 }) }
        if let i = args.firstIndex(of: "--orbits"), args.count > i + 2 { OrbitDebug.run(URL(filePath: args[i + 1]), URL(filePath: args[i + 2]), args.dropFirst(i + 3).map { $0 }) }
        SpokenDebug.readIfAsked()
        if let i = args.firstIndex(of: "--ask"), args.count > i + 2 { ask(Array(args[(i + 2)...]), into: URL(filePath: args[i + 1])) }
    }

    /// Is an opened piece the same on the left and on the right, and does every name fit, whatever was found and however large the window? Nothing is shown.
    private static func measureInside() -> Never {
        var wrong: [String] = [], count = 0
        let sizes = [CGSize(width: 980, height: 660), CGSize(width: 1120, height: 740), CGSize(width: 1440, height: 900), CGSize(width: 1800, height: 1130)]
        let weights: [[Float]] = [[15.1, 8.1, 2.9, 0.3], [0.2, 0.1, 0.05, 0.02], [180, 0.4, 0.3, 0.01], [60, 58, 55, 50], [9, 0, 0, 0]]
        var all: [(String, InsideFacts)] = []
        for w in weights { for n in 0...4 { for hasRest in [true, false] { for hasIce in n % 2 == 1 || n > 2 ? [false] : [false, true] {
            var f = InsideFacts(from: hasIce ? .ice : .agents)
            f.parts = w.prefix(n).map { .init(sign: .check, gb: $0) }
            (f.hasRest, f.hasIce, f.isWhole) = (hasRest && n + (hasIce ? 1 : 0) > 0, hasIce, w.prefix(n).allSatisfy { $0 == 0 })
            all.append(("\(n) of \(w)\(hasRest ? " and the rest" : "")\(hasIce ? " beside ice" : "")", f))
        } } } }
        var bare = InsideFacts(from: .large)
        bare.isBare = true
        all.append(("nothing in it", bare))
        for size in sizes { for (name, facts) in all {
            count += 1
            func check(_ isRight: Bool, _ word: String) { if !isRight { wrong.append("\(Int(size.width))x\(Int(size.height)), \(name): \(word)") } }
            let body = InsideBody.rest(facts, size: size), camera = CubeCamera(size: size), at = CubeLayout(size), middle = size.width / 2
            let reaches = body.stands.map { body.reach($0, in: camera) }, whole = reaches.reduce(CGRect.null) { $0.union($1) }
            check(body.isResting, "is not at rest")
            check(abs(whole.midX - middle) < 0.7, "the cube stands \(whole.midX - middle) from the middle")
            // What stands left and right of the front edge has one outline.
            func pillar(_ left: Bool) -> CGRect { zip(body.stands, reaches).reduce(CGRect.null) { $1.0.seat.x != $1.0.seat.z && ($1.0.seat.x < $1.0.seat.z) == left ? $0.union($1.1) : $0 } }
            let l = pillar(true), r = pillar(false)
            if !l.isNull || !r.isNull { check(abs(l.minY - r.minY) < 0.7 && abs(l.maxY - r.maxY) < 0.7 && abs(l.width - r.width) < 0.7, "the sides differ: \(l) \(r)") }
            let labels = InsideBody.labels(facts, size: size), left = labels.filter { $0.side == .left }, right = labels.filter { $0.side == .right }
            for a in left where facts.parts.count != 1 {
                check(right.contains { abs($0.at.y - a.at.y) < 0.7 && abs((middle - a.at.x) - ($0.at.x - middle)) < 0.7 }, "a name at the left has none across from it")
            }
            for side in [left, right] {
                let ys = side.map(\.at.y).sorted()
                for (a, b) in zip(ys, ys.dropFirst()) { check(b - a >= 44, "names \(b - a) apart") }
            }
            for n in labels {
                let half: CGFloat = 20, top = n.side == .above ? n.at.y - 2 * half : n.side == .below ? n.at.y : n.at.y - half, low = n.side == .above ? n.at.y : n.side == .below ? n.at.y + 2 * half : n.at.y + half
                check(top > at.title + 40 && low < at.line - 12, "a name from \(top) to \(low) meets the words above or below")
                // The longest name in three languages, with its tick.
                check(n.side == .left ? n.at.x > 210 : n.side == .right ? size.width - n.at.x > 210 : true, "no room for a long name beside the cube")
            }
        } }
        for size in sizes { wrong += measureLone(size) }
        // The first page and the page of the disk say one and the same free room, however long ago the disk was read.
        let map = MapModel()
        map.show(MapDemo.make())
        map.free = 78_000_000_000
        if map.room != 78_000_000_000 { wrong.append("the disk says another free room than the first page") }
        wrong += measureUpdate(sizes)
        print(wrong.isEmpty ? "even: \(count) cubes" : wrong.prefix(40).joined(separator: "\n") + "\n\(wrong.count) wrong")
        exit(wrong.isEmpty ? 0 : 1)
    }

    /// One piece alone beside its list: as wide as it should be, in its place, the same at both sides, and clear of the list.
    private static func measureLone(_ size: CGSize) -> [String] {
        var wrong: [String] = []
        for (part, gb) in [(CubePart.apps, Float(0)), (.large, 0.1), (.large, 40), (.large, 900)] {
            func check(_ isRight: Bool, _ word: String) { if !isRight { wrong.append("\(Int(size.width))x\(Int(size.height)), \(part) alone with \(gb) GB: \(word)") } }
            var facts = CubeFacts(strips: gb > 0 ? [part: [.init(gb: gb)], .junk: [.init(gb: 30)]] : [.junk: [.init(gb: 30)]], isChecked: true, stand: .beside)
            facts.lone = part
            let body = CubeBody()
            (body.facts, body.isStill) = (facts, true)
            for _ in 0..<2 { body.step(0, snap: true) }
            let camera = body.camera(size), g = body[part], root = body.root
            func seen(_ p: SIMD3<Float>) -> CGPoint { let w = root * SIMD4(p, 1); return camera.point(of: [w.x, w.y, w.z]) }
            let out: Float = part == .apps ? 0.68 : 0.5, corners = [-out, out].flatMap { x in [-0.5, 0.5 + g.open].flatMap { y in [-out, out].map { seen(g.at + [x, y, $0]) } } }
            let xs = corners.map(\.x), middle = seen(g.at + [0, g.open / 2, 0]), left = xs.min()!, right = xs.max()!
            check(body.isResting, "is not at rest")
            check(CubePart.allCases.allSatisfy { body[$0].away == ($0 == part ? 0 : 1) }, "the others are still there")
            check(abs(middle.x - InsideBody.side.x) < 0.7 && abs(middle.y - size.height * InsideBody.side.y) < 0.7, "it stands at \(middle)")
            check(abs(left + right - 2 * middle.x) < 1.5, "the sides differ: \(middle.x - left) and \(right - middle.x)")
            check(abs(Float(right - left) / (2 * out) / Float(2).squareRoot() - CubeCamera.single) < 12, "it is \((right - left) / CGFloat(2 * out) / 2.0.squareRoot()) wide")
            check(left > 12 && right < InsideList.left(size.width) - 8, "from \(left) to \(right) it meets the list or the edge")
        }
        return wrong
    }

    /// The page of a new version: the cube stays between the words and the list, and the list off the buttons. And the buttons of every foot have room for their words in three languages.
    private static func measureUpdate(_ sizes: [CGSize]) -> [String] {
        var wrong: [String] = []
        for size in sizes {
            let at = CubeLayout(size), place = UpdatePlace(at)
            func check(_ isRight: Bool, _ word: String) { if !isRight { wrong.append("\(Int(size.width))x\(Int(size.height)), new version: \(word)") } }
            for list in [0, 3 * place.row(3), 8 * place.row(8) + 6, place.list] where list <= place.list {
                let cube = place.cube(list: list), low = list > 0 ? size.height - place.bottom - list : at.button - 23
                check(cube.middle - cube.tall / 2 > place.top + place.head + 4, "the cube meets the words above a list of \(list)")
                check(cube.middle + cube.tall / 2 < low - 4, "the cube meets what is below it, a list of \(list)")
                check(cube.tall > 110, "the cube is only \(cube.tall) high above a list of \(list)")
            }
            check(at.button - 23 - (size.height - place.bottom) > 12, "the list meets the buttons")
            let feet: [[Phrase]] = [["Qaytariş", "Joyni böşatiş", "Tayyor"], ["Bekor qiliş", "Butunlay öçiriş"], ["Oxirgi natija", "Tekşiriş"], ["Keyinroq", "Yangilaş"], ["Keyinroq", "Qayta uriniş"], ["Bekor qiliş", "Yuboriş"]]
            for foot in feet { for language in Language.allCases {
                let words = foot.map { ($0.text(in: language) as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: TextSize.lead.rawValue, weight: .semibold)]).width }
                for notes in [false, true] {
                    let one = EvenRow.width(words.map { $0 + 28 }, least: CubeButtonStyle.width, in: CubeButtons<EmptyView, EmptyView, EmptyView>.room(size.width, besideNotes: notes))
                    // Between two notes words may shrink to 0.8. Elsewhere they are all as large as each other, and nothing is ever cut off.
                    check((words.max() ?? 0) * (notes ? 0.8 : 1) <= one - 28, "no room for the words of \(foot.map { $0.text(in: language) }) in \(one)\(notes ? " between the notes" : "")")
                }
            } }
        }
        return wrong
    }

    /// Reads the real disk and prints what the map would call everything on it. Nothing is written.
    private static func nameDisk() -> Never {
        TreeWalker.forbidCloudDownloads()
        Task.detached {
            let began = Date(), w = Workspace.live, home = w.home.path, full = AppModel.hasFullAccess()
            guard let disk = DiskSpace.current(at: w.home), let map = try? await DiskMapScanner(w, fullAccess: full).scan(disk: disk, progress: { _ in }) else { exit(1) }
            let read = -began.timeIntervalSinceNow, named = Date()
            _ = map.names.things(in: map.names.disk(map))
            print("full access: \(full), closed: \(map.closed), read in \(Int(read)) s, the first page named in \(Int(-named.timeIntervalSinceNow * 1000)) ms")
            func tell(_ thing: DiskThing, _ depth: Int) {
                for t in map.names.things(in: thing).prefix(depth == 0 ? 14 : 12) where t.size > 300_000_000 {
                    let cleaner = MapModel.cleaner(of: t, in: w).map { " [\($0.section.rawValue)\($0.isAll ? "" : " \(Format.size($0.size))")]" } ?? ""
                    print(String(repeating: "    ", count: depth) + (t.canOpen ? "> " : "- ") + MapText.placed(MapText.name(t) + "  " + Format.size(t.size), t, home: home) + cleaner + (MapText.about(t).map { " | " + $0 } ?? ""))
                    if t.canOpen, depth < 2 { tell(t, depth + 1) }
                }
            }
            tell(map.names.disk(map), 0)
            exit(0)
        }
        dispatchMain()
    }

    /// Reads the real disk and prints what the first page of the diary would say. Nothing is written, so the diary the person uses stays as it is.
    private static func readHistory() -> Never {
        TreeWalker.forbidCloudDownloads()
        Task.detached {
            let began = Date(), w = Workspace.live
            guard let disk = DiskSpace.current(at: w.home) else { exit(1) }
            let full = AppModel.hasFullAccess()
            do {
                let found = try await DiskMapScanner(w, fullAccess: full).read(since: DiskDiary().since(), disk: disk, isQuiet: false) { _ in }
                var diary = DiskDiary()
                diary.note(found.reading, arrivals: found.arrivals)
                print("full access \(full), \(found.reading.roots.count) roots, \(found.arrivals.count) arrivals, \(Date().timeIntervalSince(began)) s")
                print(diary.answer())
                for s in DiskDiary.sums(diary.pages(last: 30)).prefix(20) { print("  \(HistoryText.name(s.owner)): \(HistoryText.added(s.added)), \(s.place ?? "")") }
                for p in diary.pages(last: 30) { print("  \(HistoryText.name(p.day)): \(Format.size(p.added))  " + p.changes.prefix(3).map { "\(HistoryText.name($0.owner)) \(Format.size($0.bytes))" }.joined(separator: ", ")) }
            } catch { print(error) }
            exit(0)
        }
        dispatchMain()
    }

    /// `--history file seconds`: one go at the real disk for a copy of the diary. What is left waits beside the copy for the next go; once all is read the copy gets its page and the last week is printed.
    private static func carryOn(_ file: URL, seconds: Double) -> Never {
        TreeWalker.forbidCloudDownloads()
        Task.detached(priority: .utility) {
            let w = Workspace.live, keeper = DiaryKeeper(file), began = Date.now
            guard file.path != DiskDiary.file(in: w, id: OwnID.app).path, let disk = DiskSpace.current(at: w.home) else { print("give it a copy"); exit(1) }
            func spent() -> String {
                var use = rusage()
                getrusage(RUSAGE_SELF, &use)
                return "\(Int(Date.now.timeIntervalSince(began))) s, \(use.ru_utime.tv_sec + use.ru_stime.tv_sec) s of processor, at most \(use.ru_maxrss / 1_000_000) MB of memory"
            }
            do {
                switch try DiskMapScanner(w, fullAccess: AppModel.hasFullAccess()).readOn(keeper.part, for: keeper.load(), disk: disk, seconds: seconds) {
                case .part(let folders, let waiting):
                    print("\(folders) folders read, at least \(waiting) left, \(spent()), kept in \((try? Data(contentsOf: keeper.part).count) ?? 0) bytes")
                case .whole(let reading, let arrivals):
                    var levels = BarStore().history
                    levels.note(reading.free, on: DiskHistory.day(reading.at))
                    let diary = try await keeper.keep(reading, arrivals: arrivals, levels: levels)
                    print("whole, \(spent()), \(reading.roots.count) roots, closed: \(reading.closed.sorted().prefix(12))")
                    print(HistoryText.headline(diary.answer(), isTraced: false))
                    for p in diary.pages(last: 7) {
                        print("\(HistoryText.name(p.day))\(p.isTraced ? ", traced" : ""): \(Format.size(p.added)) came, \(Format.size(p.removed)) went")
                        for c in p.changes where abs(c.bytes) >= 500_000_000 { print("    \(HistoryText.name(c.owner)) \(c.bytes < 0 ? HistoryText.removed(-c.bytes) : HistoryText.added(c.bytes))  \(c.place ?? "")") }
                    }
                    print("panel: " + FillWatch.week(diary).map { "\(HistoryText.name($0.owner)) \($0.net < 0 ? HistoryText.removed(-$0.net) : HistoryText.added($0.net))" }.joined(separator: ", "))
                    print("holders: " + diary.owners.prefix(12).map { "\(HistoryText.name($0.owner)) \(Format.size($0.size))" }.joined(separator: ", "))
                }
            } catch { print(error) }
            exit(0)
        }
        dispatchMain()
    }

    /// `--ask folder "question" …`: reads the real Mac and prints what Cubeam answers by itself and writes into the folder what would go to an AI. Nothing is sent, moved or remembered.
    private static func ask(_ questions: [String], into folder: URL) -> Never {
        TreeWalker.forbidCloudDownloads()
        setlinebuf(stdout)
        Task.detached {
            let w = Workspace.live, running = AppModel.runningApps(), began = Date(), env = ProcessInfo.processInfo.environment
            func say(_ s: String) { print("\(Int(Date().timeIntervalSince(began))) s  \(s)") }
            // The real memory of the owners is only read: a copy of it is what this run writes to.
            let memory = folder.appending(path: "facts")
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            if !FileManager.default.fileExists(atPath: memory.path) { try? FileManager.default.copyItem(at: OriginKeeper.file(in: w, id: BarControl.mainID), to: memory) }
            var s = MacFacts.Source(home: w.home)
            s.disk = DiskSpace.current(at: w.home)
            let diary = DiskDiary.load(DiskDiary.file(in: w, id: OwnID.app))
            s.diary = diary
            if let disk = s.disk { s.forecast = BarStore().history.forecast(total: disk.total) }
            // Only what the questions need, as in the app.
            if questions.contains(where: { q in Wish.of(q).map { !$0.lists(disk: s.disk).isEmpty } ?? MacFacts.scope(of: q).space }) {
                async let agents = AgentScanner(w, runningApps: running).scan { _ in }
                async let developer = DeveloperScanner(w, runningApps: running).scan { _ in }
                async let junk = JunkScanner(w, runningApps: running, ownBundleID: BarControl.mainID).scan { _ in }
                async let large = LargeFileScanner(w).scan { _ in }
                async let apps = AppScanner(w, runningApps: running, ownBundleID: BarControl.mainID, memory: memory, fullAccess: AppModel.hasFullAccess()).scan { _ in }
                if let git = Git.locate() {
                    let scanner = WorktreeScanner(w, git: git)
                    if let all = try? await scanner.repositories(progress: { _ in }) { s.agents = (try? await scanner.scan(all, known: FinishedStore().settledPulls) { _ in }) ?? [] }
                }
                s.agents += (try? await agents) ?? []
                (s.developer, s.junk, s.large, s.apps) = ((try? await developer) ?? [], (try? await junk) ?? [], (try? await large) ?? [], (try? await apps) ?? [])
                say("agents \(s.agents.count), developer \(s.developer.count), junk \(s.junk.count)")
                say("large \(s.large.count), apps \(s.apps.count)")
            }
            let monitor = Monitor()
            monitor.begin()
            _ = await monitor.look()
            try? await Task.sleep(for: .seconds(1.5))
            let vitals = await monitor.look()
            var book: OriginBook?, facts: OriginFacts?
            for (n, q) in questions.enumerated() {
                if let wish = Wish.of(q) {
                    var known = Finding.Source(home: w.home)
                    (known.disk, known.diary, known.forecast, known.vitals) = (s.disk, s.diary, s.forecast, wish.isAboutNow ? vitals : nil)
                    (known.items, known.apps) = (s.agents + s.developer + s.junk + s.large, s.apps)
                    known.running = running
                    if !s.apps.isEmpty { known.read = [.junk, .agents, .developer, .large, .apps] }
                    while let missing = Finding.of(wish, known).missing(for: wish, known) {
                        switch missing {
                        case .owners:
                            if book == nil { facts = try? await OriginKeeper.shared.facts(in: w, file: memory, fullAccess: AppModel.hasFullAccess()); book = facts.map { OriginBook(OriginJudge($0)) } ?? OriginBook(); say("owners") }
                            known.origins = book
                        case .app(let id):
                            known.apps += (try? await AppScanner(w, runningApps: running, ownBundleID: BarControl.mainID, memory: memory, fullAccess: AppModel.hasFullAccess()).scan(only: id, facts: facts) { _ in }) ?? []
                            known.asked.insert(id); say("app \(id)")
                        case .bin: known.bin = Bin.look(in: w)
                        case .lists(let all): known.read.formUnion(all); say("would read \(all.map(\.rawValue).sorted())")
                        }
                    }
                    let source = known, p = await MainActor.run { Finding.of(wish, source).plan() }
                    if env["CUBEAM_PARTS"] != nil {
                        let index = SearchIndex(items: known.items, apps: known.apps, home: w.home), query = index.query(q)
                        print(wish, Finding.of(wish, known).kind, query.parts.map(\.label), index.ignored(query).map(\.label), index.search(query).prefix(5).map { "\($0.item.name) \($0.isNamed) \($0.item.verdict)" })
                    }
                    if env["CUBEAM_ROWS"] != nil {
                        // What would go for good by one yes, what only to the Trash, and what the last look at the files says against the first.
                        let remover = Remover(w, git: nil, runningApps: { running })
                        for s in p.steps { for i in s.items.sorted(by: { $0.size > $1.size }) {
                            let atOnce = i.comesBack ? remover.comesBack(i) ? "FOR GOOD" : "trash, by its contents" : "trash"
                            print("   \(s.title) | \(atOnce) | \(Format.size(i.size)) | \(i.group.text) | \(i.fullName) | \(i.url.path)")
                        } }
                    }
                    print("\n\(q)\n   \(p.answer)\n   \(p.detail)")
                    for b in p.bars { print("   · \(b.name) \(b.figure)") }
                    for s in p.steps { print("   → \(s.title): \(s.items.isEmpty ? "" : "\(s.items.count) ta, ")\(s.why)") }
                }
                let scope = MacFacts.scope(of: q)
                var own = s
                own.question = q
                if !scope.space { own = MacFacts.Source(home: w.home); own.disk = s.disk }
                if scope.load { own.load = MacFacts.Load(vitals) { $0.name } }
                let facts = MacFacts(own), a = AIAsk(model: "", rules: Plan.rules, message: AIAsk.message(question: q, earlier: [], rows: facts.rows))
                try? a.message.write(to: folder.appending(path: "\(n + 1).message.txt"), atomically: true, encoding: .utf8)
                if n == 0 {
                    try? a.rules.write(to: folder.appending(path: "rules.txt"), atomically: true, encoding: .utf8)
                    try? Plan.schemaText.write(to: folder.appending(path: "schema.json"), atomically: true, encoding: .utf8)
                }
                say("\(q): \(facts.rows.count) rows, \(a.letters) letters")
            }
            exit(0)
        }
        dispatchMain()
    }

    /// Reads the real home folder for equal files and prints only how many and how long it took. Nothing is named, nothing is moved.
    private static func countCopies() -> Never {
        TreeWalker.forbidCloudDownloads()
        Task.detached {
            let began = Date(), items = (try? await CopyScanner(.live).scan { _ in }) ?? [], sets = CopySet.make(items, keeping: [:])
            for g in CopyScanner.order { let own = sets.filter { $0.kept.group == g }; print(g.text, own.count, Format.size(own.reduce(0) { $0 + $1.size })) }
            let home = Workspace.live.home.path.count + 1
            let places = Dictionary(grouping: sets.flatMap(\.extras)) { String($0.url.path.dropFirst(home)).split(separator: "/").first.map(String.init) ?? "" }
            for (p, i) in places.sorted(by: { $0.value.count > $1.value.count }).prefix(8) {
                let kinds = Dictionary(grouping: i, by: \.url.pathExtension).mapValues(\.count).sorted { $0.value > $1.value }.prefix(4).map { "\($0.key) \($0.value)" }
                print("  \(p): \(i.count), depth \(i.map { $0.url.pathComponents.count }.reduce(0, +) / i.count), \(kinds)")
            }
            print("sets \(sets.count), files \(items.count), \(Date().timeIntervalSince(began)) s")
            exit(0)
        }
        dispatchMain()
    }

    /// `--muzlat Projects/dokon` and `--erit dokon` without a window, to be killed at any moment. Only inside a sandbox.
    private static func freeze(_ name: String, back: Bool) -> Never {
        guard let path = ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] else { fatalError("CUBEAM_SANDBOX") }
        let space = Workspace.sandbox(URL(filePath: path).resolvingSymlinksInPath())
        Task.detached {
            let freezer = Freezer(space), remover = Remover(space, git: nil, runningApps: { [] })
            freezer.tidy()
            do {
                if back {
                    guard let f = freezer.list().first(where: { $0.name == name }) else { print("?"); exit(2) }
                    print(try await freezer.thaw(f, remover: remover).url.path)
                } else {
                    guard let p = try await ProjectScanner(space).scan(progress: { _ in }).first(where: { $0.url.path.hasSuffix("/" + name) }) else { print("?"); exit(2) }
                    print(try await freezer.freeze(p, remover: remover).0.archive.path)
                }
                exit(0)
            } catch { print(error); exit(1) }
        }
        dispatchMain()
    }

    /// Reads the apps of the real Mac twice, all anew and then only what changed, and tells the time and the memory it held. Nothing is moved, and what it learns goes to `file`, never to the place the app keeps it in.
    private static func countApps(_ file: URL) -> Never {
        @Sendable nonisolated func held() -> (now: UInt64, most: UInt64) {
            var r = rusage_info_v4()
            _ = withUnsafeMutablePointer(to: &r) { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(getpid(), RUSAGE_INFO_V4, $0) } }
            return (r.ri_phys_footprint / 1_000_000, r.ri_lifetime_max_phys_footprint / 1_000_000)
        }
        Task.detached {
            guard !FileManager.default.fileExists(atPath: file.path) else { print("\(file.path) is there already"); exit(1) }
            for round in ["anew", "again"] {
                let began = Date(), apps = (try? await AppScanner(.live, runningApps: AppModel.runningApps(), memory: file, fullAccess: AppModel.hasFullAccess()).scan { _ in }) ?? []
                let took = -began.timeIntervalSinceNow, rows = apps.map { "\($0.id) \($0.isGone) \($0.leftovers.map(\.id).sorted())" }.sorted(), now = held()
                print("\(round): \(apps.count) apps, \(apps.reduce(0) { $0 + $1.leftovers.count }) rows, print \(rows.joined().utf8.reduce(into: UInt64(5381)) { $0 = $0 &* 33 &+ UInt64($1) }), \(String(format: "%.1f", took)) s, \(now.now) MB now, \(now.most) MB at most"); fflush(stdout)
            }
            exit(0)
        }
        dispatchMain()
    }

    /// Reads the real Mac as the home page does, all parts side by side, and prints when how much was there to clean. Only times and sums, nothing is moved,
    /// and the memory of whose file is whose is a copy in `folder`.
    private static func timeLook(_ folder: URL) -> Never {
        let w = Workspace.live, running = AppModel.runningApps(), began = Date(), memory = folder.appending(path: "origin-\(getpid())")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? FileManager.default.copyItem(at: OriginKeeper.file(in: w, id: BarControl.mainID), to: memory)
        final class Sum: @unchecked Sendable { let lock = NSLock(); var steps: [(at: Double, size: Int64)] = [], all: Int64 = 0 }
        let sum = Sum(), ahead = HeadStart()
        // `junk,agents` after the folder reads only these, to see what each costs by itself.
        let only = CommandLine.arguments.last.flatMap { $0.contains("/") ? nil : Set($0.split(separator: ",").map(String.init)) }
        @Sendable func found(_ items: [CleanItem]) {
            let size = items.reduce(0) { $0 + ($1.preselected ? $1.size : 0) }
            sum.lock.withLock { guard size > 0 else { return }; sum.all += size; sum.steps.append((-began.timeIntervalSinceNow, sum.all)) }
        }
        @Sendable func end(_ name: String, _ items: [CleanItem]) { print("\(name): \(String(format: "%.1f", -began.timeIntervalSinceNow)) s, \(items.count) rows, ticked \(Format.size(items.reduce(0) { $0 + ($1.preselected ? $1.size : 0) }))"); fflush(stdout) }
        Task.detached {
            await withTaskGroup(of: Void.self) { group in
                if only?.contains("junk") ?? true { group.addTask { end("junk", (try? await JunkScanner(w, runningApps: running, ownBundleID: BarControl.mainID).scan(progress: { _ in }, found: found)) ?? []); await ahead.end() } }
                if only?.contains("developer") ?? true { group.addTask { end("developer", (try? await DeveloperScanner(w, runningApps: running).scan(progress: { _ in }, found: found)) ?? []) } }
                if only?.contains("large") ?? true { group.addTask { try? await ahead.wait(); end("large", (try? await LargeFileScanner(w).scan(progress: { _ in }, found: found)) ?? []) } }
                if only?.contains("agents") ?? true { group.addTask {
                    try? await ahead.wait()
                    async let traces = AgentScanner(w, runningApps: running).scan(progress: { _ in }, found: found)
                    var rows: [CleanItem] = []
                    if let git = Git.locate() { rows = (try? await WorktreeScanner(w, git: git).scan(known: FinishedStore().settledPulls, progress: { _ in }, found: found)) ?? [] }
                    end("agents", rows + ((try? await traces) ?? []))
                } }
                if only?.contains("apps") ?? true { group.addTask { try? await ahead.wait(); end("apps", ((try? await AppScanner(w, runningApps: running, memory: memory, fullAccess: AppModel.hasFullAccess()).scan { _ in }) ?? []).map(\.app)) } }
            }
            for s in sum.steps where s.at < 3 || s.size == sum.all { print("  \(String(format: "%.2f", s.at)) s  \(Format.size(s.size))") }
            for mark in [0.25, 0.5, 0.75, 0.9] { if let s = sum.steps.first(where: { Double($0.size) >= mark * Double(sum.all) }) { print("  \(Int(mark * 100))%: \(String(format: "%.1f", s.at)) s") } }
            exit(0)
        }
        dispatchMain()
    }

    /// Reads what agents left in the real home folder and prints the rows. Nothing is moved.
    private static func countAgents() -> Never {
        Task.detached {
            let began = Date(), items = (try? await AgentScanner(.live, runningApps: AppModel.runningApps()).scan { _ in }) ?? []
            for (group, rows) in Dictionary(grouping: items, by: \.group).sorted(by: { $0.key.text < $1.key.text }) {
                print("\(group.text): \(rows.count), \(Format.size(rows.reduce(0) { $0 + $1.size })), ticked \(Format.size(rows.filter(\.preselected).reduce(0) { $0 + $1.size }))")
                for i in rows.prefix(9) { print("   \(i.preselected ? "x" : i.verdict == .review ? "?" : "-") \(Format.size(i.size))  \(i.name)  |  \(i.note.text)") }
            }
            print("\(Date().timeIntervalSince(began)) s")
            exit(0)
        }
        dispatchMain()
    }

    /// `CUBEAM_TIMES=150` makes a pretend Mac's small files look like a real one's.
    private static func grow(_ model: AppModel, _ times: Double) {
        func grown(_ i: CleanItem) -> CleanItem {
            CleanItem(url: i.url, kind: i.kind, name: i.name, group: i.group, note: i.note, size: Int64(Double(i.size) * times), lastUsed: i.lastUsed, verdict: i.verdict, preselected: i.preselected)
        }
        for part in Set(model.parts + [.copies]) where model[part].phase == .results {
            var apps = model[part].apps
            for n in apps.indices {
                apps[n].app = grown(apps[n].app); apps[n].leftovers = apps[n].leftovers.map(grown)
                // Spotlight knows nothing about a pretend Mac.
                apps[n].opened = Date(timeIntervalSinceNow: [240, 45, 3][n % 3] * -86_400)
            }
            model[part].show(apps.isEmpty ? model[part].items.map(grown) : apps.flatMap { [$0.app] + $0.leftovers }, apps: apps)
        }
        model.freezer.grow(times)
    }

    /// `CUBEAM_LIST=all|rest|ice|chats…` opens a list of the page. On the pages that are a list it chooses the word above it: `CUBEAM_LIST=month`.
    private static func openList(_ model: AppModel, _ env: [String: String]) {
        guard let word = env["CUBEAM_LIST"] else { return }
        if model.openPart?.opensAsList == true {
            model.inside.only = Reason(rawValue: word)
            model.inside.query = env["CUBEAM_QUERY"] ?? ""
            return
        }
        model.inside.show(word == "all" ? .all : word == "rest" ? .rest : word == "ice" ? .ice : Reason(rawValue: word).map(InsideModel.List.reason))
        if let way = env["CUBEAM_WAY"] { model.inside.way = way == "kind" ? .kind : way == "age" ? .age : .reason }
        if let query = env["CUBEAM_QUERY"] { model.inside.query = query }
    }

    /// `CUBEAM_WALK=agents:scan` stops after that phase. Removal is allowed only inside a sandbox.
    private static func printMenus() {
        func show(_ menu: NSMenu, _ depth: Int) {
            for i in menu.items {
                print(String(repeating: "    ", count: depth) + (i.isSeparatorItem ? "---" : "\(i.title)  [\(i.action.map(NSStringFromSelector) ?? "-")] \(i.keyEquivalent)\(i.isHidden ? " hidden" : "")\(i.isAlternate ? " alternate" : "")"))
                if let sub = i.submenu { show(sub, depth + 1) }
            }
        }
        if let main = NSApp.mainMenu { show(main, 0) }
        fflush(stdout)
    }

    private static var hasDriven = false

    static func drive(_ model: AppModel) async {
        // The window can come back after it was closed.
        guard !hasDriven else { return }
        hasDriven = true
        // `CUBEAM_MENU=1` prints the menus, switches the language, prints them again and presses the settings item.
        if ProcessInfo.processInfo.environment["CUBEAM_MENU"] != nil {
            try? await Task.sleep(for: .seconds(3))
            // Items macOS adds only to an open menu, under its own words.
            let kit = Bundle(for: NSWindow.self)
            for key in ["Fill", "Center", "Move & Resize", "Left & Right", "Quarters_Header", "Full Screen Tile", "Enter Full Screen"] {
                NSApp.windowsMenu?.addItem(withTitle: kit.localizedString(forKey: key, value: nil, table: "MenuCommands"), action: nil, keyEquivalent: "")
            }
            try? await Task.sleep(for: .seconds(1))
            printMenus()
            model.speak(model.language == .uz ? .ru : .uz)
            try? await Task.sleep(for: .seconds(1))
            // SwiftUI rewords its own items only when the menu is about to open.
            for menu in NSApp.mainMenu?.items.compactMap(\.submenu) ?? [] {
                menu.delegate?.menuNeedsUpdate?(menu); menu.delegate?.menuWillOpen?(menu); menu.update()
            }
            try? await Task.sleep(for: .seconds(1))
            printMenus()
            if let first = NSApp.mainMenu?.items.first?.submenu, let i = first.items.firstIndex(where: { $0.keyEquivalent == "," }) {
                first.performActionForItem(at: i)
                try? await Task.sleep(for: .seconds(1))
                print("windows:", NSApp.windows.filter(\.isVisible).map(\.title)); fflush(stdout)
            }
        }
        let env = ProcessInfo.processInfo.environment
        guard let walk = env["CUBEAM_WALK"]?.split(separator: ":"), let section = walk.first.flatMap({ Section(rawValue: String($0)) }) else { return }
        if let look = env["CUBEAM_LOOK"] { NSApp.appearance = NSAppearance(named: look == "dark" ? .darkAqua : .aqua) }
        // Stays behind the person's own windows while pictures are taken.
        // In a copy with an id of its own nobody has put it on the screen yet: such a one cannot become main, and nothing on it moves.
        let window = NSApp.windows.first { $0.canBecomeMain } ?? NSApp.windows.first { $0.styleMask.contains(.titled) }
        window?.orderBack(nil)
        if let size = env["CUBEAM_SIZE"]?.split(separator: "x").compactMap({ Double($0) }), size.count == 2 { window?.setContentSize(NSSize(width: size[0], height: size[1])) }
        // A picture without anything lit up under the person's own pointer.
        if let window, window.frame.contains(NSEvent.mouseLocation) { window.setFrameOrigin(NSPoint(x: NSEvent.mouseLocation.x + 24, y: window.frame.minY)) }
        let step = walk.count > 1 ? walk[1] : "intro"
        try? await Task.sleep(for: .seconds(0.5))
        // Already there, it would only close the page of a new version.
        if model.current != section { model.current = section }
        if let keys = env["CUBEAM_KEYS"] { Task { await press(keys) } }
        // `CUBEAM_PANEL=1`: as if somebody came back to the window each second, after having used the panel. Says what the lists hold then.
        if env["CUBEAM_PANEL"] != nil {
            Task {
                var last = ""
                while true {
                    try? await Task.sleep(for: .seconds(1))
                    model.noticePanel()
                    let now = model.parts.map { "\($0.rawValue) \(Format.size(model[$0].items.reduce(0) { $0 + $1.size })), \(Format.size(model[$0].selected.reduce(0) { $0 + $1.size }))" }.joined(separator: "; ") + "; \(model.cubeStage)"
                    if now != last { print(now); fflush(stdout); last = now }
                }
            }
        }
        if section == .search {
            await driveSearch(model, step: String(step), sentence: env["CUBEAM_QUERY"] ?? "")
            return
        }
        if section == .assistant {
            await driveAssistant(model, step: String(step), env)
            return
        }
        if section == .map, step != "intro" {
            await driveMap(model, step: String(step), env)
            return
        }
        if section == .history, ["demo", "first", "day", "lit", "steady"].contains(step) {
            driveHistory(model, step: String(step))
            return
        }
        if section == .freezer, step != "intro" {
            await driveFreezer(model, step: String(step), env)
            return
        }
        guard step != "intro" else { return }
        // Reading a pretend Mac takes no time at all, so `:look` only looks as if.
        if step == "look" {
            model[section].progress = ScanProgress(path: model.workspace.home.path + "/Library/Caches/com.spotify.client", bytesFound: 3_400_000_000, itemsFound: 120)
            model[section].phase = .scanning
            return
        }
        model.scan(section)
        guard step != "scan" else { return }
        // `home:early` cleans while the rest is still being read, `home:half` stops there. With `CUBEAM_LAG`.
        if section == .home, step == "early" || step == "half" {
            while model.pendingSize == 0 { try? await Task.sleep(for: .milliseconds(50)) }
            try? await Task.sleep(for: .seconds(model.lag == nil ? 0.9 : 1.5))
            guard step == "early" else { return model.cancel(.home) }
            func tell(_ word: String) { print("\(word): waits for \(model.awaited.count) of \(model.parts.count), \(model.pending(.home).count) things, \(Format.size(model.pendingSize))"); fflush(stdout) }
            tell("press")
            let seen = Set(model.pending(.home).map(\.id))
            guard env["CUBEAM_SANDBOX"] != nil else { return }
            model.cleanUp(.home)
            while model[.home].phase != .done || model[.home].isErasing { try? await Task.sleep(for: .milliseconds(50)) }
            tell("cleaned")
            let o = model[.home].outcome, gone = Set(o.removed.map(\.item.id))
            print("removed \(o.removed.count), of them not seen at the press \(gone.subtracting(seen).count), failed \(o.failures.map { "\($0.item.name): \($0.reason)" })")
            try? await Task.sleep(for: .seconds(2))
            model.finish(.home)
            tell("closed")
            while !model.awaited.isEmpty { try? await Task.sleep(for: .milliseconds(50)) }
            tell("read")
            print("cleaned ones that came up again: \(model.parts.flatMap { model[$0].items }.count { gone.contains($0.id) })"); fflush(stdout)
            return
        }
        while model[section].phase == .scanning { try? await Task.sleep(for: .milliseconds(50)) }
        // The page of the large files has two lists.
        if section == .large, step != "alone" {
            model.scan(.copies)
            while model[.copies].phase == .scanning { try? await Task.sleep(for: .milliseconds(50)) }
        }
        if let times = env["CUBEAM_TIMES"].flatMap(Double.init), env["CUBEAM_SANDBOX"] != nil {
            grow(model, times)
            model.disk = DiskSpace(total: 994_000_000_000, free: 78_000_000_000)
        }
        if section == .copies, ["ticked", "swap", "clean"].contains(step) {
            let m = model[.copies]
            m.selection = Set(m.groups.flatMap(\.quick).map(\.id))
            // Another copy stays instead, and the one kept so far goes with the rest.
            if step == "swap", let set = m.groups.flatMap(\.sets).first(where: \.canSwap) { m.keep(set.extras[0], in: set) }
        }
        // Two ticked rows beside the piece of the section.
        if step == "two", env["CUBEAM_SANDBOX"] != nil { model[section].selection = Set(model[section].items.filter { $0.verdict != .blocked }.sorted { $0.size > $1.size }.prefix(2).map(\.id)) }
        // `apps:one` ticks one app with all it keeps, the way a press on its row does.
        // `apps:rows` opens its rows too, and `apps:away` removes it: what nobody ticked stays and is told.
        if ["one", "rows", "away"].contains(step), env["CUBEAM_SANDBOX"] != nil, let app = model[section].apps.first(where: { !$0.parts.isEmpty && !$0.isGone && $0.app.verdict != .blocked }) { model[section].toggle(app); if step == "rows" { model[section].unfold(app.id, true) } }
        openList(model, env)
        // `CUBEAM_HAND=1` pulls the cube, throws it and presses things meanwhile, with events of its own window only.
        // `CUBEAM_HAND=dawn` presses the version in the settings.
        // `CUBEAM_HAND=apps` points at the apps on the cube and presses them.
        // `CUBEAM_HAND=swipe` pushes the page away with two fingers, and scrolls in ways that are no swipe.
        // `CUBEAM_HAND=power` goes through what the window does, for a meter outside.
        // In a task of its own: that of the window ends when the window is closed.
        if let hand = env["CUBEAM_HAND"] {
            await Task {
                switch hand {
                case "dawn": await CubeDebug.tryDawn(model)
                case "swipe": await CubeDebug.trySwipe(model)
                case "apps": await CubeDebug.tryApps(model)
                case "power": await PowerDebug.run(model)
                case "steps": await PowerDebug.steps(model)
                default: await CubeDebug.tryHand(model)
                }
            }.value
        }
        guard ["clean", "away", "done", "ask", "erase", "halt", "emptied", "close", "closeall"].contains(step), env["CUBEAM_SANDBOX"] != nil else { return }
        if step == "closeall" { model[section].selection = Set(model[section].items.filter { $0.verdict != .blocked }.map(\.id)) }
        // Nothing is ticked by itself in these two.
        if step == "clean", section == .large || section == .apps { model[section].selection = Set(model[section].items.filter { $0.verdict != .blocked }.map(\.id)) }
        try? await Task.sleep(for: .seconds(1))
        if CubePart(section)?.opensAsList == false || section == .home { model.cleanUp(section) } else { model.clean(section) }
        // `:close` presses "Tayyor" and tells which page is there then. `:closeall` ticks everything first.
        if step.hasPrefix("close"), let part = CubePart(section) {
            while model[section].phase != .done { try? await Task.sleep(for: .milliseconds(50)) }
            try? await Task.sleep(for: .seconds(1))
            model.close(part)
            print("after \(section.rawValue):", model.current.rawValue, "left:", model[section].items.count); fflush(stdout)
            return
        }
        // `:ask` presses "Joyni böşatiş", and the question stays open.
        if step == "ask" {
            while model[section].phase != .done { try? await Task.sleep(for: .milliseconds(50)) }
            try? await Task.sleep(for: .seconds(1))
            if section == .freezer { model.inside.asks = true } else { model.trashSheet = section }
            return
        }
        // `:erase` presses "Savatdan ham öçiriş" twice, `:halt` stops it, `:emptied` empties the pretend Trash behind its back.
        guard ["erase", "halt", "emptied"].contains(step) else { return }
        let m = model[section]
        while m.phase != .done { try? await Task.sleep(for: .milliseconds(50)) }
        let there = m.outcome.trashed.compactMap(\.trashed)
        try? await Task.sleep(for: .seconds(2))
        if step == "emptied" {
            for url in there { try? FileManager.default.removeItem(at: url) }
            model.refresh()
        } else {
            model.eraseTrashed(section); model.eraseTrashed(section)
            print("erasing:", m.isErasing); fflush(stdout)
            // `:halt` presses "Töxtatiş" after two seconds.
            if step == "halt" { try? await Task.sleep(for: .seconds(2)); m.meter?.stop() }
            while m.isErasing { try? await Task.sleep(for: .milliseconds(20)) }
            await pretendSnapshots(model, env)
        }
        print("items:", there.count, "erased:", m.outcome.erased, "notice:", m.notice?.text ?? "-", "left:", there.filter { FileManager.default.fileExists(atPath: $0.path) }.count); fflush(stdout)
    }

    /// `CUBEAM_KEYS=down,down,space` presses keys in the window once the walk had time to end. `wait` waits a second more, for a sheet that comes up later.
    private static func press(_ keys: String) async {
        let codes: [String: (UInt16, Int)] = ["down": (125, NSDownArrowFunctionKey), "up": (126, NSUpArrowFunctionKey), "right": (124, NSRightArrowFunctionKey), "left": (123, NSLeftArrowFunctionKey), "space": (49, 32), "return": (36, 13), "escape": (53, 27)]
        try? await Task.sleep(for: .seconds(4))
        guard let window = NSApp.windows.first(where: { $0.canBecomeMain }) else { return }
        for word in keys.split(separator: ",") {
            if word == "wait" { try? await Task.sleep(for: .seconds(1)); continue }
            guard let (code, letter) = codes[String(word)], let text = UnicodeScalar(letter).map(String.init) else { continue }
            // A sheet has the keys while it is there.
            let window = window.attachedSheet ?? window
            for type in [NSEvent.EventType.keyDown, .keyUp] {
                let arrow = code > 100
                if let event = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: arrow ? [.function, .numericPad] : [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                                                context: nil, characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: code) { window.sendEvent(event) }
            }
            try? await Task.sleep(for: .milliseconds(120))
        }
    }

    /// `CUBEAM_FEEDBACK=open|typed|bare|long|send|shoot|journal` (`shoot` pictures the window and sends it along, `journal` sends the journal along) with `CUBEAM_FEEDBACK_URL` and `bot/pretend.mjs`, after `CUBEAM_WALK` has brought a section up. `CUBEAM_SAYS` is the text.
    static func driveFeedback(_ model: AppModel) async {
        let env = ProcessInfo.processInfo.environment, f = model.feedback
        guard let step = env["CUBEAM_FEEDBACK"] else { return }
        model.showFeedback()
        guard step != "open" else { return }
        f.text = env["CUBEAM_SAYS"] ?? "Disk orbitasida papkani bosdim, lekin içi oçilmadi. Ikkinçi marta bosganimda oçildi."
        if step == "bare" { f.hasFacts = false; f.kind = .idea }
        if step == "long" { f.text = String(repeating: f.text + " ", count: 30) }
        if step == "shoot" {
            try? await Task.sleep(for: .seconds(1))
            f.shoot()
            for _ in 0..<50 where f.pictures.isEmpty && f.pictureTrouble == nil { try? await Task.sleep(for: .milliseconds(100)) }
            print("shoot", f.pictures.map(\.jpeg.count), f.pictureTrouble as Any)
        }
        if step == "journal" { for _ in 0..<50 where f.journal == nil { try? await Task.sleep(for: .milliseconds(100)) }; f.hasJournal = true }
        if ["send", "shoot", "journal"].contains(step) { try? await Task.sleep(for: .seconds(1)); f.send() }
    }

    /// `freezer:results` finds old projects, `:ticked` ticks the oldest, `:freeze` stops in the middle of freezing, `:done` ends it, `:erased` erases the originals too,
    /// `:ice` goes back to the shelf, `:melt` stops in the middle of thawing, `:back` ends it, `:thaw` only thaws what an earlier run has frozen. All but the first need a sandbox.
    private static func driveFreezer(_ model: AppModel, step: String, _ env: [String: String]) async {
        let f = model.freezer, m = model[.freezer]
        func wait(_ limit: Double = 60, _ done: () -> Bool) async { let end = Date() + limit; while !done(), Date() < end { try? await Task.sleep(for: .milliseconds(30)) } }
        guard step != "open" else { return }
        // Thaws what an earlier run has frozen.
        if step == "thaw", env["CUBEAM_SANDBOX"] != nil, let first = f.frozen.first {
            model.thaw(first)
            await wait(5) { f.isBusy }
            await wait { !f.isBusy }
            print("thawed:", f.fates[first.id].map { "\($0)" } ?? "stopped"); fflush(stdout)
            return
        }
        model.scan(.freezer)
        guard step != "scan" else { return }
        await wait { m.phase != .scanning }
        if let times = env["CUBEAM_TIMES"].flatMap(Double.init), env["CUBEAM_SANDBOX"] != nil { grow(model, times) }
        defer { openList(model, env) }
        guard step != "results", env["CUBEAM_SANDBOX"] != nil else { return }
        f.selection = Set((f.projects ?? []).filter { $0.blocked == nil && $0.age == .halfYear }.map(\.id))
        guard step != "ticked" else { return }
        try? await Task.sleep(for: .seconds(1))
        model.freezePicked()
        guard step != "freeze" else { return }
        await wait { m.phase == .done }
        for r in m.outcome.removed { print("in the Trash:", r.trashed?.path ?? "-", "exists:", r.trashed.map { FileManager.default.fileExists(atPath: $0.path) } ?? false) }
        for r in m.outcome.failures { print("failed:", r.item.name, r.reason) }
        fflush(stdout)
        guard step != "done" else { return }
        try? await Task.sleep(for: .seconds(0.6))
        if step == "erased" {
            let there = m.outcome.trashed.compactMap(\.trashed)
            model.eraseOriginals()
            await wait { f.isErasing }
            await wait { !f.isErasing }
            print("erased:", m.outcome.erased, "left in the Trash:", there.filter { FileManager.default.fileExists(atPath: $0.path) }.map(\.path)); fflush(stdout)
            return
        }
        model.finish(.freezer)
        guard step != "ice" else { return }
        try? await Task.sleep(for: .seconds(3))
        if let first = f.frozen.first { model.thaw(first) }
    }

    static func demoMap() -> DiskMap { MapDemo.make() }
    /// What the sections would have found on the made-up disk.
    static func demoSpare(byHand: Bool = false) -> [(section: Section, items: [CleanItem])] {
        let home = "/Users/home/", chats = "/private/tmp/claude-501/claude-501-"
        let sure: [(Section, String, Double)] = [(.developer, home + "Library/Developer/Xcode/DerivedData", 24), (.junk, home + "Library/Caches/Google/Chrome", 2.2), (.agents, home + "Projects/dokon/worktrees", 34), (.developer, home + "Projects/dokon/node_modules", 2.1)]
        let left: [(Section, String, Double)] = [(.agents, chats + "2", 1.9), (.agents, chats + "3", 1.4), (.developer, home + "Library/Developer/CoreSimulator/Devices", 21)]
        func found(_ all: [(Section, String, Double)], _ verdict: Verdict) -> [(section: Section, items: [CleanItem])] {
            all.map { section, path, gb in (section, [CleanItem(url: URL(filePath: path), kind: .junk, name: path, group: "", size: Int64(gb * 1e9), verdict: verdict, preselected: verdict == .safe)]) }
        }
        return byHand ? found(sure + [(.agents, chats + "6", 0.5)], .safe) + found(left, .review) : found(sure, .safe)
    }
    /// Two seconds at 1120x740, one on the way, two at 980x660, one back.
    private static func pull() async {
        guard let window = NSApp.windows.first(where: { $0.styleMask.contains(.titled) && $0.contentView != nil }) else { return }
        for i in 0..<100_000 {
            let t = Double(i % 360) / 60, k = t < 2 ? 0 : t < 3 ? t - 2 : t < 5 ? 1 : 6 - t
            window.setContentSize(NSSize(width: 1120 - 140 * k, height: 740 - 80 * k))
            try? await Task.sleep(for: .milliseconds(16))
        }
    }
    /// `map:demo` shows a made-up disk, `map:file` the one that `CUBEAM_DISK=<file>` tells of, `map:results` reads the real or pretend one, `map:stop` stops on the way, `map:again` reads twice, the second time from the folder of `CUBEAM_OPEN`, and with `CUBEAM_HALT=1` stops on the way. `CUBEAM_PULL=1` pulls the window smaller and larger all the while. `CUBEAM_OPEN=Projects/dokon` walks into folders, and `+` into the cube of the small ones.
    /// `CUBEAM_SPARE=1` says on the made-up disk what can be freed, `CUBEAM_SPARE=show` opens that.
    private static func driveMap(_ model: AppModel, step: String, _ env: [String: String]) async {
        let told = step == "file" ? env["CUBEAM_DISK"].flatMap { MapDemo.read(URL(filePath: $0)) } : nil
        if step == "file", told == nil { return print("CUBEAM_DISK names no such file") }
        if let map = step == "demo" ? MapDemo.make() : told {
            model.map.show(map)
            model[.map].phase = .results
        } else {
            if env["CUBEAM_PULL"] != nil { Task { await pull() } }
            model.scan(.map)
            guard step != "scan" else { return }
            // Stopped after six seconds, and begun once more three seconds later.
            if step == "stop" { try? await Task.sleep(for: .seconds(6)); model.cancel(.map); try? await Task.sleep(for: .seconds(3)); model.scan(.map); return }
            while model[.map].phase == .scanning { try? await Task.sleep(for: .milliseconds(50)) }
            // Read anew with the map on the screen.
            if step == "again" {
                for name in (env["CUBEAM_OPEN"] ?? "").split(separator: "/") {
                    try? await Task.sleep(for: .seconds(1.6))
                    if let next = model.map.things.first(where: { MapText.name($0) == name }) { model.map.press(next) }
                }
                try? await Task.sleep(for: .seconds(4))
                model.scan(.map)
                if env["CUBEAM_HALT"] != nil { try? await Task.sleep(for: .seconds(6)); model.cancel(.map) }
                return
            }
        }
        if step == "demo" || env["CUBEAM_TIMES"] != nil { model.disk = DiskSpace(total: 994_000_000_000, free: 78_000_000_000) }
        if let free = told?.root.children.first(where: { $0.kind == .free })?.size { model.disk = DiskSpace(total: 994_000_000_000, free: free) }
        // What Finder counts on the real disk of this Mac does not belong to the one of the file.
        if told != nil { try? await Task.sleep(for: .seconds(1)); model.map.look(at: [], held: 0, finder: nil) }
        if let spare = env["CUBEAM_SPARE"] {
            try? await Task.sleep(for: .seconds(0.5))
            // The sections themselves hold it, so that it stays when somebody comes back to the page.
            if step == "demo" {
                for (section, found) in Dictionary(grouping: demoSpare(byHand: spare.hasPrefix("hand")), by: \.section) { model[section].show(found.flatMap(\.items)); model[section].phase = .results }
                model.countSpare()
            }
            // `hand` adds what waits for the person, `hand:show` opens it.
            if spare.hasSuffix("show") { try? await Task.sleep(for: .seconds(1)); model.map.showSpare(isByHand: spare.hasPrefix("hand")) }
        }
        for name in (env["CUBEAM_OPEN"] ?? "").split(separator: "/") {
            try? await Task.sleep(for: .seconds(1.4))
            if name == "+" { if let first = CubeCanvas.gathered { model.map.gather(from: first) }; continue }
            // `-` goes up again, `=` opens what can be freed, `.` only waits.
            if name == "-" { model.map.climb(); continue }
            if name == "=" { model.map.showSpare(); continue }
            if name == "." { continue }
            guard let next = model.map.things.first(where: { MapText.name($0) == name }) else { break }
            model.map.press(next)
        }
        openList(model, env)
        await pretendSnapshots(model, env)
        // `CUBEAM_HAND=map` walks through the folders with keys and with the mouse, with events of its own window only.
        if env["CUBEAM_HAND"] == "map" { await OrbitDebug.tryHand(model); return }
        // `CUBEAM_COST=1` tells how much of a processor core the page takes, and how many pictures it draws.
        if env["CUBEAM_COST"] != nil { await Task { await OrbitDebug.tellCost(model) }.value; return }
        // `CUBEAM_CRUMB=1` goes back to every step of the path in turn, from here each time, and tells where it led. Then the same from the history, and one step at a time.
        guard env["CUBEAM_CRUMB"] != nil else { return }
        let list = model.inside.list, path = model.map.path
        func place() -> String { "\(model.current.rawValue)/\(model.map.path.map(MapText.name).joined(separator: "/")) list: \(model.inside.list.map { "\($0)" } ?? "-")" }
        func again() { model.current = .map; model.map.go(to: path[0]); path.dropFirst().forEach(model.map.press); model.inside.show(list) }
        for (i, step) in model.crumbs(.part(.disk), list).enumerated() { again(); model.crumbs(.part(.disk), list)[i].go?(); print(step.title, "->", place()) }
        for (i, step) in model.crumbs(.history, nil).enumerated() { again(); model.current = .history; model.crumbs(.history, nil)[i].go?(); print("history:", step.title, "->", place()) }
        again(); model.current = .history
        for _ in 0..<7 where model.current != .home { model.goBack(); print("back ->", place()) }
        fflush(stdout)
    }

    /// `CUBEAM_SNAPSHOTS=3` gives the pretend disk three of macOS's own, `foreign` one of another program. `CUBEAM_HELD=8` lets them keep 8 GB of what was erased, `CUBEAM_FINDER=18` lets Finder count 18 GB more.
    private static func pretendSnapshots(_ model: AppModel, _ env: [String: String]) async {
        guard env["CUBEAM_SNAPSHOTS"] != nil else { return }
        // What the real disk says comes first.
        try? await Task.sleep(for: .seconds(1))
        let gb = 1_000_000_000.0, count = env["CUBEAM_SNAPSHOTS"].flatMap(Int.init), held = Int64((env["CUBEAM_HELD"].flatMap(Double.init) ?? 0) * gb)
        let all = (0..<(count ?? 1)).map { DiskSnapshot(name: (count == nil ? "uz.boşqa." : "com.apple.TimeMachine.") + "\($0)", made: .now.addingTimeInterval(-3600 * Double($0 + 1))) }
        model.map.look(at: all, held: held, finder: env["CUBEAM_FINDER"].flatMap(Double.init).flatMap { more in model.disk.map { $0.free + Int64(more * gb) } })
        for m in model.sections.values where m.outcome.erased && held > 0 {
            let before = model.disk?.free ?? 0
            m.outcome.held = [HeldRoom(bytes: held, by: all[0])]
            m.outcome.room = .init(before: before, after: before + max(0, m.outcome.cleared - held))
        }
    }

    /// `history:demo` shows a made-up month, `:first` the very first look, `:steady` a disk that does not fill,
    /// `:day` picks the biggest day and `:lit` puts the pointer on the biggest owner's row.
    private static func driveHistory(_ model: AppModel, step: String) {
        let gb = Int64(1_000_000_000), today = DiskHistory.day()
        let xcode = DiskOwner.program("Xcode"), docker = DiskOwner.program("Docker"), claude = DiskOwner.program("Claude"), figma = DiskOwner.program("Figma")
        let films = DiskOwner.place("~/Movies"), loads = DiskOwner.place("~/Downloads")
        let places: [DiskOwner: String] = [xcode: "~/Library/Developer/Xcode/DerivedData", docker: "~/Library/Containers/com.docker.docker", claude: "~/.claude/projects", figma: "~/Library/Application Support/Figma",
                                           films: "~/Movies/Sayohat 2026", loads: "~/Downloads", .worktrees: "~/Projects/dokon/.claude/worktrees", .photos: "~/Pictures/Photos Library.photoslibrary"]
        // Days back from today, in tenths of a GB; below zero is what went.
        let story: [(Int, [(DiskOwner, Int)])] = [
            (29, [(.system, 6)]), (28, [(docker, 12), (.small, 3)]), (26, [(.photos, 38), (docker, 9)]), (24, [(xcode, 21), (.photos, 10)]), (22, [(.worktrees, 52), (docker, 14), (.system, 6)]),
            (21, [(docker, 8)]), (20, [(films, 26), (.small, 4)]), (18, [(xcode, 69), (.worktrees, 16), (.system, 5)]), (16, [(.photos, 14)]), (15, [(loads, 31), (docker, 11)]),
            (13, [(docker, 22), (.worktrees, 12)]), (12, [(xcode, 11), (.worktrees, -56), (docker, -20)]), (10, [(films, 44), (.photos, 19), (docker, 8)]), (9, [(figma, 7)]), (8, [(docker, 10), (.worktrees, 6)]),
            (6, [(.photos, 24), (claude, 6)]), (5, [(films, -41), (.small, 4)]), (4, [(.worktrees, 33), (xcode, 18)]), (3, [(xcode, 142), (docker, 13), (.system, 7)]), (2, [(loads, 20), (.photos, 12), (xcode, -10)]),
            (1, [(films, 61), (.worktrees, 10), (.system, 5)]), (0, [(docker, 9), (.small, 2)])]
        let noon = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: .now)!
        let began = step == "first" ? 0 : 14, total = 494 * gb
        var sizes: [DiskOwner: Int64] = [:], free = 24 * gb, diary = DiskDiary(), levels = DiskHistory(), traces: [Arrival] = []
        for owner in places.keys { sizes[owner] = 30 * gb }
        let spent = story.reduce(Int64(0)) { $0 + $1.1.reduce(0) { $0 + Int64($1.1) * gb / 10 } }
        free += spent
        for back in (0...29).reversed() {
            let changes = story.first { $0.0 == back }?.1 ?? [], day = today - back, at = noon.addingTimeInterval(-Double(back) * 86_400)
            var arrivals: [Arrival] = []
            for (owner, tenths) in changes {
                let bytes = Int64(tenths) * gb / 10
                free -= bytes
                if ![.system, .small].contains(owner) { sizes[owner, default: 0] += bytes }
                if bytes > 0 { arrivals.append(Arrival(owner: owner, day: day, bytes: bytes, place: places[owner])) }
            }
            if step != "steady", step != "first" || back == 0 { levels.note(free, on: day) }
            if step == "steady" { levels.note(200 * gb, on: day) }
            if back >= began { traces += arrivals }
            guard back <= began else { continue }
            var roots = Dictionary(uniqueKeysWithValues: sizes.map { ("~/" + $0.key.word, DiskReading.Root(owner: $0.key, size: $0.value)) })
            roots["~/crumbs"] = .init(owner: .small, size: gb)
            diary.note(DiskReading(at: at, total: total, free: free, roots: roots), arrivals: back == began ? traces : arrivals, levels: levels)
        }
        model.disk = DiskSpace(total: total, free: free)
        model.history.show(diary, levels: levels, total: total)
        model[.history].phase = .results
        if step == "day" { model.history.picked = today - 3 }
        if step == "lit" { model.history.lit = xcode }
    }

    /// `search:typed` only types, `search:results` also reads, `search:ticked` ticks every hit, `search:done` cleans them.
    private static func driveSearch(_ model: AppModel, step: String, sentence: String) async {
        guard step != "intro" else { return }
        try? await Task.sleep(for: .seconds(0.6))
        if step == "keys" { await typeKeys(model, sentence); return }
        model.ask(sentence)
        guard step != "typed" else { return }
        model.readForSearch()
        guard step != "scan" else { return }
        while model.isReading { try? await Task.sleep(for: .milliseconds(50)) }
        try? await Task.sleep(for: .seconds(0.4))
        guard step != "results" else { return }
        let found = model[.search]
        let ids = Set(found.items.map(\.id))
        found.selection = Set(found.items.filter { $0.verdict != .blocked && $0.parentID.map(ids.contains) != true }.map(\.id))
        guard step == "done", ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] != nil else { return }
        try? await Task.sleep(for: .seconds(1))
        model.clean(.search)
        await after(model, .search)
    }
    /// `CUBEAM_THEN=asks|erase|back` presses on once the things lie in the Trash.
    private static func after(_ model: AppModel, _ section: Section) async {
        guard let then = ProcessInfo.processInfo.environment["CUBEAM_THEN"] else { return }
        while model[section].phase != .done { try? await Task.sleep(for: .milliseconds(50)) }
        try? await Task.sleep(for: .seconds(1))
        if then == "back" { model.putBack(section) } else { model.trashSheet = section }
        if then == "erase" { try? await Task.sleep(for: .seconds(1)); model.eraseFromSheet(section, Set(model.inTrash(section).map(\.item.id))) }
    }

    /// `assistant:connect`, `:ask`, `:typed`, `:review`, `:send`, `:plan`, `:picked`, `:done`, `:keys`, with `scripts/pretend-ai.py` answering.
    private static func driveAssistant(_ model: AppModel, step: String, _ env: [String: String]) async {
        let a = model.assistant, section = model[.assistant]
        func wait(_ stage: AssistantModel.Stage) async { for _ in 0..<600 where a.stage != stage { try? await Task.sleep(for: .milliseconds(50)) } }
        if env["CUBEAM_DIARY"] != nil { driveHistory(model, step: "demo") }
        if step == "connect" { a.addKey(); a.pasted = env["CUBEAM_PASTE"] ?? ""; if env["CUBEAM_PRESS"] != nil { a.connect() }; return }
        guard step != "ask" else { return }
        if let times = env["CUBEAM_TIMES"].flatMap(Double.init), env["CUBEAM_SANDBOX"] != nil {
            await model.readRest(for: .assistant)
            section.phase = .intro
            grow(model, times)
            model.disk = DiskSpace(total: 494_000_000_000, free: 21_400_000_000)
        }
        if step == "keys" { await typeQuestion(model); return }
        let question = (env["CUBEAM_QUERY"] ?? "Videoga 50 GB joy kerak").replacing("_", with: " ")
        a.question = question
        guard step != "typed" else { return }
        a.start()
        // Cubeam may know it itself. `CUBEAM_AI_ASK=1` asks the AI all the same.
        for _ in 0..<600 where ![.review, .plan].contains(a.stage) { try? await Task.sleep(for: .milliseconds(50)) }
        if a.stage == .plan, env["CUBEAM_AI_ASK"] != nil { try? await Task.sleep(for: .seconds(0.5)); a.askAI(); await wait(.review) }
        guard step != "review" else { return }
        if a.stage == .review {
            try? await Task.sleep(for: .seconds(env["CUBEAM_SLOWLY"] == nil ? 0.5 : 2.5))
            a.send()
            guard step != "send" else { return }
            await wait(.plan)
        }
        // `CUBEAM_THEN` goes on with the conversation.
        if let then = env["CUBEAM_THEN"]?.replacing("_", with: " ") {
            try? await Task.sleep(for: .seconds(1))
            a.start(then)
            for _ in 0..<1200 where ![.review, .plan].contains(a.stage) { try? await Task.sleep(for: .milliseconds(50)) }
            if a.stage == .review { a.send(); await wait(.plan) }
        }
        guard step != "plan" else { return }
        try? await Task.sleep(for: .seconds(1.6))
        // One by one, the way a hand would do it.
        for i in section.items where i.verdict == .review && !section.selection.contains(i.id) && i.parentID == nil {
            if case .trace = i.kind { continue }
            if let app = section.apps.first(where: { $0.app.id == i.id }) { section.toggle(app) } else { section.toggle(i) }
            try? await Task.sleep(for: .seconds(0.9))
        }
        for case .quit(let all) in a.plan?.steps.map(\.kind) ?? [] where env["CUBEAM_VITALS"] != nil { all.forEach(a.quit) }
        guard step == "done", env["CUBEAM_SANDBOX"] != nil else { return }
        try? await Task.sleep(for: .seconds(1))
        if a.plan?.isForGood == true {
            let sizes = Dictionary(section.selected.map { ($0.id, $0.size) }, uniquingKeysWith: { a, _ in a })
            model.makeRoom(.assistant)
            while section.phase != .done || section.isErasing { try? await Task.sleep(for: .milliseconds(50)) }
            let left = Set(section.outcome.trashed.map(\.item.id)), cleared = section.outcome.removed.reduce(Int64(0)) { left.contains($1.item.id) ? $0 : $0 + (sizes[$1.item.id] ?? $1.item.size) }
            // Pretended sizes free nothing, so the room is pretended with them. `CUBEAM_ROOM=0` shows macOS not counting it yet.
            if env["CUBEAM_TIMES"] != nil, env["CUBEAM_ROOM"] != "0" { section.outcome.room = .init(before: 21_400_000_000, after: 21_400_000_000 + cleared) }
            return
        }
        model.clean(.assistant)
        await after(model, .assistant)
    }

    /// Sends real key events to this app's own window: ⌘F from another section, the sentence, Return, then Escape.
    private static func typeKeys(_ model: AppModel, _ sentence: String) async {
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.canBecomeKey }) else { return }
        func key(_ s: String, code: UInt16 = 0, _ flags: NSEvent.ModifierFlags = []) -> NSEvent {
            NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: window.windowNumber, context: nil,
                             characters: s, charactersIgnoringModifiers: s, isARepeat: false, keyCode: code)!
        }
        func say(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }
        model.current = .junk
        try? await Task.sleep(for: .seconds(1))
        say("cmd-f handled: \(NSApp.mainMenu?.performKeyEquivalent(with: key("f", code: 3, .command)) ?? false)")
        try? await Task.sleep(for: .seconds(1))
        say("section: \(model.current.rawValue), keyboard: \(window.firstResponder.map { String(describing: type(of: $0)) } ?? "none")")
        for c in sentence { window.sendEvent(key(String(c))); try? await Task.sleep(for: .milliseconds(30)) }
        try? await Task.sleep(for: .seconds(0.8))
        say("typed: \(model.search.text), parts: \(model.search.parts.map(\.label)), keyboard kept: \(window.firstResponder is NSText)")
        window.sendEvent(key("\r", code: 36))
        try? await Task.sleep(for: .seconds(0.2))
        say("return starts reading: \(model.isReading)")
        while model.isReading { try? await Task.sleep(for: .milliseconds(50)) }
        try? await Task.sleep(for: .seconds(0.5))
        say("found: \(model.search.count), ticked: \(model[.search].selection.count)")
        window.sendEvent(key("\u{1b}", code: 53))
        try? await Task.sleep(for: .seconds(0.5))
        say("after escape: '\(model.search.text)', phase \(model[.search].phase)")
    }

    /// The same for the assistant: ⌘K, a question, Return, Escape, and the question is still there.
    private static func typeQuestion(_ model: AppModel) async {
        guard let window = NSApp.windows.first(where: { $0.isVisible && $0.canBecomeKey }) else { return }
        func key(_ s: String, code: UInt16 = 0, _ flags: NSEvent.ModifierFlags = []) -> NSEvent {
            NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: window.windowNumber, context: nil,
                             characters: s, charactersIgnoringModifiers: s, isARepeat: false, keyCode: code)!
        }
        func press(_ e: NSEvent) { if !window.performKeyEquivalent(with: e) { window.sendEvent(e) } }
        func say(_ s: String) { FileHandle.standardError.write(Data((s + "\n").utf8)) }
        let a = model.assistant
        model.current = .junk
        try? await Task.sleep(for: .seconds(1))
        say("cmd-k handled: \(NSApp.mainMenu?.performKeyEquivalent(with: key("k", code: 40, .command)) ?? false)")
        try? await Task.sleep(for: .seconds(1))
        say("section: \(model.current.rawValue), keyboard: \(window.firstResponder.map { String(describing: type(of: $0)) } ?? "none")")
        for c in "Docker nima?" { window.sendEvent(key(String(c))); try? await Task.sleep(for: .milliseconds(30)) }
        say("typed: \(a.question), stage \(a.stage), keyboard kept: \(window.firstResponder is NSText)")
        press(key("\r", code: 36))
        for _ in 0..<200 where a.stage != .review { try? await Task.sleep(for: .milliseconds(50)) }
        try? await Task.sleep(for: .seconds(0.6))
        say("after return: \(a.stage), asked: \(a.asked)")
        press(key("\u{1b}", code: 53))
        try? await Task.sleep(for: .seconds(0.6))
        say("after escape: \(a.stage), question kept: \(a.question)")
        a.start()
        for _ in 0..<200 where a.stage != .review { try? await Task.sleep(for: .milliseconds(50)) }
        try? await Task.sleep(for: .seconds(0.6))
        press(key("\r", code: 36))
        try? await Task.sleep(for: .seconds(0.6))
        say("return sends: \(a.stage)")
        press(key("\u{1b}", code: 53))
        try? await Task.sleep(for: .seconds(0.6))
        say("escape hangs up: \(a.stage), question kept: \(a.question)")
    }

    /// A believable disk with nobody's real folders on it.
    private enum MapDemo {
        private indirect enum Item { case dir(String, [Item]), file(String, Double), many(String, Double, Int) }
        /// The free room is the one `driveMap` puts in the heading, so that the cubes and it add up to the middle one: 539 and 78 are 617.
        static func make() -> DiskMap {
            var next = 0
            func build(_ item: Item, in folder: String, kind: DiskNode.Kind = .folder) -> DiskNode {
                next += 1
                let id = next
                switch item {
                case .file(let name, let gb): return DiskNode(id: id, kind: .file, name: name, path: folder + "/" + name, size: Int64(gb * 1e9), count: 1)
                case .many(let name, let gb, let count):
                    // A folder of ever smaller things, like most real ones.
                    let path = folder + "/" + name, sizes = (0..<count).map { pow(0.72, Double($0)) }, sum = sizes.reduce(0, +)
                    let kids = sizes.enumerated().map { build(.file("\(name.lowercased())-\($0 + 1)", $1 / sum * gb), in: path) }
                    return DiskNode(id: id, kind: kind, name: name, path: path, size: kids.reduce(0) { $0 + $1.size }, count: count * 211, children: kids)
                case .dir(let name, let items):
                    let path = folder + "/" + name, kids = items.map { build($0, in: path) }.sorted { $0.size > $1.size }
                    return DiskNode(id: id, kind: kind, name: name, path: path, size: kids.reduce(0) { $0 + $1.size }, count: kids.reduce(0) { $0 + $1.count }, children: kids)
                }
            }
            let home = build(.dir("home", [
                .dir("Library", [
                    .dir("Developer", [.dir("Xcode", [.many("DerivedData", 24, 9), .many("Archives", 3.1, 4), .many("iOS DeviceSupport", 5.2, 2)]), .dir("CoreSimulator", [.many("Devices", 21, 6)])]),
                    .dir("Android", [.dir("sdk", [
                        .dir("ndk", [.many("28.2.13676358", 2.9, 3), .many("27.1.12297006", 2.8, 3), .many("26.3.11579264", 2.5, 3)]),
                        .dir("system-images", [.dir("android-36", [.dir("google_apis_playstore", [.many("arm64-v8a", 7.1, 3)])]), .dir("android-34", [.dir("google_apis", [.many("arm64-v8a", 6.3, 3)])])]),
                        .dir("platforms", [.many("android-36", 0.62, 4), .many("android-34", 0.41, 4)]), .many("emulator", 1.3, 5), .dir("build-tools", [.many("36.0.0", 0.35, 4)]), .dir("cmake", [.many("3.22.1", 0.2, 3)])])]),
                    .dir("Containers", [.dir("com.docker.docker", [.dir("Data", [.file("Docker.raw", 31.4)])]), .many("uz.pochta.mac", 4.2, 5)]),
                    .dir("Group Containers", [.many("6N38VWS5BX.ru.keepcoder.Telegram", 9.7, 6)]),
                    .dir("Application Support", [.dir("Google", [.many("Chrome", 8.8, 9)]), .many("Code", 3.7, 9), .many("Rasm muharriri", 2.6, 9)]),
                    .dir("Caches", [.many("ru.keepcoder.Telegram", 0.6, 4), .dir("Google", [.many("Chrome", 2.2, 4)]), .many("uz.pochta.mac", 1.1, 4)]), .many("Mail", 6, 5)]),
                .dir(".android", [.dir("avd", [.many("Pixel_9.avd", 8.6, 4)])]),
                .dir("Projects", [
                    .dir("dokon", [.many("worktrees", 34, 12), .many("node_modules", 2.1, 20), .many("media", 3.4, 7)]),
                    .many("bozor", 22, 10), .many("taqvim", 11, 8), .many("oyin", 8.5, 9), .many("sayt", 3.1, 9)]),
                .dir("Movies", [.many("Sayohat 2025", 41, 8), .many("Töy", 27, 5), .file("ekran-yozuvi.mov", 9.4)]),
                .dir("Pictures", [.file("Photos Library.photoslibrary", 46), .many("Skanerlar", 3, 7)]),
                .many("Downloads", 29, 18), .many("Documents", 12.5, 15), .many("Music", 5.5, 9), .many("Desktop", 2.2, 9),
            ]), in: "/Users", kind: .home)
            let apps = build(.many("Applications", 48, 24), in: ""), library = build(.many("Library", 14, 8), in: "")
            // What macOS keeps apart from the folders above.
            func part(_ kind: DiskNode.Kind, _ gb: Int64) -> DiskNode { next += 1; return DiskNode(id: next, kind: kind, size: gb * 1_000_000_000) }
            let parts = [part(.macOS, 31), build(.dir("tmp", [.many("claude-501", 8.2, 6), .many("sinov", 1.4, 4)]), in: "/private"), build(.dir("folders", [.dir("ab", [.dir("cd", [.dir("C", [.many("ru.keepcoder.Telegram", 1.9, 4), .many("com.apple.Safari", 0.8, 4)])])])]), in: "/private/var"),
                         build(.many("com_apple_MobileAsset_iOSSimulatorRuntime", 8.4, 1), in: "/System/Library/AssetsV2"), part(.swap, 4), part(.guarded, 5)].sorted { $0.size > $1.size }
            let system = DiskNode(id: 900_001, kind: .system, size: parts.reduce(0) { $0 + $1.size }, children: parts), free = DiskNode(id: 900_002, kind: .free, size: 78_000_000_000)
            let top = [home, apps, library, system, free]
            return DiskMap(root: DiskNode(id: 0, kind: .disk, size: top.reduce(0) { $0 + $1.size }, count: home.count, children: top), closed: 0, names: DiskNames(home: "/Users/home", installed: ["com.docker.docker": "Docker", "com.google.android.studio": "Android Studio", "ru.keepcoder.Telegram": "Telegram"], places: ["ru.keepcoder.Telegram": "/Applications/Telegram.app"]))
        }

        /// A disk out of a file with `gigabytes<tab>path` in its lines, so that a real one can be seen without reading it. `system`, `shared` and `free` have no path.
        /// Such a file never goes into the repository: its names are somebody's own.
        static func read(_ file: URL) -> DiskMap? {
            final class Folder { var size: Int64 = 0, kids: [(name: String, folder: Folder)] = [] }
            guard let text = try? String(contentsOf: file, encoding: .utf8) else { return nil }
            let root = Folder()
            var next = 0, top: [DiskNode] = [], home = ""
            func number() -> Int { next += 1; return next }
            for line in text.split(separator: "\n") {
                let words = line.split(separator: "\t").map(String.init)
                guard words.count == 2, let gb = Double(words[0]) else { continue }
                let size = Int64(gb * 1e9)
                if let kind = (["system": .system, "shared": .shared, "free": .free] as [String: DiskNode.Kind])[words[1]] { top.append(DiskNode(id: number(), kind: kind, size: size)); continue }
                var at = root
                for name in words[1].split(separator: "/").map(String.init) {
                    if let had = at.kids.first(where: { $0.name == name }) { at = had.folder } else { let new = Folder(); at.kids.append((name, new)); at = new }
                }
                at.size = size
            }
            func build(_ f: Folder, _ name: String, _ path: String, _ kind: DiskNode.Kind = .folder) -> DiskNode {
                var kids = f.kids.map { build($0.folder, $0.name, path + "/" + $0.name) }
                let rest = f.size - kids.reduce(0) { $0 + $1.size }
                if !kids.isEmpty, rest > 1_000_000 { kids.append(DiskNode(id: number(), kind: .small, size: rest, count: 0)) }
                return DiskNode(id: number(), kind: kind, name: name, path: path, size: max(f.size, kids.reduce(0) { $0 + $1.size }), count: 100, children: kids.sorted { $0.size > $1.size })
            }
            for (name, folder) in root.kids {
                if name == "Users", let own = folder.kids.first { home = "/Users/" + own.name; top.append(build(own.folder, own.name, home, .home)) } else { top.append(build(folder, name, "/" + name)) }
            }
            return DiskMap(root: DiskNode(id: 0, kind: .disk, size: top.reduce(0) { $0 + $1.size }, count: 100, children: top), closed: 0, names: DiskNames(home: home, installed: [:]))
        }
    }
}
#endif
