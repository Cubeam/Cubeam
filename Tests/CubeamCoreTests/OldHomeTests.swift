import Foundation
import Testing
@testable import CubeamCore

/// The app of 0.23.0 and older kept its things under another identifier. Nobody may lose them.
struct OldHomeTests {
    private func home() throws -> URL {
        let root = FileManager.default.temporaryDirectory.appending(path: "cubeam-old-home-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        return root
    }
    private func put(_ text: String, _ url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: url)
    }
    private func read(_ url: URL) -> String? { (try? Data(contentsOf: url)).map { String(decoding: $0, as: UTF8.self) } }
    private func exists(_ url: URL) -> Bool { FileManager.default.fileExists(atPath: url.path) }

    @Test func everyCopyKnowsWhatItWasCalled() {
        #expect(OldName.id(before: "uz.cubeam.app") == "uz.chinni.app" && OldName.id(before: "uz.cubeam.sinov") == "uz.chinni.sinov")
        #expect(OldName.id(before: "uz.chinni.app") == nil && OldName.id(before: "com.example.app") == nil)
        #expect(OwnID.isOwn("uz.cubeam.app.menu") && OwnID.isOwn("uz.chinni.app") && !OwnID.isOwn("uz.cubeamx.app"))
    }

    @Test func settingsComeAlongButNotWhereTheOldOneStood() {
        let new = OldHome.settings(["language": "uz", "bar.login": true, "bar.place": "/Applications/Chinni.app", "bar.version": "0.23.0 /Applications/Chinni.app", "watch.place": "/Applications/Chinni.app",
                                    "watch.filling": true, "access.asked": true, "access.hidden": true, "NSStatusItem Preferred Position Chinni": 312, "disk.history": [1, 2]])
        #expect(Set(new.keys) == ["language", "bar.login", "watch.filling", "NSStatusItem Preferred Position Cubeam", "disk.history"])
        #expect(new["bar.login"] as? Bool == true && new["NSStatusItem Preferred Position Cubeam"] as? Int == 312 && new["disk.history"] as? [Int] == [1, 2])
    }

    @Test func recordsMoveAsTheyAre() throws {
        let root = try home(), old = root.appending(path: "old"), new = root.appending(path: "new")
        defer { try? FileManager.default.removeItem(at: root) }
        try put("months", old.appending(path: "diary")); try put("", old.appending(path: "diary.lock")); try put("work", old.appending(path: "worktrees/A/file"))
        // A program that is still at work goes on holding its lock.
        let lock = open(old.appending(path: "diary.lock").path, O_RDWR)
        defer { close(lock) }
        #expect(flock(lock, LOCK_EX | LOCK_NB) == 0)
        try OldHome.bring(old, to: new)
        #expect(read(new.appending(path: "diary")) == "months" && read(new.appending(path: "worktrees/A/file")) == "work" && !exists(old))
        let second = open(new.appending(path: "diary.lock").path, O_RDWR)
        defer { close(second) }
        #expect(flock(second, LOCK_EX | LOCK_NB) != 0)
        // Nothing left to bring is no mistake.
        try OldHome.bring(old, to: new)
        #expect(read(new.appending(path: "diary")) == "months")
    }

    @Test func whatIsThereAlreadyIsJoined() throws {
        let root = try home(), old = root.appending(path: "old"), new = root.appending(path: "new")
        defer { try? FileManager.default.removeItem(at: root) }
        try put("months", old.appending(path: "diary")); try put("a", old.appending(path: "worktrees/A/file")); try put("facts", old.appending(path: "origin/facts"))
        try put("minutes", new.appending(path: "diary")); try put("b", new.appending(path: "worktrees/B/file")); try put("net", new.appending(path: "networks"))
        try OldHome.bring(old, to: new)
        #expect(read(new.appending(path: "diary")) == "months" && read(new.appending(path: "networks")) == "net" && read(new.appending(path: "origin/facts")) == "facts")
        #expect(read(new.appending(path: "worktrees/A/file")) == "a" && read(new.appending(path: "worktrees/B/file")) == "b" && !exists(old))
    }

    @Test func theFileTakesItsRightName() throws {
        let root = try home(), old = root.appending(path: "Chinni.app"), new = root.appending(path: "Cubeam.app")
        defer { try? FileManager.default.removeItem(at: root) }
        try put("1", old.appending(path: "x"))
        #expect(OldHome.rightName(old).path == new.path && read(new.appending(path: "x")) == "1" && !exists(old))
        #expect(OldHome.rightName(new).path == new.path)
        // Another copy has the name already: neither is touched.
        try put("2", old.appending(path: "x"))
        #expect(OldHome.rightName(old).path == old.path && read(new.appending(path: "x")) == "1" && read(old.appending(path: "x")) == "2")
        // A name the person gave stays.
        #expect(OldHome.rightName(root.appending(path: "Tozalagich.app")).lastPathComponent == "Tozalagich.app")
    }
}
