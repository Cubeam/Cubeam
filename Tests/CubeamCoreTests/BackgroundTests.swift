import Foundation
import Synchronization
import Testing
@testable import CubeamCore

/// What macOS starts by itself and what was left open. Every file and every process here is made up; macOS hears of none.
@Suite struct BackgroundTests {
    // MARK: Names

    @Test func scriptsAreCalledWhatTheirOwnerCallsThem() {
        func name(_ words: String...) -> String? { LaunchWords(words).name }
        #expect(name("/bin/bash", "/a/pull.sh") == "pull.sh")
        #expect(name("/bin/bash", "-l", "/a/preview.sh", "sync") == "preview.sh sync")
        #expect(name("/usr/bin/env", "FOO=1", "bash", "/a/b.sh") == "b.sh")
        #expect(name("/opt/homebrew/bin/php", "artisan", "outbox:relay", "--tries=3") == "artisan outbox:relay")
        #expect(name("/opt/homebrew/bin/node", "/a/node_modules/.bin/ng", "serve") == "ng serve")
        #expect(name("/usr/bin/python3.12", "-m", "http.server", "8000") == "http.server")
        #expect(name("/opt/homebrew/bin/npm", "run", "dev") == "npm run dev")
        #expect(name("/opt/homebrew/bin/php", "-S", "127.0.0.1:8000", "-t", "public") == "PHP")
        #expect(name("/opt/homebrew/opt/mysql/bin/mysqld_safe", "--datadir=/a") == "MySQL")
        #expect(name("/bin/sh", "/opt/homebrew/opt/mysql/bin/mysqld_safe", "--datadir=/a") == "MySQL")
        // Written out in the command, it has no name, and the command may hold anything.
        #expect(name("/bin/zsh", "-lc", "cd ~/a && ./b.sh") == nil)
        #expect(name() == nil)
    }
    /// Passwords are given as words too.
    @Test func secretsAreNeverShown() {
        #expect(LaunchWords(["/bin/bash", "/a/send.sh", "hunter2Secret"]).name == "send.sh")
        #expect(LaunchWords(["/bin/bash", "/a/send.sh", "--token", "abc"]).name == "send.sh")
        #expect(LaunchWords(["/bin/bash", "/a/send.sh", "https://a:b@c"]).name == "send.sh")
        #expect(!LaunchWords.isHarmless("abcdefghijklmnopqrstuvwxyz"))
    }
    @Test func whatIsStartedIsTheScriptAndNotItsShell() {
        #expect(LaunchWords(["/bin/bash", "/a/pull.sh"]).thing == "/a/pull.sh")
        #expect(LaunchWords(["/bin/bash", "-c", "/a/pull.sh"]).thing == nil)
        #expect(LaunchWords(["python3", "-m", "a.b"]).thing == nil)
        #expect(LaunchWords(["/opt/homebrew/bin/colima", "start"]).thing == "/opt/homebrew/bin/colima")
        #expect(!LaunchWords(["/opt/homebrew/bin/colima", "start"]).isInterpreted && LaunchWords(["/bin/bash", "/a/pull.sh"]).isInterpreted)
    }

    // MARK: Launch files

    @Test func whenItStarts() throws {
        let s = try Sandbox()
        func rhythm(_ d: [String: Any]) throws -> Rhythm { try #require(LaunchFile(try s.launch("uz.namuna.vaqt", d.merging(["ProgramArguments": ["/a.sh"]]) { a, _ in a }))).rhythm }
        func at(_ d: [String: Int]...) throws -> Rhythm { try rhythm(["StartCalendarInterval": d.count == 1 ? d[0] as Any : d as Any]) }
        #expect(try rhythm(["StartInterval": 3600]) == .every(3600))
        #expect(try rhythm(["KeepAlive": true]) == .always && rhythm(["KeepAlive": ["SuccessfulExit": false]]) == .always)
        #expect(try rhythm(["KeepAlive": false, "RunAtLoad": true]) == .login && rhythm(["WatchPaths": ["/a"]]) == .onDemand)
        #expect(try at(["Hour": 9, "Minute": 30]) == .daily && at(["Weekday": 1, "Hour": 9]) == .weekly && at(["Day": 1, "Hour": 9]) == .monthly)
        // A minute without an hour is that minute of every hour.
        #expect(try at(["Minute": 0]) == .every(3600) && at(["Minute": 0], ["Minute": 30]) == .every(1800))
        #expect(try at(["Hour": 0], ["Hour": 6], ["Hour": 12], ["Hour": 18]) == .every(21_600))
        #expect(try at(["Hour": 9], ["Hour": 18]) == .planned && at(["Month": 1, "Day": 1]) == .planned)
    }
    @Test func filesThatStartNothingAreNone() throws {
        let s = try Sandbox()
        #expect(try LaunchFile(s.launch("uz.namuna.boş", [:])) == nil)
        #expect(try LaunchFile(s.file("Library/LaunchAgents/uz.namuna.buzuq.plist")) == nil)
        let real = try s.launch("uz.namuna.a", ["Program": "/a.sh"]), link = real.deletingLastPathComponent().appending(path: "uz.namuna.b.plist")
        try s.fm.createSymbolicLink(at: link, withDestinationURL: real)
        #expect(LaunchFile(link) == nil)
        #expect(LaunchFile.all(in: s.workspace).map(\.label) == ["uz.namuna.a"])
    }
    @Test func whatBelongsToAnAppIsNobodysScript() throws {
        let s = try Sandbox()
        func isForeign(_ label: String, _ words: [String], _ more: [String: Any] = [:]) throws -> Bool { try #require(LaunchFile(try s.launch(label, more.merging(["ProgramArguments": words]) { a, _ in a }))).isForeign }
        #expect(try isForeign("com.apple.x", ["/a.sh"]) && isForeign("uz.cubeam.app.x", ["/a.sh"]) && isForeign("uz.chinni.app.x", ["/a.sh"]))
        #expect(try isForeign("uz.namuna.a", ["/Applications/Namuna.app/Contents/MacOS/a"]) && isForeign("uz.namuna.a", ["/bin/bash", "/Users/a/Namuna.app/Contents/a.sh"]))
        #expect(try isForeign("uz.namuna.a", ["/usr/bin/open", "-a", "Namuna"]) && isForeign("uz.namuna.a", ["/a.sh"], ["AssociatedBundleIdentifiers": "uz.namuna"]))
        #expect(try !isForeign("uz.namuna.a", ["/bin/bash", "/Users/a/pull.sh"]) && !isForeign("homebrew.mxcl.mysql", ["/opt/homebrew/bin/mysqld_safe"]))
    }

    // MARK: Lost scripts

    @Test func missingIsSaidOnlyWhenItIsProven() throws {
        let s = try Sandbox(), home = Workspace.real(s.workspace.home).path
        var finder = LostFinder(home: home)
        finder.volumes = home + "/Diskler"
        for d in ["skriptlar", "Diskler", "Desktop", "loyiha", "yopiq", "Library/Mobile Documents"] { try s.fm.createDirectory(atPath: home + "/" + d, withIntermediateDirectories: true) }
        try s.file("skriptlar/bor.sh")
        #expect(finder.look(home + "/skriptlar/bor.sh") == .here && finder.look(home + "/loyiha/../skriptlar/./bor.sh") == .here)
        guard case .missing(let since) = finder.look(home + "/skriptlar/yoq.sh") else { Issue.record("not missing"); return }
        #expect(abs(since.timeIntervalSinceNow) < 60)
        guard case .missing = finder.look(home + "/yoq/ichida/a.sh") else { Issue.record("not missing with its folder"); return }
        // A disk that is not connected takes nothing away from anybody.
        #expect(finder.look(home + "/Diskler/Zaxira/a.sh") == .away(disk: "Zaxira"))
        try s.fm.createSymbolicLink(atPath: home + "/yol", withDestinationPath: home + "/Diskler/Zaxira/a")
        #expect(finder.look(home + "/yol/a.sh") == .away(disk: "Zaxira"))
        try s.fm.createSymbolicLink(atPath: home + "/aylana", withDestinationPath: "aylana")
        #expect(finder.look(home + "/aylana/a.sh") == .unknown)
        // Made anew by a tool, looked after by a cloud, or in a folder macOS asks about.
        for path in ["loyiha/node_modules/.bin/ng", "loyiha/build/a", "Library/Mobile Documents/a.sh", "Desktop/a.sh"] { #expect(finder.look(home + "/" + path) == .unknown, "\(path)") }
        #expect(finder.look("a.sh") == .unknown && finder.look("/opt/homebrew/bin/yoq-bunday") == .unknown)
        try s.fm.setAttributes([.posixPermissions: 0], ofItemAtPath: home + "/yopiq")
        defer { try? s.fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: home + "/yopiq") }
        #expect(finder.look(home + "/yopiq/a.sh") == .unknown)
    }

    // MARK: The list

    private func look(_ s: Sandbox, jobs: [String: Launchd.Job] = [:], off: Set<String> = [], failures: FailureWatch = FailureWatch(), missed: [String: Date] = [:], vendor: Set<String> = []) -> Background {
        Background.launchers(LaunchFile.all(in: s.workspace), jobs: jobs, off: off, failures: failures, missed: missed, finder: LostFinder(home: s.workspace.home.path), isOfVendor: vendor.contains, now: .now)
    }
    private func bash(_ s: Sandbox, _ path: String, _ word: String? = nil) -> [String: Any] {
        ["ProgramArguments": ["/bin/bash", s.workspace.home.path + "/" + path] + (word.map { [$0] } ?? []), "KeepAlive": true]
    }

    @Test func aScriptIsLostOnlyAfterThreeDays() throws {
        let s = try Sandbox(), url = try s.launch("uz.namuna.zaxira", bash(s, "skriptlar/zaxira.sh"))
        try s.fm.createDirectory(at: s.workspace.home.appending(path: "skriptlar"), withIntermediateDirectories: true)
        let first = look(s)
        #expect(first.lost.isEmpty && first.own.count == 1 && first.missed.keys.contains(url.path))
        let later = look(s, missed: [url.path: .now.addingTimeInterval(-LostFinder.patience - 60)])
        #expect(later.lost.map(\.name) == ["zaxira.sh"] && later.own.isEmpty && later.lost[0].item.verdict == .safe)
        // It runs, so whatever became of the file, it is of use.
        #expect(look(s, jobs: ["uz.namuna.zaxira": .init(pid: 5, status: 0)], missed: later.missed).lost.isEmpty)
        // It has come back, and the days begin anew.
        try s.file("skriptlar/zaxira.sh")
        #expect(look(s, missed: later.missed).missed.isEmpty)
    }
    @Test func aMissingShellDoesNotMakeAScriptLost() throws {
        let s = try Sandbox()
        let script = try s.file("skriptlar/a.sh")
        let url = try s.launch("uz.namuna.a", ["ProgramArguments": [s.workspace.home.path + "/yoq/bin/bash", script.path]])
        #expect(look(s, missed: [url.path: .distantPast]).lost.isEmpty)
    }
    @Test func whatIsNotOnesOwnIsNotShown() throws {
        let s = try Sandbox(), agent = s.workspace.home.path + "/Library/Application Support/Firma/agent"
        try s.launch("com.firma.agent", ["ProgramArguments": [agent], "KeepAlive": true])
        try s.launch("uz.namuna.off", bash(s, "a.sh")); try s.launch("uz.namuna.disabled", bash(s, "a.sh").merging(["Disabled": true]) { a, _ in a })
        try s.launch("com.apple.a", bash(s, "a.sh")); try s.file("a.sh")
        #expect(look(s, off: ["uz.namuna.off"], vendor: [agent]).isEmpty)
        #expect(look(s, off: ["uz.namuna.off"]).own.count == 1)
    }
    @Test func oneProjectIsOneRow() throws {
        let s = try Sandbox()
        try s.file("Projects/dokon/.git/HEAD"); try s.file("Projects/dokon/artisan"); try s.file("skriptlar/a.sh"); try s.file("skriptlar/b.sh")
        for name in ["horizon", "relay", "front"] { try s.launch("uz.namuna.dokon.\(name)", ["ProgramArguments": ["/opt/homebrew/bin/php", "artisan", name], "WorkingDirectory": s.workspace.home.path + "/Projects/dokon", "KeepAlive": true]) }
        // Alike by name, and only the folder of all scripts in common: these are two things.
        try s.launch("uz.namuna.a", bash(s, "skriptlar/a.sh")); try s.launch("uz.namuna.b", bash(s, "skriptlar/b.sh"))
        let b = look(s, jobs: ["uz.namuna.dokon.relay": .init(pid: 7, status: 0)])
        #expect(b.own.count == 3)
        guard case .many(let g) = b.own.first else { Issue.record("no group"); return }
        #expect(g.name == "dokon" && g.running == 1 && g.members.map(\.name) == ["artisan relay", "artisan front", "artisan horizon"] && g.members.allSatisfy { $0.place == "dokon" })
        // One that is left alone has no need of a group.
        let left = b.without(Set(g.members.dropFirst().map(\.id)))
        #expect(left.own.count == 3 && left.own.contains { if case .one(let l) = $0 { l.name == "artisan relay" } else { false } })
    }

    /// A copy with a name of its own is known by that, and one that Claude has made by its project.
    @Test func aCopyIsCalledByItsOwnName() throws {
        func name(_ copy: String) throws -> String? {
            let s = try Sandbox(), home = s.workspace.home.path
            try s.file("Projects/dokon/.git/worktrees/x/HEAD")
            for part in ["api", "web"] {
                try s.file("\(copy)/\(part)/a.sh")
                try s.launch("uz.namuna.sinov.\(part)", bash(s, "\(copy)/\(part)/a.sh"))
            }
            try Data("gitdir: \(home)/Projects/dokon/.git/worktrees/x\n".utf8).write(to: s.workspace.home.appending(path: copy + "/.git"))
            guard case .many(let g) = look(s).own.first else { return nil }
            return g.name
        }
        #expect(try name("Projects/dokon sinovi") == "dokon sinovi")
        #expect(try name("Projects/dokon/.claude/worktrees/quvnoq-kub") == "dokon")
    }

    @Test func oneFailureIsNoFailure() {
        var w = FailureWatch()
        let t = Date(timeIntervalSince1970: 1_000_000)
        func see(_ status: Int, pid: pid_t? = nil, after seconds: Double) { w.look(["uz.namuna.a": .init(pid: pid, status: status)], at: t.addingTimeInterval(seconds)) }
        func failure(at seconds: Double) -> Int? { w.failure(of: "uz.namuna.a", at: t.addingTimeInterval(seconds)) }
        see(1, after: 0); see(1, after: 300)
        #expect(failure(at: 900) == nil)
        see(1, after: 600)
        #expect(failure(at: 599) == nil && failure(at: 600) == 1)
        // The same run at two looks holds.
        see(1, pid: 9, after: 900); see(1, pid: 9, after: 1200)
        #expect(failure(at: 1200) == nil)
        // Another number is another failure, and one good end is the end of it.
        see(2, after: 1500)
        #expect(failure(at: 9000) == nil)
        see(2, after: 1800); see(2, after: 2100)
        #expect(failure(at: 2100) == 2)
        see(0, after: 2400)
        #expect(failure(at: 9000) == nil)
        // Stopped by a signal or by the person.
        #expect([-15, -9, 0, 130, 137, 143].allSatisfy { !FailureWatch.isError($0) } && [1, 2, 78, 127].allSatisfy(FailureWatch.isError))
    }
    @Test func whatFailsStandsByItself() throws {
        let s = try Sandbox()
        try s.file("a/sync.sh"); try s.launch("uz.namuna.sync", bash(s, "a/sync.sh"))
        var w = FailureWatch()
        for ago in [700.0, 300, 0] { w.look(["uz.namuna.sync": .init(pid: nil, status: 1)], at: .now.addingTimeInterval(-ago)) }
        let b = look(s, failures: w)
        #expect(b.failing.map(\.failure) == [1] && b.own.isEmpty && b.failures == ["uz.namuna.sync 1"])
    }
    @Test func readsWhatLaunchdSays() {
        let jobs = Launchd.table(in: "PID\tStatus\tLabel\n612\t0\tuz.namuna.front\n-\t1\tuz.namuna.sync\n-\t-15\tuz.namuna.b\n")
        #expect(jobs == ["uz.namuna.front": .init(pid: 612, status: 0), "uz.namuna.sync": .init(pid: nil, status: 1), "uz.namuna.b": .init(pid: nil, status: -15)])
        #expect(Launchd.names(in: "disabled services = {\n\t\t\"uz.namuna.a\" => disabled\n\t\t\"uz.namuna.b\" => enabled\n\t\t\"uz.namuna.c\" => true\n}\n") == ["uz.namuna.a", "uz.namuna.c"])
    }

    // MARK: Left open

    private let now = Date(timeIntervalSince1970: 1_000_000)
    private func run(_ pid: pid_t, _ path: String, parent: pid_t = 1, hours: Double = 5, memory: Int64 = 0) -> Running {
        Running(id: .init(pid: pid, start: 1_000_000 - hours * 3600), parent: parent, name: (path as NSString).lastPathComponent, path: path, memory: memory)
    }
    private func find(_ all: [Running], kept: Set<pid_t> = [], ports: [Running.ID: [Int]] = [:], words: [pid_t: [String]] = [:], folders: [pid_t: String] = [:], claude: Set<pid_t> = [], vendor: Set<String> = []) -> [LeftOpen] {
        LeftOpen.find(all, kept: kept, ports: ports, home: "/Users/a", now: now, .init(words: { words[$0] ?? [] }, folder: { folders[$0] }, isOfClaude: claude.contains, isOfVendor: vendor.contains))
    }

    @Test func aDatabaseAndItsKeeperAreOne() throws {
        let all = [run(10, "/bin/sh"), run(11, "/opt/homebrew/bin/mysqld", parent: 10, memory: 400)]
        let found = find(all, ports: [all[1].id: [3306]], words: [10: ["/bin/sh", "/opt/homebrew/bin/mysqld_safe", "--password=x"]], folders: [10: "/Users/a", 11: "/Users/a/.local/share/savdo-mysql/data"], claude: [10])
        let one = try #require(found.first)
        #expect(found.count == 1 && one.name == "MySQL" && one.place == "savdo-mysql" && one.isDatabase && one.isOfClaude && one.memory == 400 && one.processes == all.map(\.id) && one.ports.isEmpty)
    }
    @Test func helpersOfOneServerAreOneRow() {
        let php = (20..<25).map { run($0, "/opt/homebrew/bin/php", memory: 32) }, place = "/Users/a/kitoblar/api/public"
        let found = find(php, ports: [php[0].id: [3400]], words: Dictionary(uniqueKeysWithValues: php.map { ($0.pid, ["php", "-S", "127.0.0.1:3400"]) }), folders: Dictionary(uniqueKeysWithValues: php.map { ($0.pid, place) }))
        #expect(found.count == 1 && found.first?.name == "PHP" && found.first?.memory == 160 && found.first?.ports == [3400] && found.first?.place == "kitoblar" && found.first?.isOfClaude == false)
    }
    /// "api" and "mysql" say nothing of whose they are.
    @Test func aPlaceIsCalledAfterItsProject() {
        func site(_ path: String) -> String { LeftOpen.site(of: path, home: "/Users/a") }
        #expect(site("/Users/a/kitoblar/sinov/mysql/data") == "kitoblar" && site("/Users/a/Projects/dokon/api/public") == "dokon")
        #expect(site("/Users/a/Projects/dokon/yetkaziş") == "yetkaziş" && site("/Users/a/.local/share/savdo-mysql/data") == "savdo-mysql")
        #expect(site("/Users/a/Projects/api") == "api" && site("/Users/a") == "" && site("/opt/homebrew/var/mysql") == "mysql")
        // Each part of one project has its own row and its own cross.
        let two = [run(26, "/opt/homebrew/bin/php"), run(27, "/opt/homebrew/bin/php")]
        #expect(find(two, words: [26: ["php", "-S", "a"], 27: ["php", "-S", "b"]], folders: [26: "/Users/a/kitoblar/api", 27: "/Users/a/kitoblar/web"]).map(\.place) == ["kitoblar", "kitoblar"])
    }
    @Test func whatSomebodyLooksAfterIsLeftOut() {
        var seen = run(30, "/opt/homebrew/bin/node")
        seen.hasTerminal = true
        let all = [seen, run(31, "/opt/homebrew/bin/node", hours: 1), run(32, "/opt/homebrew/bin/node"), run(33, "/opt/homebrew/bin/node", parent: 500), run(34, "/Applications/A.app/Contents/MacOS/A"), run(35, "/opt/homebrew/bin/adb"),
                   run(36, "/usr/libexec/a"), run(37, "/Users/a/.local/bin/claude"), run(38, "/Users/a/Library/Firma/agent"), run(39, "/opt/firma/agent"), run(40, "/opt/homebrew/bin/tmux")]
        #expect(find(all, kept: [32], vendor: ["/opt/firma/agent"]).isEmpty)
    }
    /// A script that keeps an agent at work, or a window open, would take them along when it is stopped.
    @Test func whatHoldsSomebodysWorkIsLeftOut() {
        let node = "/opt/homebrew/bin/node", head = run(50, "/bin/bash"), child = run(51, node, parent: 50)
        func isFound(_ below: [Running], kept: Set<pid_t> = [], _ words: [String] = ["node", "/Users/a/dokon/server.js"]) -> Bool {
            !find([head] + below, kept: kept, words: [50: ["/bin/bash", "/Users/a/dokon/aylan.sh"], 51: words]).isEmpty
        }
        #expect(isFound([]) && isFound([child]))
        #expect(!isFound([run(51, "/Users/a/.local/bin/claude", parent: 50)]) && !isFound([child], ["node", "/opt/homebrew/bin/codex"]))
        // The agent of an app lies in a bundle, and it may be deeper.
        #expect(!isFound([child, run(52, "/Users/a/Library/Application Support/Claude/claude-code/2.1.0/claude.app/Contents/MacOS/claude", parent: 51)]))
        var seen = run(52, "/bin/zsh", parent: 51)
        seen.hasTerminal = true
        #expect(!isFound([child, seen]) && !isFound([child], kept: [51]))
    }
    /// Only names are looked at, and what is only spoken of is not given.
    @Test func knowsWhatItWasGiven() {
        func raw(_ words: [String], _ environment: [String]) -> [UInt8] { (words + environment).flatMap { Array($0.utf8) + [0] } + [0, 0] }
        let names = ["CLAUDECODE", "CLAUDE_CODE"]
        #expect(ProcessTable.isGiven(raw(["php", "-S"], ["PATH=/a", "CLAUDECODE=1"]), 2, 0, namesFrom: names))
        #expect(ProcessTable.isGiven(raw(["php"], ["CLAUDE_CODE_ENTRYPOINT=cli"]), 1, 0, namesFrom: names))
        #expect(!ProcessTable.isGiven(raw(["php", "CLAUDECODE=1"], ["PATH=/a", "NOTE=CLAUDECODE=1"]), 2, 0, namesFrom: names))
        #expect(!ProcessTable.isGiven(raw(["php"], []), 1, 0, namesFrom: names) && !ProcessTable.isGiven([], 3, 0, namesFrom: names))
    }

    // MARK: Taking away and putting back

    /// macOS of the sandbox holds what has a small file in this folder.
    private func isHeld(_ s: Sandbox, _ label: String) -> Bool { s.workspace.launchd.holds(label) }
    private func item(_ url: URL) throws -> CleanItem {
        let f = try #require(LaunchFile(url))
        return CleanItem(url: url, kind: .launcher(f.proof), name: f.name, group: "Orqa fonda", size: 0, verdict: .review)
    }

    @Test func goesAndComesBackWithItsScriptUntouched() async throws {
        let s = try Sandbox(), script = try s.file("a/pull.sh"), url = try s.launch("uz.namuna.pull", bash(s, "a/pull.sh")), was = try Data(contentsOf: url)
        #expect(s.workspace.launchd.take(url) && isHeld(s, "uz.namuna.pull"))
        let gone = await LaunchWork(s.workspace, id: "uz.namuna.sinov").takeAway([try item(url)])
        #expect(gone.done == [url.path] && gone.failed.isEmpty && !s.exists(url) && s.exists(script) && !isHeld(s, "uz.namuna.pull"))
        // The panel may have been closed meanwhile, so it is another one that brings it back.
        let work = LaunchWork(s.workspace, id: "uz.namuna.sinov"), back = work.putBack([url.path])
        #expect(back.done == [url.path] && back.sleeping.isEmpty && isHeld(s, "uz.namuna.pull"))
        #expect(try Data(contentsOf: url) == was)
        #expect(work.waiting.isEmpty && work.putBack([url.path]).failed.keys.contains(url.path))
    }
    /// It did not run before, so it does not begin to when it comes back.
    @Test func whatSleptComesBackAsleep() async throws {
        let s = try Sandbox(), url = try s.launch("uz.namuna.pull", bash(s, "a/pull.sh")), work = LaunchWork(s.workspace, id: "uz.namuna.sinov")
        #expect(await work.takeAway([try item(url)]).done == [url.path])
        #expect(work.putBack([url.path]).done == [url.path] && !isHeld(s, "uz.namuna.pull"))
    }
    @Test func whatHasChangedSinceStays() async throws {
        let s = try Sandbox(), url = try s.launch("uz.namuna.pull", bash(s, "a/pull.sh")), old = try item(url)
        try s.launch("uz.namuna.pull", bash(s, "a/boşqa.sh"))
        #expect(s.workspace.launchd.take(url))
        let answer = await LaunchWork(s.workspace, id: "uz.namuna.sinov").takeAway([old])
        #expect(answer.done.isEmpty && answer.failed.count == 1 && s.exists(url) && isHeld(s, "uz.namuna.pull"))
    }
    @Test func whatDoesNotStopStays() async throws {
        let s = try Sandbox(), url = try s.launch("uz.namuna.pull", bash(s, "a/pull.sh"))
        #expect(s.workspace.launchd.take(url))
        var w = s.workspace
        w.launchd.letGo = { _ in false }
        let answer = await LaunchWork(w, id: "uz.namuna.sinov").takeAway([try item(url)])
        #expect(answer.done.isEmpty && answer.failed.count == 1 && s.exists(url))
    }
    /// It ended when nobody waited for it any more. The person was told that it stays, so it has to run again.
    @Test func whatStopsTooLateIsStartedAgain() async throws {
        let s = try Sandbox(), url = try s.launch("uz.namuna.pull", bash(s, "a/pull.sh")), real = s.workspace.launchd, asked = Mutex(0)
        #expect(real.take(url))
        var w = s.workspace
        w.launchd.letGo = { label in _ = real.letGo(label); return false }
        // The first time macOS still has the old one.
        w.launchd.take = { file in asked.withLock { $0 += 1; return $0 } > 1 && real.take(file) }
        let answer = await LaunchWork(w, id: "uz.namuna.sinov").takeAway([try item(url)])
        #expect(answer.done.isEmpty && answer.failed.count == 1 && s.exists(url) && isHeld(s, "uz.namuna.pull"))
        #expect(asked.withLock { $0 } == 2)
    }
    /// The Trash did not take it, so macOS has to have it again.
    @Test func startsAgainWhenItCannotGo() async throws {
        let s = try Sandbox(), url = try s.launch("uz.namuna.pull", bash(s, "a/pull.sh"))
        #expect(s.workspace.launchd.take(url))
        var w = s.workspace
        w.trashOverride = try s.file("fayl")
        let answer = await LaunchWork(w, id: "uz.namuna.sinov").takeAway([try item(url)])
        #expect(answer.done.isEmpty && answer.failed.count == 1 && s.exists(url) && isHeld(s, "uz.namuna.pull"))
    }
    @Test func neverWhatIsNotOnesOwn() async throws {
        let s = try Sandbox(), elsewhere = try s.file("a/uz.namuna.a.plist"), good = try s.launch("uz.namuna.a", bash(s, "a.sh"))
        let g = SafetyGuard(s.workspace), proof = try #require(LaunchFile(good)).proof
        func check(_ url: URL, _ p: LaunchProof) throws { try g.check(CleanItem(url: url, kind: .launcher(p), name: "", group: "", size: 0, verdict: .review)) }
        try check(good, proof)
        #expect(throws: SafetyError.outsideAllowedArea) { try check(elsewhere, proof) }
        for label in ["com.apple.a", "uz.cubeam.app.bar", "uz.chinni.app.bar", "", "a/b"] { #expect(throws: SafetyError.protectedPlace, "\(label)") { try check(good, LaunchProof(label: label, print: proof.print)) } }
        let link = good.deletingLastPathComponent().appending(path: "uz.namuna.b.plist"), folder = good.deletingLastPathComponent().appending(path: "uz.namuna.c.plist")
        try s.fm.createSymbolicLink(at: link, withDestinationURL: elsewhere)
        try s.fm.createDirectory(at: folder, withIntermediateDirectories: true)
        #expect(throws: SafetyError.protectedPlace) { try check(link, proof) }
        #expect(throws: SafetyError.protectedPlace) { try check(folder, proof) }
        // A file of the same name in the same folder, but not a launch file.
        #expect(throws: SafetyError.outsideAllowedArea) { try check(try s.file("Library/LaunchAgents/a.txt"), proof) }
    }

    /// With the real launchd, so only on the machine of GitHub that is thrown away afterwards: on somebody's Mac macOS would tell them of a new background item.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["GITHUB_ACTIONS"] == "true")) func macOSReallyLetsGoAndTakesItBack() async throws {
        let s = try Sandbox(), label = "uz.namuna.sinov"
        var w = s.workspace
        w.launchd = .live
        let url = try s.launch(label, ["ProgramArguments": ["/bin/sleep", "600"], "KeepAlive": true]), live = w.launchd
        defer { _ = live.letGo(label) }
        func pid() async throws -> pid_t? {
            for _ in 0..<20 { if let p = live.jobs()[label]?.pid { return p }; try await Task.sleep(for: .milliseconds(250)) }
            return nil
        }
        #expect(live.take(url) && live.holds(label))
        let first = try #require(try await pid())
        let work = LaunchWork(w, id: "uz.namuna.sinov")
        #expect(await work.takeAway([try item(url)]).done == [url.path])
        #expect(!live.holds(label) && !s.exists(url) && kill(first, 0) != 0)
        let back = work.putBack([url.path])
        #expect(back.done == [url.path] && back.sleeping.isEmpty && live.holds(label))
        #expect(try await pid() != nil)
    }

    #if DEBUG
    /// The made-up Mac of the pictures has a row of every kind.
    @Test func thePretendMacIsWhole() throws {
        let s = try Sandbox(), b = Background.pretend(in: s.root.appending(path: "uydirma")), lost = Background.pretend(in: s.root.appending(path: "uydirma"), isLost: true)
        #expect(b.failing.map(\.name) == ["preview.sh sync"] && b.open.count == 3 && b.lost.isEmpty)
        #expect(b.own.map { switch $0 { case .one(let l): l.name; case .many(let g): "\(g.name) \(g.members.count)/\(g.running)" } } == ["dokon 6/5", "kutubxona sinovi 3/0", "pull.sh", "MySQL"])
        #expect(lost.lost.map(\.name).sorted() == ["backup.sh", "watch.py"] && lost.failing.isEmpty && lost.open.isEmpty)
        #expect(lost.own.contains { if case .one(let l) = $0 { l.disk == "Samsung T7" } else { false } })
    }
    #endif
}
