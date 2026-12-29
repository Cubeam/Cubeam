import Darwin
import Foundation
import Testing
@testable import CubeamCore

/// A pretend `gh` that answers from files, and worktrees whose commits have reached a pretend server.
extension Sandbox {
    var shelf: WorktreeShelf { WorktreeShelf(in: workspace, id: "test") }
    /// The list of open files is one for all tests and holds for two seconds. Made by another test while a file was still being written here, it would call the worktree busy.
    var judge: FinishedJudge { OpenFiles.anew(); return FinishedJudge(workspace, git: git, github: GitHub.locate(in: workspace)) }

    func hub(_ pulls: [Pull], commits: [String] = []) throws {
        let bin = root.appending(path: "bin")
        try fm.createDirectory(at: bin, withIntermediateDirectories: true)
        let lines = pulls.map { #"{"number":\#($0.number),"state":"\#($0.state.rawValue.uppercased())","headRefName":"\#($0.branch)","headRefOid":"\#($0.head)"}"# }
        try "[\(lines.joined(separator: ","))]".write(to: bin.appending(path: "pulls.json"), atomically: true, encoding: .utf8)
        try #"{"commits":[\#(commits.map { #"{"oid":"\#($0)"}"# }.joined(separator: ","))]}"#.write(to: bin.appending(path: "commits.json"), atomically: true, encoding: .utf8)
        try "#!/bin/sh\nd=\"$(dirname \"$0\")\"\necho \"$*\" >> \"$d/asked\"\ncase \"$1 $2\" in \"auth token\") echo secret ;; \"pr list\") cat \"$d/pulls.json\" ;; \"pr view\") cat \"$d/commits.json\" ;; *) exit 1 ;; esac\n"
            .write(to: bin.appending(path: "gh"), atomically: true, encoding: .utf8)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: bin.appending(path: "gh").path)
    }
    func head(_ url: URL) throws -> String { try git.run(["rev-parse", "HEAD"], in: url).trimmingCharacters(in: .whitespacesAndNewlines) }
    /// A worktree with one commit of its own, sent to the server.
    func work(_ name: String, in repo: URL) throws -> URL {
        let w = try worktree(name, in: repo)
        try commit(in: w)
        try git.run(["push", "-q", "-u", "origin", name], in: w)
        return w
    }
    func found(_ name: String, in repo: URL) throws -> FinishedWork { try #require(try judge.stages(in: repo).first { $0.name == name }) }
    /// As if nobody had touched it for so long.
    func quieten(_ w: URL, hours: Double) throws {
        let link = try String(contentsOf: w.appending(path: ".git"), encoding: .utf8), own = URL(filePath: link.dropFirst(8).trimmingCharacters(in: .whitespacesAndNewlines))
        for top in [w, own] {
            for path in [top.path] + (fm.subpaths(atPath: top.path) ?? []).map({ top.path + "/" + $0 }) {
                try fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -hours * 3600)], ofItemAtPath: path)
            }
        }
    }
}

@Suite struct FinishedTests {
    @Test func finishedIsWhatHasReachedGitHub() throws {
        let s = try Sandbox(), repo = try s.repository()
        let sent = try s.work("sent", in: repo), merged = try s.work("merged", in: repo), more = try s.work("more", in: repo)
        _ = try s.work("alone", in: repo)
        try s.hub([Pull(number: 1, state: .open, head: s.head(sent), branch: "sent"), Pull(number: 2, state: .merged, head: s.head(merged), branch: "merged"),
                   Pull(number: 3, state: .open, head: s.head(more), branch: "more")])
        // Merged into one commit, and the branch deleted on the server: git alone would call these commits unsent.
        try s.git.run(["push", "-q", "origin", "--delete", "merged"], in: repo)
        try s.commit(in: more)
        let all = Dictionary(uniqueKeysWithValues: try s.judge.stages(in: repo).map { ($0.name, $0) })
        #expect(all["sent"]?.stage == .sent)
        #expect(all["merged"]?.stage == .merged)
        #expect(all["more"]?.stage == nil)
        #expect(all["alone"]?.stage == nil)
        #expect(s.judge.judge(all["sent"]!).isFinished)
        #expect(s.judge.judge(all["merged"]!).isFinished)
        #expect(s.judge.judge(all["alone"]!).stay == .noPull)
    }

    @Test func whatIsNotSavedStays() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("login", in: repo)
        try s.hub([Pull(number: 1, state: .merged, head: s.head(w), branch: "login")])
        let quick = try s.found("login", in: repo)
        let note = try s.file("note.txt", in: w)
        #expect(s.judge.judge(quick).stay == .unsaved(1))
        try s.fm.removeItem(at: note)
        #expect(s.judge.judge(quick).isFinished)
        // A commit made between the two looks.
        try s.commit(in: w)
        #expect(!s.judge.judge(quick).isFinished)
        #expect(throws: Remover.FinishedError.notFinished) { try s.remover().eraseFinished(quick, .asked, shelf: s.shelf) }
        #expect(s.exists(w))
    }

    /// Merged, and still macOS starts something in it.
    @Test func whatMacOSStartsIsNotFinished() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("login", in: repo)
        try s.hub([Pull(number: 1, state: .merged, head: s.head(w), branch: "login")])
        let quick = try s.found("login", in: repo)
        #expect(s.judge.judge(quick).isFinished)
        let file = try s.launch("uz.namuna.login", ["ProgramArguments": [w.path + "/run.sh", "sync"], "StartInterval": 60])
        #expect(s.judge.judge(quick).stay == .launched("uz.namuna.login"))
        #expect(throws: Remover.FinishedError.notFinished) { try s.remover().eraseFinished(quick, .asked, shelf: s.shelf) }
        #expect(s.exists(w))
        try s.fm.removeItem(at: file)
        #expect(s.judge.judge(quick).isFinished)
    }

    @Test func onlyWorktreesOfAgents() throws {
        let s = try Sandbox(), repo = try s.repository(), own = s.workspace.home.appending(path: "Projects/own")
        try s.git.run(["worktree", "add", "-q", "-b", "own", own.path], in: repo)
        try s.commit(in: own)
        try s.hub([Pull(number: 1, state: .merged, head: s.head(own), branch: "own")])
        #expect(try s.judge.stages(in: repo).isEmpty)
        var fake = FinishedWork(path: own.path, repository: repo.path, branch: "own", head: try s.head(own), stage: .merged)
        #expect(throws: SafetyError.protectedPlace) { try s.remover().eraseFinished(fake, .asked, shelf: s.shelf) }
        // The project itself, whatever is said of it.
        fake = FinishedWork(path: repo.path, repository: repo.path, branch: "main", head: try s.head(repo), stage: .merged)
        #expect(throws: SafetyError.notAWorktree) { try s.remover().eraseFinished(fake, .asked, shelf: s.shelf) }
        #expect(s.exists(own) && s.exists(repo))
    }

    @Test func openedOnlyToLookIsNotFinished() throws {
        let s = try Sandbox(), repo = try s.repository(), author = try s.work("theirs", in: repo)
        let look = repo.appending(path: ".claude/worktrees/look")
        try s.git.run(["worktree", "add", "-q", "-b", "look", look.path, "theirs"], in: repo)
        try s.hub([Pull(number: 1, state: .open, head: s.head(author), branch: "theirs"), Pull(number: 2, state: .open, head: s.head(author), branch: "look")])
        #expect(try s.found("theirs", in: repo).stage == .sent)
        #expect(try s.found("look", in: repo).stage == nil)
    }

    @Test func addedOnGitHubAfterwards() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("login", in: repo)
        let unknown = String(repeating: "a", count: 40)
        try s.hub([Pull(number: 1, state: .merged, head: unknown, branch: "login")])
        #expect(try s.found("login", in: repo).stage == nil)
        try s.hub([Pull(number: 1, state: .merged, head: unknown, branch: "login")], commits: [s.head(w), unknown])
        #expect(try s.found("login", in: repo).stage == .merged)
    }

    @Test func gitHubIsNotAskedTwiceAboutTheMerged() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("login", in: repo)
        try s.hub([Pull(number: 1, state: .merged, head: s.head(w), branch: "login")])
        let known = try s.judge.stages(in: repo).compactMap(\.pull), log = s.root.appending(path: "bin/asked")
        try s.fm.removeItem(at: log)
        #expect(try s.judge.stages(in: repo, known: known).first?.stage == .merged)
        #expect(!s.exists(log))
        #expect(GitHub.link(in: s.workspace) == .ready)
    }

    @Test func goesForGoodAndComesBack() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("login", in: repo)
        try "KEY=1".write(to: w.appending(path: ".env"), atomically: true, encoding: .utf8)
        try s.file("secrets/a/key.pem", bytes: 300, in: w)
        try s.fm.createSymbolicLink(atPath: w.path + "/secrets/link", withDestinationPath: "../.env")
        try s.file("node_modules/x/index.js", bytes: 5000, in: w)
        try s.hub([Pull(number: 7, state: .open, head: s.head(w), branch: "login")])
        let gone = try s.remover().eraseFinished(s.found("login", in: repo), .asked, shelf: s.shelf), head = try s.head(repo)
        #expect(!s.exists(w))
        #expect(gone.state == .gone && gone.files.count == 3 && gone.pull == 7 && gone.daysLeft() == 30)
        #expect(try s.git.linkedWorktrees(of: repo).isEmpty)
        #expect(try s.git.run(["branch", "--list", "login"], in: repo).contains("login"))
        #expect((try s.fm.attributesOfItem(atPath: s.shelf.folder.path)[.posixPermissions] as? Int) == 0o700)
        #expect(!s.exists(s.workspace.trashOverride!.appending(path: "login")))

        try s.remover().bringBack(gone, shelf: s.shelf)
        #expect(try String(contentsOf: w.appending(path: ".env"), encoding: .utf8) == "KEY=1")
        #expect(try s.fm.destinationOfSymbolicLink(atPath: w.path + "/secrets/link") == "../.env")
        #expect(s.exists(w.appending(path: "secrets/a/key.pem")) && !s.exists(w.appending(path: "node_modules")))
        #expect(try s.git.run(["branch", "--show-current"], in: w).hasPrefix("login"))
        #expect(try s.head(w) == gone.head && s.head(repo) == head)
        #expect(s.shelf.all().first?.state == .back)
        #expect(throws: SafetyError.missing) { try s.remover().bringBack(s.shelf.all()[0], shelf: s.shelf) }
    }

    @Test func comesBackWithoutItsBranch() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("login", in: repo)
        try s.hub([Pull(number: 7, state: .merged, head: s.head(w), branch: "login")])
        let gone = try s.remover().eraseFinished(s.found("login", in: repo), .asked, shelf: s.shelf)
        try s.git.run(["branch", "-D", "login"], in: repo)
        // Somebody has put a folder of their own there meanwhile.
        try s.file("mine.txt", in: w)
        #expect(throws: SafetyError.placeTaken) { try s.remover().bringBack(gone, shelf: s.shelf) }
        try s.fm.removeItem(at: w)
        try s.remover().bringBack(gone, shelf: s.shelf)
        #expect(try s.head(w) == gone.head)
        #expect(try s.git.run(["branch", "--show-current"], in: w).hasPrefix("login"))
    }

    @Test func aLargeFileFoundNowhereElseIsAskedAbout() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("login", in: repo)
        try s.file("secrets/demo.mov", bytes: 12_000_000, in: w)
        try s.hub([Pull(number: 7, state: .merged, head: s.head(w), branch: "login")])
        let work = s.judge.judge(try s.found("login", in: repo))
        #expect(work.isFinished && work.onlyHere.map(\.path) == ["secrets/demo.mov"])
        #expect(throws: Remover.FinishedError.self) { try s.remover().eraseFinished(work, .asked, shelf: s.shelf) }
        try s.quieten(w, hours: 5)
        #expect(throws: Remover.FinishedError.self) { try s.remover().eraseFinished(work, .merged, evenOnlyHere: true, shelf: s.shelf) }
        #expect(s.exists(w) && s.shelf.all().isEmpty)
        // The same film in the main folder: then it is not the only one, and comes back from there.
        try s.file("secrets/demo.mov", bytes: 12_000_000, in: repo)
        let gone = try s.remover().eraseFinished(s.found("login", in: repo), .merged, shelf: s.shelf)
        #expect(gone.files.isEmpty)
        try s.remover().bringBack(gone, shelf: s.shelf)
        #expect(s.exists(w.appending(path: "secrets/demo.mov")))
    }

    @Test func withoutAQuestionOnlyAfterAQuietHour() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("login", in: repo)
        try s.hub([Pull(number: 7, state: .merged, head: s.head(w), branch: "login")])
        #expect(throws: Remover.FinishedError.notFinished) { try s.remover().eraseFinished(s.found("login", in: repo), .merged, shelf: s.shelf) }
        try s.quieten(w, hours: 0.9)
        #expect(throws: Remover.FinishedError.notFinished) { try s.remover().eraseFinished(s.found("login", in: repo), .merged, shelf: s.shelf) }
        try s.quieten(w, hours: 1.1)
        // Somebody's terminal stands in it.
        let sitter = Sitter(in: w)
        try sitter.sit(); defer { sitter.leave() }
        #expect(s.judge.judge(try s.found("login", in: repo)).stay == .working)
        #expect(throws: Remover.FinishedError.notFinished) { try s.remover().eraseFinished(s.found("login", in: repo), .merged, shelf: s.shelf) }
        sitter.leave()
        _ = try s.remover().eraseFinished(s.found("login", in: repo), .merged, shelf: s.shelf)
        #expect(!s.exists(w))
        // Only sent, not merged: never without a word.
        let other = try s.work("other", in: repo)
        try s.hub([Pull(number: 8, state: .open, head: s.head(other), branch: "other")])
        try s.quieten(other, hours: 9)
        #expect(throws: Remover.FinishedError.notFinished) { try s.remover().eraseFinished(s.found("other", in: repo), .merged, shelf: s.shelf) }
        #expect(s.exists(other))
    }

    @Test func cutInTheMiddle() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("login", in: repo)
        try "KEY=1".write(to: w.appending(path: ".env"), atomically: true, encoding: .utf8)
        try s.hub([Pull(number: 7, state: .merged, head: s.head(w), branch: "login")])
        let (work, own) = s.judge.read(try s.found("login", in: repo))
        // While the files were being laid aside: nothing has happened yet, and somebody has worked in it since.
        _ = try s.shelf.keep(work, OwnFiles(), way: .merged)
        try s.file("new.txt", in: w)
        s.remover().finishLeft(s.shelf)
        #expect(s.exists(w.appending(path: "new.txt")) && s.exists(w.appending(path: ".env")) && s.shelf.all().isEmpty)
        // Moved out of its place, and the last look never came.
        var g = try s.shelf.keep(work, own, way: .merged)
        try s.fm.moveItem(at: w, to: g.aside)
        s.remover().finishLeft(s.shelf)
        #expect(s.exists(w.appending(path: "new.txt")) && !s.exists(g.aside) && s.shelf.all().isEmpty)
        // Its place was taken meanwhile. Neither of the two is lost.
        g = try s.shelf.keep(work, own, way: .merged)
        try s.fm.moveItem(at: w, to: g.aside)
        try s.file("other.txt", in: w)
        s.remover().finishLeft(s.shelf)
        #expect(s.exists(w.appending(path: "other.txt")) && s.exists(g.aside.appending(path: "new.txt")))
        try s.fm.removeItem(at: w)
        s.remover().finishLeft(s.shelf)
        #expect(s.exists(w.appending(path: "new.txt")))
        // After the last look: the rest goes as well, and it can come back.
        g = try s.shelf.keep(work, own, way: .merged)
        try s.fm.moveItem(at: w, to: g.aside)
        (g.state, g.isLeft) = (.gone, true)
        try s.shelf.save(g)
        try s.fm.removeItem(at: g.aside.appending(path: "a.txt"))
        s.remover().finishLeft(s.shelf)
        #expect(!s.exists(w) && !s.exists(g.aside))
        try s.remover().bringBack(g, shelf: s.shelf)
        #expect(s.exists(w.appending(path: ".env")))
    }

    @Test func cutWhileComingBack() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("login", in: repo)
        try "KEY=1".write(to: w.appending(path: ".env"), atomically: true, encoding: .utf8)
        try s.hub([Pull(number: 7, state: .merged, head: s.head(w), branch: "login")])
        var gone = try s.remover().eraseFinished(s.found("login", in: repo), .asked, shelf: s.shelf)
        // Git had opened it, and nobody was left to say so.
        gone.state = .opening
        try s.shelf.save(gone)
        try s.git.run(["worktree", "add", "-q", w.path, "login"], in: repo)
        s.remover().finishLeft(s.shelf)
        #expect(s.exists(w.appending(path: ".env")) && s.shelf.load(gone.id)?.state == .back && s.shelf.load(gone.id)?.owesFiles == false)
        // It was wanted back: without a question it stays, however quiet it is.
        try s.quieten(w, hours: 9)
        #expect(throws: Remover.FinishedError.notFinished) { try s.remover().eraseFinished(s.found("login", in: repo), .merged, shelf: s.shelf) }

        // Git itself was cut off in the middle of its files.
        gone = try s.remover().eraseFinished(s.found("login", in: repo), .asked, shelf: s.shelf)
        gone.state = .opening
        try s.shelf.save(gone)
        try s.git.run(["worktree", "add", "-q", "--no-checkout", "--lock", "--reason", "initializing", w.path, "login"], in: repo)
        let own = URL(filePath: try s.git.run(["rev-parse", "--absolute-git-dir"], in: w).trimmingCharacters(in: .newlines))
        try s.file("index.lock", in: own)
        try s.file("mine.txt", in: w)
        // It may still be at it.
        #expect(throws: SafetyError.inUse) { try s.remover().bringBack(gone, shelf: s.shelf) }
        try s.fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -1000)], ofItemAtPath: own.path + "/locked")
        try s.remover().bringBack(gone, shelf: s.shelf)
        #expect(s.exists(w.appending(path: "a.txt")) && s.exists(w.appending(path: ".env")) && s.exists(w.appending(path: "mine.txt")))
        #expect(try s.git.run(["status", "--porcelain"], in: w) == "?? mine.txt\n")
        #expect(try s.git.linkedWorktrees(of: repo).map(\.locked) == [false])
    }

    @Test func whatCannotBeReadStaysAsItWas() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("login", in: repo), shut = w.appending(path: "secrets/shut")
        try s.file("secrets/shut/a.txt", in: w)
        try s.hub([Pull(number: 7, state: .merged, head: s.head(w), branch: "login")])
        try s.fm.setAttributes([.posixPermissions: 0], ofItemAtPath: shut.path)
        #expect(throws: (any Error).self) { try s.remover().eraseFinished(s.found("login", in: repo), .asked, shelf: s.shelf) }
        try s.fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: shut.path)
        #expect(s.exists(shut.appending(path: "a.txt")) && s.shelf.all().isEmpty)
        #expect(try s.fm.contentsOfDirectory(atPath: w.deletingLastPathComponent().path) == ["login"])
    }

    @Test func aYesIsOnlyForTheFilesItNamed() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("login", in: repo)
        try s.file("secrets/demo.mov", bytes: 12_000_000, in: w)
        try s.hub([Pull(number: 7, state: .merged, head: s.head(w), branch: "login")])
        let asked = s.judge.judge(try s.found("login", in: repo))
        try #require(asked.isFinished && asked.onlyHere.map(\.path) == ["secrets/demo.mov"])
        let new = try s.file("secrets/data.db", bytes: 13_000_000, in: w)
        let refusal = #expect(throws: Remover.FinishedError.self) { try s.remover().eraseFinished(asked, .asked, evenOnlyHere: true, shelf: s.shelf) }
        guard case .onlyHere(let files) = refusal else { Issue.record("\(String(describing: refusal))"); return }
        #expect(files.map(\.path) == ["secrets/data.db", "secrets/demo.mov"] && s.exists(new))
        try s.fm.removeItem(at: new)
        _ = try s.remover().eraseFinished(asked, .asked, evenOnlyHere: true, shelf: s.shelf)
        #expect(!s.exists(w))
    }

    /// The same name and the same size, and something else in it. One file, and a folder of many.
    @Test(arguments: [["demo.mov"], ["0.png", "1.png", "2.png"]]) func aYesEndsWhenSomethingIsWrittenIntoIt(_ names: [String]) throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("login", in: repo)
        for n in names { try s.file("secrets/" + n, bytes: names.count == 1 ? 12_000_000 : 8_000_000, in: w) }
        try s.hub([Pull(number: 7, state: .merged, head: s.head(w), branch: "login")])
        // The question and its answer go from one program to the other as text.
        func ask() throws -> FinishedWork { try JSONDecoder().decode(FinishedWork.self, from: JSONEncoder().encode(s.judge.judge(try s.found("login", in: repo)))) }
        let asked = try ask(), last = w.appending(path: "secrets/" + names.last!)
        try #require(asked.isFinished && asked.onlyHere.map(\.path) == [names.count == 1 ? "secrets/demo.mov" : "secrets"])
        let pen = try FileHandle(forUpdating: last)
        try pen.write(contentsOf: Data("an hour of work".utf8))
        try pen.close()
        let refusal = #expect(throws: Remover.FinishedError.self) { try s.remover().eraseFinished(asked, .asked, evenOnlyHere: true, shelf: s.shelf) }
        guard case .onlyHere(let files) = refusal else { Issue.record("\(String(describing: refusal))"); return }
        #expect(files.map(\.size) == asked.onlyHere.map(\.size) && s.exists(last) && s.shelf.all().isEmpty)
        // Asked anew. Whoever only looks at it meanwhile changes nothing.
        let again = try ask()
        _ = try Data(contentsOf: last)
        _ = try s.remover().eraseFinished(again, .asked, evenOnlyHere: true, shelf: s.shelf)
        #expect(!s.exists(w))
    }

    @Test func whatGitDoesNotMention() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("login", in: repo)
        try s.hub([Pull(number: 7, state: .merged, head: s.head(w), branch: "login")])
        let work = try s.found("login", in: repo), tracked = try #require(try s.git.run(["ls-files"], in: w).split(separator: "\n").first.map(String.init))
        let before = try Data(contentsOf: w.appending(path: tracked))
        for mark in ["skip-worktree", "assume-unchanged"] {
            try s.git.run(["update-index", "--" + mark, tracked], in: w)
            #expect(s.judge.judge(work).isFinished)
            try "changed".write(to: w.appending(path: tracked), atomically: true, encoding: .utf8)
            #expect(s.judge.judge(work).stay == .unsaved(1))
            try before.write(to: w.appending(path: tracked))
            try s.git.run(["update-index", "--no-" + mark, tracked], in: w)
        }
        // A link that was replaced by a real file.
        try s.fm.createSymbolicLink(atPath: w.path + "/link", withDestinationPath: "a.txt")
        try s.git.run(["add", "link"], in: w); try s.commit(in: w)
        try s.hub([Pull(number: 7, state: .merged, head: s.head(w), branch: "login")])
        try s.git.run(["update-index", "--skip-worktree", "link"], in: w)
        let linked = try s.found("login", in: repo)
        #expect(s.judge.judge(linked).isFinished)
        try s.fm.removeItem(at: w.appending(path: "link"))
        try s.file("link", in: w)
        #expect(s.judge.judge(linked).stay == .unsaved(1))
        try s.fm.removeItem(at: w.appending(path: "link"))
        try s.fm.createSymbolicLink(atPath: w.path + "/link", withDestinationPath: "a.txt")
        // What a submodule was told to look past.
        let lib = s.root.appending(path: "lib")
        try "x".write(to: s.file("x.txt", in: lib), atomically: true, encoding: .utf8)
        try ".env\n".write(to: lib.appending(path: ".gitignore"), atomically: true, encoding: .utf8)
        try s.git.run(["init", "-q", "-b", "main"], in: lib)
        try s.git.run(["-c", "user.name=T", "-c", "user.email=t@example.com", "commit", "-qm", "one", "--allow-empty"], in: lib)
        try s.git.run(["add", "."], in: lib)
        try s.git.run(["-c", "user.name=T", "-c", "user.email=t@example.com", "commit", "-qm", "two"], in: lib)
        try s.git.run(["-c", "protocol.file.allow=always", "submodule", "--quiet", "add", lib.path, "lib"], in: w)
        try s.commit(in: w)
        try s.file("lib/.env", in: w)
        try s.hub([Pull(number: 7, state: .merged, head: s.head(w), branch: "login")])
        let (now, own) = s.judge.read(try s.found("login", in: repo))
        #expect(now.isFinished && own.small.map(\.path) == ["lib/.env"])
    }

    @Test func theShelfForgets() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.work("login", in: repo)
        try s.file(".env", in: w)
        try s.hub([Pull(number: 7, state: .merged, head: s.head(w), branch: "login")])
        let gone = try s.remover().eraseFinished(s.found("login", in: repo), .asked, shelf: s.shelf)
        s.shelf.forgetOld(now: Date(timeIntervalSinceNow: 29 * 86_400))
        #expect(s.shelf.all().count == 1)
        s.shelf.forgetFiles()
        #expect(s.shelf.all().first?.files.isEmpty == true)
        try s.remover().bringBack(gone, shelf: s.shelf)
        #expect(s.exists(w))
        s.shelf.forgetOld(now: Date(timeIntervalSinceNow: 30 * 86_400))
        #expect(s.shelf.all().isEmpty)
    }

    @Test func whatToolsMakeIsNotKept() throws {
        let s = try Sandbox(), repo = try s.repository(), w = try s.worktree("net", in: repo)
        try "bin/\nobj/\nart/\n*.log\n.env\n".write(to: w.appending(path: ".gitignore"), atomically: true, encoding: .utf8)
        try s.file("api/api.csproj", in: w)
        try s.file("api/bin/Debug/api.dll", bytes: 30_000_000, in: w); try s.file("api/bin/Debug/app.db", in: w); try s.file("api/obj/x.json", in: w); try s.file("run.log", in: w)
        for i in 0..<3 { try s.file("art/\(i).png", bytes: 8_000_000, in: w) }
        let own = try OwnFiles.read(w, repository: repo, git: s.git)
        #expect(own.small.map(\.path) == ["api/bin/Debug/app.db"])
        #expect(own.onlyHere.map(\.path) == ["art"])
    }

    // MARK: Sizes

    @Test func copiesShareTheirBlocks() async throws {
        let s = try Sandbox(), one = s.root.appending(path: "one"), two = s.root.appending(path: "two"), outside = s.root.appending(path: "outside")
        let a = try s.file("lib.bin", bytes: 4_000_000, in: one)
        try s.file("own.bin", bytes: 1_000_000, in: one)
        try s.fm.createDirectory(at: two, withIntermediateDirectories: true)
        try s.fm.createDirectory(at: outside, withIntermediateDirectories: true)
        #expect(clonefile(a.path, two.path + "/lib.bin", 0) == 0)
        sync()
        var both = try await TogetherSize.measure([one, two])
        #expect((900_000...1_200_000).contains(both.freed([one.path])))
        #expect(both.freed([two.path]) < 200_000)
        #expect((4_900_000...5_300_000).contains(both.freed([one.path, two.path])))
        #expect((3_900_000...4_200_000).contains(both.shared([one.path, two.path])))
        // A third copy somewhere else holds on to the blocks.
        #expect(clonefile(a.path, outside.path + "/lib.bin", 0) == 0)
        both = try await TogetherSize.measure([one, two])
        #expect(both.shared([one.path, two.path]) == 0)
        // Two names of one file in the same folder are one file.
        let alone = try s.file("x/a", bytes: 2_000_000, in: s.root)
        try s.fm.linkItem(at: alone, to: alone.deletingLastPathComponent().appending(path: "b"))
        let x = try await TogetherSize.measure([alone.deletingLastPathComponent()])
        #expect((1_900_000...2_200_000).contains(x.freed([alone.deletingLastPathComponent().path])))
    }

    // MARK: When to speak

    private let gb: Int64 = 1_000_000_000

    @Test func saysItOnce() {
        var r = RoomRule()
        let t = Date(timeIntervalSince1970: 1_800_000_000)
        func at(_ hours: Double) -> Date { t.addingTimeInterval(hours * 3600) }
        #expect(r.word(free: 20 * gb, limit: 15 * gb, now: at(0)) == nil)
        #expect(r.word(free: 14 * gb, limit: 15 * gb, now: at(30)) == .low)
        // Nothing was shown, because there was nothing to offer: it is still due.
        #expect(r.word(free: 14 * gb, limit: 15 * gb, now: at(31)) == .low)
        r.said(.low, free: 14 * gb)
        #expect(r.word(free: 13 * gb, limit: 15 * gb, now: at(40)) == nil)
        #expect(r.word(free: 11 * gb, limit: 15 * gb, now: at(50)) == .low)
        r.said(.low, free: 11 * gb)
        #expect(r.word(free: 9 * gb, limit: 15 * gb, now: at(60)) == nil)
        #expect(r.word(free: 4_600_000_000, limit: 15 * gb, now: at(70)) == .tight)
        r.said(.tight, free: 4_600_000_000)
        #expect(r.word(free: 4 * gb, limit: 15 * gb, now: at(80)) == nil)
        #expect(r.word(free: 22 * gb, limit: 15 * gb, now: at(90)) == nil)
        #expect(r.word(free: 14 * gb, limit: 15 * gb, now: at(100)) == .low)
    }

    @Test func warnsEarlierWhenItGoesFast() {
        var r = RoomRule()
        let t = Date(timeIntervalSince1970: 1_800_000_000)
        #expect(r.word(free: 25 * gb, limit: 15 * gb, now: t) == nil)
        #expect(r.word(free: 22 * gb, limit: 15 * gb, now: t.addingTimeInterval(1500)) == nil)
        #expect(r.word(free: 19 * gb, limit: 15 * gb, now: t.addingTimeInterval(3000)) == .fast(lost: 6 * gb))
        r.said(.fast(lost: 6 * gb), free: 19 * gb)
        #expect(r.word(free: 18 * gb, limit: 15 * gb, now: t.addingTimeInterval(3300)) == nil)
        #expect(r.word(free: 14 * gb, limit: 15 * gb, now: t.addingTimeInterval(3600)) == .low)
        // The same loss with plenty left is nobody's business.
        var rich = RoomRule()
        _ = rich.word(free: 60 * gb, limit: 15 * gb, now: t)
        #expect(rich.word(free: 50 * gb, limit: 15 * gb, now: t.addingTimeInterval(3000)) == nil)
    }

    private func work(_ name: String, _ stage: FinishedWork.Stage, touched: Double = 0) -> FinishedWork {
        var w = FinishedWork(path: "/r/.claude/worktrees/\(name)", repository: "/r", branch: name, head: "a", stage: stage)
        w.lastTouched = Date(timeIntervalSince1970: touched)
        return w
    }

    @Test func offersAsFewAsWillDo() {
        let a = work("a", .merged, touched: 5), b = work("b", .merged, touched: 1), c = work("c", .sent), sizes = TogetherSize(own: [a.path: 3 * gb, b.path: gb, c.path: 9 * gb])
        #expect(RoomPlan([a, b, c], sizes: sizes, goal: 2 * gb).chosen == [a.path])
        #expect(RoomPlan([a, b, c], sizes: sizes, goal: 4 * gb).chosen == [a.path, b.path])
        #expect(RoomPlan([c, b, a], sizes: sizes, goal: 4 * gb).all.map(\.name) == ["b", "a", "c"])
        let all = RoomPlan([a, b, c], sizes: sizes, goal: 20 * gb)
        #expect(all.chosen.count == 3 && all.missing == 7 * gb)
        #expect(RoomRule.goal(free: 13 * gb, limit: 15 * gb) == 7 * gb)
    }

    @Test func asksOnceAndOnceMoreWhenMerged() {
        var book = AskBook()
        let sent = work("a", .sent), merged = work("a", .merged)
        #expect(book.isDue(sent))
        book.asked(sent)
        #expect(!book.isDue(sent) && book.isWaiting(sent))
        book.refused(sent)
        #expect(!book.isDue(sent) && !book.isWaiting(sent) && book.isDue(merged))
        book.asked(merged); book.refused(merged)
        #expect(!book.isDue(merged))
        book.forget(exceptFor: [])
        #expect(book.isDue(sent))
    }

    // MARK: Who is inside

    @Test func aRestingAgentIsNoWork() {
        typealias One = Programs.One
        let shell = One(pid: 10, parent: 1, folder: "/w", began: 0, name: "/bin/zsh"), agent = One(pid: 11, parent: 10, folder: "/w", began: 100, name: "/x/claude", isAgent: true)
        let helper = One(pid: 12, parent: 11, folder: "/w", began: 101, name: "/x/node"), server = One(pid: 13, parent: 11, folder: "/w", began: 900, name: "/x/node"), editor = One(pid: 14, parent: 1, folder: "/w", began: 0, name: "/x/vim")
        #expect(Programs.presence([], isOver: nil, quiet: 0) == .nobody)
        #expect(Programs.presence([shell], isOver: nil, quiet: 0) == .resting)
        #expect(Programs.presence([shell, agent, helper], isOver: true, quiet: 0) == .resting)
        #expect(Programs.presence([shell, agent, helper], isOver: false, quiet: 60) == .working)
        #expect(Programs.presence([agent], isOver: nil, quiet: 60) == .working)
        #expect(Programs.presence([agent], isOver: nil, quiet: 130) == .resting)
        #expect(Programs.presence([shell, agent, server], isOver: true, quiet: 5000) == .working)
        #expect(Programs.presence([editor], isOver: nil, quiet: 5000) == .working)
    }

    @Test func theLastWord() {
        func over(_ lines: String...) -> Bool? { LastWord.isOver(Data(lines.joined(separator: "\n").utf8)) }
        #expect(over(#"{"type":"user","message":{}}"#, #"{"type":"assistant","message":{"stop_reason":"end_turn"}}"#, #"{"type":"pr-link"}"#) == true)
        #expect(over(#"{"type":"assistant","message":{"stop_reason":"tool_use"}}"#) == false)
        #expect(over(#"{"type":"assistant","message":{"stop_reason":"end_turn"}}"#, #"{"type":"user","message":{}}"#) == false)
        #expect(over(#"{"type":"assistant","message":{"stop_reason":"tool_use"}}"#, #"{"type":"assistant","isSidechain":true,"message":{"stop_reason":"end_turn"}}"#) == false)
        #expect(over("not json") == nil)
    }

    @Test func addressesOfProjects() {
        for a in ["https://github.com/a/b.git", "git@github.com:a/b.git", "ssh://git@github.com:22/a/b", "https://x@github.com/a/b"] { #expect(GitHub.name(of: a) == "github.com/a/b") }
        #expect(GitHub.name(of: "/Users/x/server.git") == nil)
    }
}

/// The desk does the same through one door, the way both programs use it.
@Suite struct FinishedDeskTests {
    private func desk(_ s: Sandbox) throws -> FinishedDesk { let d = FinishedDesk(s.workspace, id: "test", runningApps: { [] }); return try #require(d) }

    @Test func fromTheLookToTheWayBack() async throws {
        let s = try Sandbox(), repo = try s.repository(), a = try s.work("a", in: repo), b = try s.work("b", in: repo), c = try s.work("c", in: repo)
        try s.file("node_modules/x.bin", bytes: 6_000_000, in: a); try s.file(".env", in: a); try s.file("node_modules/x.bin", bytes: 4_000_000, in: b)
        try s.file("new.txt", in: c)
        try s.hub([Pull(number: 1, state: .merged, head: s.head(a), branch: "a"), Pull(number: 2, state: .open, head: s.head(b), branch: "b"), Pull(number: 3, state: .open, head: s.head(c), branch: "c")])
        for w in [a, b] { try s.quieten(w, hours: 2) }
        let desk = try desk(s), look = await desk.look([repo])
        #expect(Set(look.works.filter { $0.stage != nil }.map(\.name)) == ["a", "b", "c"] && look.silent.isEmpty)
        let offer = await desk.room(look.works, goal: 1_000_000)
        #expect(Set(offer.works.map(\.name)) == ["a", "b"] && offer.chosen.count == 1 && offer.caches.isEmpty)
        // The one with unsaved work stays, and does not hold back the others.
        var steps: [Int] = []
        let out = await desk.erase(FinishedOrder(look.works, .listed)) { steps.append($0) }
        #expect(steps == Array(1...look.works.count))
        #expect(Set(out.gone.map(\.name)) == ["a", "b"] && out.failed.keys.sorted() == ["c"] && out.erased >= 10_000_000)
        #expect(!s.exists(a) && !s.exists(b) && s.exists(c))
        #expect(desk.bringBack(out.gone.map(\.id)).failed.isEmpty)
        #expect(s.exists(a.appending(path: ".env")) && s.exists(b))
        // Brought back, it is left alone until somebody works in it again.
        let again = await desk.look([repo], known: look.pulls)
        let back = try #require(again.works.first { $0.name == "a" })
        var book = AskBook()
        book.cameBack(out.gone.first { $0.name == "a" }!)
        #expect(!back.hasBegun && book.isBack(back) && book.isKept(back) && !book.isDue(back))
        try s.commit(in: a)
        var on = back
        let listed = try s.git.linkedWorktrees(of: repo).first { $0.path == back.path }
        on.hasBegun = FinishedJudge.hasBegun(try #require(listed))
        #expect(on.hasBegun && !book.isBack(on) && book.isDue(on))
    }

    @Test func withoutGitHubOnlyInAList() async throws {
        let s = try Sandbox(), repo = try s.repository(), sent = try s.work("sent", in: repo), alone = try s.worktree("alone", in: repo)
        try s.commit(in: alone)
        try s.quieten(sent, hours: 5)
        let desk = try desk(s), look = await desk.look([repo])
        #expect(desk.github == nil && look.silent.isEmpty)
        let w = try #require(look.works.first { $0.name == "sent" }), judged = await desk.judged([w])
        #expect(w.stage == .sent && w.pull == nil && look.works.first { $0.name == "alone" }?.stage == nil)
        #expect(FinishedWay.listed.allows(judged[0]) && !FinishedWay.always.allows(judged[0]) && !FinishedWay.asked.allows(judged[0]) && !FinishedWay.mayAsk(judged[0]))
    }

    @Test func onlyWhatMovesABranchIsHeard() {
        #expect(["/p/.git", "/p/.git/worktrees/a", "/p/.git/worktrees/a/HEAD", "/p/.git/worktrees/a/logs/HEAD"].allSatisfy { RepoEvents.kind($0) == .local })
        #expect(["/p/.git/refs/remotes/origin/b", "/p/.git/logs/refs/remotes/origin/b", "/p/.git/packed-refs"].allSatisfy { RepoEvents.kind($0) == .server })
        #expect(["/p/.git/objects/ab", "/p/.git/worktrees/a/index", "/p/.git/worktrees/a/HEAD.lock", "/p/.git/refs/heads/b", "/p/src"].allSatisfy { RepoEvents.kind($0) == nil })
    }
}
