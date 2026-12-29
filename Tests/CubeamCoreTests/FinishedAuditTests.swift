import Foundation
import Testing
@testable import CubeamCore

/// What an audit with fresh eyes found: work only this folder knew of, and work that had not even begun.
@Suite struct FinishedAuditTests {
    private func finished(_ name: String, _ s: Sandbox, _ repo: URL) throws -> URL {
        let w = try s.work(name, in: repo)
        try s.hub([Pull(number: 1, state: .merged, head: s.head(w), branch: name)])
        return w
    }

    @Test func whatAFilterLeavesOutIsNotSaved() throws {
        let s = try Sandbox(), repo = try s.repository()
        // A name with a dot, as good as any other.
        try s.git.run(["config", "filter.a.b.clean", "cat"], in: repo)
        try s.git.run(["config", "filter.strip.clean", "grep -v OUTPUT || true"], in: repo)
        try s.git.run(["config", "filter.strip.smudge", "cat"], in: repo)
        try "*.nb filter=strip\n*.txt filter=a.b\n*.bin filter=lfs\n".write(to: repo.appending(path: ".git/info/attributes"), atomically: true, encoding: .utf8)
        let w = try s.worktree("notes", in: repo), book = w.appending(path: "study.nb")
        try "code\n".write(to: book, atomically: true, encoding: .utf8)
        try s.commit(in: w)
        try s.git.run(["push", "-q", "-u", "origin", "notes"], in: w)
        try s.hub([Pull(number: 1, state: .merged, head: s.head(w), branch: "notes")])
        #expect(s.judge.judge(try s.found("notes", in: repo)).isFinished)
        try "code\nOUTPUT 42\n".write(to: book, atomically: true, encoding: .utf8)
        try s.git.run(["add", "study.nb"], in: w)
        #expect(try s.git.run(["status", "--porcelain"], in: w).isEmpty)
        #expect(s.judge.judge(try s.found("notes", in: repo)).stay == .unsaved(1))
        #expect(throws: Remover.FinishedError.notFinished) { try s.remover().eraseFinished(s.found("notes", in: repo), .asked, shelf: s.shelf) }
        #expect(s.exists(book))
    }

    @Test func aTagInASubmoduleIsNoServer() throws {
        let s = try Sandbox(), repo = try s.repository(), other = s.root.appending(path: "library")
        try s.fm.createDirectory(at: other, withIntermediateDirectories: true)
        for words in [["init", "-q", "-b", "main"], ["config", "user.email", "t@example.com"], ["config", "user.name", "T"]] { try s.git.run(words, in: other) }
        try s.commit(in: other)
        let w = try s.worktree("mods", in: repo)
        try s.git.run(["-c", "protocol.file.allow=always", "submodule", "add", "-q", other.path, "library"], in: w)
        try s.commit(in: w)
        try s.git.run(["push", "-q", "-u", "origin", "mods"], in: w)
        try s.hub([Pull(number: 1, state: .merged, head: s.head(w), branch: "mods")])
        #expect(s.judge.judge(try s.found("mods", in: repo)).isFinished)
        let inner = w.appending(path: "library"), before = try s.head(inner)
        for words in [["config", "user.email", "t@example.com"], ["config", "user.name", "T"], ["checkout", "-q", "--detach"]] { try s.git.run(words, in: inner) }
        try s.commit(in: inner)
        try s.git.run(["tag", "mine"], in: inner)
        // Merged with the submodule still standing on it, and the submodule itself was never sent.
        try s.git.run(["commit", "-qam", "pointer"], in: w)
        try s.hub([Pull(number: 1, state: .merged, head: s.head(w), branch: "mods")])
        #expect(try s.git.run(["status", "--porcelain"], in: w).isEmpty)
        #expect(s.judge.judge(try s.found("mods", in: repo)).stay == .nested)
        try s.git.run(["reset", "-q", "--hard", "HEAD~1"], in: w)
        try s.hub([Pull(number: 1, state: .merged, head: s.head(w), branch: "mods")])
        try s.git.run(["checkout", "-q", before], in: inner)
        #expect(try s.git.run(["status", "--porcelain"], in: w).isEmpty)
        #expect(s.judge.judge(try s.found("mods", in: repo)).stay == .nested)
    }

    @Test func aCommitLeftBehindWithoutABranchStays() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try finished("login", s, repo), sent = try s.head(w)
        try s.git.run(["checkout", "-q", "--detach"], in: w)
        try s.commit(in: w)
        try s.git.run(["checkout", "-q", "login"], in: w)
        #expect(try s.head(w) == sent)
        #expect(s.judge.judge(try s.found("login", in: repo)).stay == .onlyCommits(1))
        // Kept by a branch, it is safe.
        try s.git.run(["branch", "idea", "HEAD@{1}"], in: w)
        #expect(s.judge.judge(try s.found("login", in: repo)).isFinished)
    }

    /// The first was squashed into one commit and its branch deleted; the second came after it in the same folder.
    @Test func twoWorksInARow() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("one", in: repo)
        try s.git.run(["push", "-q", "origin", "--delete", "one"], in: repo)
        for words in [["checkout", "-q", "-b", "two", "origin/main"], ["branch", "-q", "-D", "one"]] { try s.git.run(words, in: w) }
        try s.commit(in: w)
        try s.hub([Pull(number: 2, state: .merged, head: s.head(w), branch: "two")])
        #expect(s.judge.judge(try s.found("one", in: repo)).isFinished)
    }

    @Test func whatHasNotBegunIsNotFinished() throws {
        let s = try Sandbox(), repo = try s.repository()
        try s.git.run(["checkout", "-q", "-b", "develop"], in: repo)
        try s.commit(in: repo)
        try s.git.run(["push", "-q", "-u", "origin", "develop"], in: repo)
        let release = try s.head(repo), done = try s.work("feature", in: repo)
        try s.hub([Pull(number: 1, state: .merged, head: release, branch: "develop"), Pull(number: 2, state: .merged, head: s.head(done), branch: "feature")])
        func open(_ name: String, _ words: [String]) throws -> URL {
            let u = repo.appending(path: ".claude/worktrees/\(name)")
            try s.git.run(["worktree", "add", "-q"] + words.map { $0 == "@" ? u.path : $0 }, in: repo)
            return u
        }
        _ = try open("fix", ["-b", "fix", "@", "origin/develop"])
        _ = try open("bare", ["--detach", "@", "origin/develop"])
        _ = try open("next", ["-b", "next", "@", "origin/feature"])
        let late = try open("late", ["-b", "late", "@", "origin/develop~1"])
        try s.git.run(["pull", "-q", "--ff-only", "origin", "develop"], in: late)
        let all = Dictionary(uniqueKeysWithValues: try s.judge.stages(in: repo).map { ($0.name, $0) })
        #expect(all["feature"]?.stage == .merged)
        for name in ["fix", "bare", "next", "late"] { #expect(all[name]?.stage == nil && all[name]?.hasBegun == false, "\(name)") }
        // And not by git alone either.
        #expect(try s.judge.stages(in: repo, asks: false).filter { $0.stage != nil }.map(\.name) == ["feature"])
    }

    @Test func aDraftIsWorkInProgress() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("login", in: repo)
        try s.hub([])
        try #"[{"number":5,"state":"OPEN","isDraft":true,"headRefName":"login","headRefOid":"\#(s.head(w))"}]"#.write(to: s.root.appending(path: "bin/pulls.json"), atomically: true, encoding: .utf8)
        let found = try s.found("login", in: repo)
        #expect(found.stage == nil && found.pull?.state == .draft)
        try #"[{"number":5,"state":"MERGED","isDraft":true,"headRefName":"login","headRefOid":"\#(s.head(w))"}]"#.write(to: s.root.appending(path: "bin/pulls.json"), atomically: true, encoding: .utf8)
        #expect(try s.found("login", in: repo).stage == .merged)
        // Known as a draft, and now GitHub is silent.
        #expect(try s.judge.stages(in: repo, known: [found.pull!], asks: false).first?.stage == nil)
    }

    /// The branch was deleted on the server after the merge, and the worktree has none of its own.
    @Test func knownByItsCommitAlone() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.worktree("codex", in: repo, detached: true)
        try s.commit(in: w)
        try s.hub([Pull(number: 1, state: .merged, head: s.head(w), branch: "codex/login")])
        #expect(try s.found("codex", in: repo).stage == .merged)
        // All of its folders are called after the project.
        func name(_ path: String, _ branch: String?) -> String { FinishedWork(path: path, repository: "/h/shop", branch: branch, head: "1").name }
        #expect(name("/h/.codex/worktrees/a1b2/shop", nil) == "a1b2" && name("/h/.codex/worktrees/a1b2/shop", "login") == "login" && name("/h/shop/.claude/worktrees/x", "y") == "x")
    }

    @Test func anAgentThatStandsElsewhere() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try finished("login", s, repo)
        let quick = try s.found("login", in: repo)
        try s.quieten(w, hours: 3)
        #expect(FinishedWay.merged.allows(s.judge.judge(quick)))
        func say(_ lines: [String], in place: String, minutes: Double = 0) throws -> URL {
            let u = s.workspace.home.appending(path: place)
            try s.fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
            try lines.joined(separator: "\n").write(to: u, atomically: true, encoding: .utf8)
            try s.fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -minutes * 60)], ofItemAtPath: u.path)
            return u
        }
        func line(_ type: String, _ path: String, stop: String = "tool_use", minutes: Double = 0, side: Bool = false) -> String {
            let at = Date(timeIntervalSinceNow: -minutes * 60).formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true))
            return #"{"type":"\#(type)","isSidechain":\#(side),"cwd":"\#(repo.path)","timestamp":"\#(at)","message":{"stop_reason":"\#(stop)","content":[{"type":"text","text":"cd \#(path) && swift test"}]}}"#
        }
        let claude = ".claude/projects/\(LastWord.key(repo))/talk.jsonl", worktree = w.path
        // At work, then waiting for the person.
        var file = try say([line("assistant", worktree), line("user", "x")], in: claude)
        #expect(s.judge.judge(quick).stay == .working)
        #expect(throws: Remover.FinishedError.notFinished) { try s.remover().eraseFinished(quick, .merged, shelf: s.shelf) }
        file = try say([line("assistant", worktree), line("assistant", "x", stop: "end_turn")], in: claude)
        var now = s.judge.judge(quick)
        #expect(now.isFinished && now.presence == .resting && FinishedWay.mayAsk(now) && !FinishedWay.merged.allows(now) && !FinishedWay.listed.allows(now))
        // Named from where the project is.
        file = try say([line("assistant", ".claude/worktrees/login")], in: claude)
        #expect(s.judge.judge(quick).stay == .working)
        // Another worktree with a longer name, what a command has printed, long ago, or a talk nobody goes on with.
        for lines in [[line("assistant", worktree + "-2")], [line("user", worktree)], [line("assistant", worktree, minutes: 45), line("assistant", "x")]] {
            file = try say(lines, in: claude)
            #expect(s.judge.judge(quick).presence == .nobody)
        }
        file = try say([line("assistant", worktree)], in: claude, minutes: 20)
        #expect(s.judge.judge(quick).presence == .nobody)
        // A helper writes into a record of its own.
        try s.fm.removeItem(at: file)
        file = try say([line("assistant", worktree, side: true)], in: ".claude/projects/\(LastWord.key(repo))/talk/subagents/agent-1.jsonl")
        #expect(s.judge.judge(quick).stay == .working)
        try s.fm.removeItem(at: file)
        // Codex keeps its talks by the day.
        let opened = #"{"type":"session_meta","payload":{"cwd":"\#(worktree)"}}"#
        file = try say([opened, #"{"type":"event_msg","payload":{"type":"task_started"}}"#], in: ".codex/sessions/2026/12/28/rollout-1.jsonl")
        #expect(s.judge.judge(quick).stay == .working)
        file = try say([opened, #"{"type":"event_msg","payload":{"type":"task_complete"}}"#], in: ".codex/sessions/2026/12/28/rollout-1.jsonl")
        now = s.judge.judge(quick)
        #expect(now.presence == .resting)
        try s.fm.removeItem(at: file)
        #expect(try s.remover().eraseFinished(quick, .merged, shelf: s.shelf).state == .gone)
    }

    @Test func openInAnEditorOrAContainer() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try finished("login", s, repo), quick = try s.found("login", in: repo)
        try s.quieten(w, hours: 3)
        let window = s.workspace.library.appending(path: "Application Support/Code/User/workspaceStorage/1")
        let state = try s.file("state.vscdb", in: window)
        try #"{"folder":"\#(w.absoluteString)"}"#.write(to: window.appending(path: "workspace.json"), atomically: true, encoding: .utf8)
        #expect(s.judge.judge(quick).presence == .nobody)
        let file = try FileHandle(forReadingFrom: state)
        OpenFiles.anew()
        let now = s.judge.judge(quick)
        #expect(now.isFinished && now.presence == .open)
        #expect(FinishedWay.asked.allows(now) && !FinishedWay.merged.allows(now) && !FinishedWay.listed.allows(now) && !FinishedWay.always.allows(now))
        try file.close()
        OpenFiles.anew()
        #expect(s.judge.judge(quick).presence == .nobody)
        let docker = s.root.appending(path: "bin/docker")
        for (said, isIn) in [("data,\(repo.path)/api,\(repo.path)", false), ("data,\(w.path)/api,/x", true), (",\(w.path)", true), ("/host_mnt\(w.path),", true), ("\(w.path)-2,", false)] {
            try "#!/bin/sh\necho '\(said)'\n".write(to: docker, atomically: true, encoding: .utf8)
            try s.fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: docker.path)
            #expect(Elsewhere.isInContainer(w, docker: docker) == isIn, "\(said)")
        }
        // Not running, and not answering.
        try "#!/bin/sh\nexit 1\n".write(to: docker, atomically: true, encoding: .utf8)
        try s.fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: docker.path)
        #expect(Elsewhere.isInContainer(w, docker: docker, wait: 5) == false)
        try "#!/bin/sh\nexec sleep 300\n".write(to: docker, atomically: true, encoding: .utf8)
        try s.fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: docker.path)
        #expect(Elsewhere.isInContainer(w, docker: docker, wait: 1) == nil)
    }

    /// The list of open files is one for everybody and may be made while a git of Cubeam itself reads here.
    @Test func itsOwnGitIsNobody() throws {
        let s = try Sandbox(), file = try s.file("x.bin", in: s.root.appending(path: "w"))
        let own = Process(), its = Process()
        for (p, words) in [(own, ["20"]), (its, ["-c", "sleep 20; true"])] {
            p.executableURL = URL(filePath: p === own ? "/bin/sleep" : "/bin/sh")
            (p.arguments, p.standardInput) = (words, try FileHandle(forReadingFrom: file))
            try p.run()
        }
        defer { own.terminate(); its.terminate() }
        Thread.sleep(forTimeInterval: 0.5)
        let open = OpenFiles.now()
        #expect(open.touch(file) && !open.hold(s.root.appending(path: "w")))
    }

    /// Another server, another account or no network: said by name, and only git's word is left.
    @Test func whereGitHubSaysNothing() async throws {
        let s = try Sandbox(), repo = try s.repository()
        _ = try s.work("login", in: repo)
        try s.hub([])
        try "#!/bin/sh\n[ \"$1\" = auth ]\n".write(to: s.root.appending(path: "bin/gh"), atomically: true, encoding: .utf8)
        let made = FinishedDesk(s.workspace, id: "test", runningApps: { [] }), desk = try #require(made), look = await desk.look([repo])
        #expect(desk.github != nil && look.silent == [repo.path] && look.works.first?.stage == .sent && look.works.first?.pull == nil)
    }

    @Test func laterIsNoNo() throws {
        let w = FinishedWork(path: "/h/.claude/worktrees/a", repository: "/h", branch: "a", head: "1", stage: .merged)
        var sent = w, book = AskBook()
        sent.stage = .sent
        book.passed(w)
        #expect(!book.isDue(w) && !book.isKept(w) && !book.isPutOff(w))
        book = AskBook()
        book.passed(sent)
        #expect(!book.isDue(sent) && !book.isKept(sent) && book.isDue(w))
        // What the person has said of one of them holds.
        book.refused(w)
        book.passed(w)
        #expect(book.isKept(w))
    }

    @Test func looksOnlyWhereNobodyIsAsked() async throws {
        let s = try Sandbox(), repo = try s.repository(), hidden = s.workspace.home.appending(path: "Documents/app")
        try s.fm.createDirectory(at: hidden.appending(path: ".git"), withIntermediateDirectories: true)
        let scanner = WorktreeScanner(s.workspace, git: s.git)
        #expect(try await Set(scanner.repositories { _ in }.map(\.lastPathComponent)) == ["repo", "app"])
        #expect(try await scanner.repositories(quietly: true) { _ in }.map(\.lastPathComponent) == [repo.lastPathComponent])
    }
}
