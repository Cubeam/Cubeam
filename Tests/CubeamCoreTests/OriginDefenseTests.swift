import Foundation
import Testing
@testable import CubeamCore

/// The other side: told only which program goes, it has to find who would miss the place.
@Suite struct OriginDefenseTests {
    private let paint = Town.app("com.fakemaker.paint", "Fakepaint"), code = Town.other("com.fakeother.code", "Fakecode")
    private var both: [OriginFacts.Unit] { Town.usual("com.fakemaker.paint", "m1") + Town.usual("com.fakeother.code", "m2", [5, 41, 77]) }
    private let place = "Library/Application Support/Zzplace"
    private func objection(_ units: [OriginFacts.Unit], going id: String = "com.fakemaker.paint", _ see: (inout OriginWitness) -> Void) -> OriginObjection? {
        var w = OriginWitness(); w.files = 10; w.read = 10; see(&w)
        return OriginJudge(Town([paint, code], both + units).facts).objection(to: Town.home + "/" + place, going: id, seen: w)
    }

    @Test func nobodySpeaksUpForWhatIsReallyLeft() {
        let u = Town.unit(place, [0, 30], "m1")
        #expect((objection([u]) { $0.marks = ["m1": 10]; $0.named = ["com.fakemaker.paint": 3] }?.bits ?? 0) < OriginObjection.doubts)
        #expect((objection([u]) { _ in }?.bits ?? 0) < OriginObjection.doubts)
    }
    @Test func itsFilesNameAnotherProgram() throws {
        let u = Town.unit(place, [0, 30], "m1")
        let o = try #require(objection([u]) { $0.named = ["com.fakeother.code": 6, "com.fakemaker.paint": 1] })
        #expect(o.bits >= OriginObjection.keeps && o.who?.id == "com.fakeother.code" && o.reasons == [.named])
        // One that is named less often than the one that goes is only mentioned.
        #expect((objection([u]) { $0.named = ["com.fakeother.code": 1, "com.fakemaker.paint": 6] }?.bits ?? 0) < OriginObjection.doubts)
    }
    @Test func itsFilesCarryAnothersMarks() throws {
        let o = try #require(objection([Town.unit(place, [0, 30], "m1")]) { $0.marks = ["m2": 8, "m1": 2] })
        #expect(o.who?.id == "com.fakeother.code" && o.reasons == [.marked] && o.bits > 1)
    }
    @Test func aProgramIsAtWorkInIt() throws {
        let u = Town.unit(place, [0, 30], "m1")
        let tool = try #require(objection([u]) { $0.atWork = [["/opt/homebrew/bin/zzserver", "/bin/zsh"]] })
        #expect(tool.bits >= OriginObjection.keeps && tool.reasons == [.atWork] && tool.who?.id == "zzserver")
        // Started by an app, it works for that app.
        #expect(objection([u]) { $0.atWork = [["/opt/homebrew/bin/node", "/bin/zsh", "/Applications/Fakecode.app/Contents/MacOS/x"]] }?.who?.id == "com.fakeother.code")
        #expect((objection([u]) { $0.atWork = [["/Applications/Fakepaint.app/Contents/MacOS/x"]] }?.bits ?? 0) < OriginObjection.doubts)
    }
    @Test func aPartGoesByAnothersName() throws {
        let o = try #require(objection([Town.unit(place, [0, 30], "m1", Town.parts(("Fakepaint", [0], "m1"), ("Fakecode", [5], nil)))]) { _ in })
        #expect(o.bits >= OriginObjection.keeps && o.who?.id == "com.fakeother.code" && o.reasons == [.partNamed])
    }
    @Test func anothersSettingsLeadHere() throws {
        var settings = Town.usual("com.fakeother.code", "m2", [5, 41, 77])[0]; settings.path += ".helper"; settings.pointsAt = [place + "/data"]
        let o = try #require(objection([Town.unit(place, [0, 30], "m1"), settings]) { _ in })
        #expect(o.bits >= OriginObjection.keeps && o.who?.id == "com.fakeother.code" && o.reasons == [.pointedAt])
    }
    /// macOS writes down which programs asked it for a right: that is about the program that goes, nobody else needs the place.
    @Test func whatMacOSWroteDownAboutItIsNoObjection() {
        let u = Town.unit(place, [0, 30], "m1")
        func says(_ path: String) -> Double { objection([u, Town.unit(path, [7], file: true) { $0.pointsAt = [place + "/Fakepaint.app"] }]) { _ in }?.bits ?? 0 }
        for path in ["/Library/Preferences/com.apple.networkextension.plist", "Library/Preferences/com.apple.universalaccess.plist", "Library/Preferences/com.apple.universalaccessAuthWarning.plist",
                     "Library/Preferences/ByHost/com.apple.settings.storage.43A16679-0000-0000-0000-000000000000.plist"] { #expect(says(path) < OriginObjection.doubts, "\(path)") }
        // What the person put on the desktop or in the Dock, and a file that only goes by such a name, still speak up.
        for path in ["Library/Preferences/com.apple.dock.plist", "Library/Preferences/com.apple.wallpaper.plist", "Library/Zzother/com.apple.networkextension.plist", "Library/Preferences/com.apple.universalaccess.zz.plist"] {
            #expect(says(path) >= OriginObjection.doubts, "\(path)")
        }
    }
    /// The paper it left in a browser's folder leads to it: that is nobody else who needs it, and it goes too.
    @Test func itsOwnNoteToABrowser() throws {
        let notes = "Library/Application Support/Zzbrowser/NativeMessagingHosts/", u = Town.unit(place, [0, 30], "m1")
        func note(_ name: String, _ to: String) -> OriginFacts.Unit { Town.unit(notes + name, [7], file: true) { $0.pointsAt = [to] } }
        #expect((objection([u, note("com.fakes.meeting.json", place + "/host")]) { _ in }?.bits ?? 0) < OriginObjection.doubts)
        #expect((objection([u, Town.unit("Library/Zzother/list.json", [7], file: true) { $0.pointsAt = [place + "/host"] }]) { _ in }?.bits ?? 0) >= OriginObjection.doubts)
        let t = Town([paint, code], both + [note("com.fakes.meeting.json", "Library/Application Support/\(paint.id)/host"), note("com.fakes.two.json", "Library/Zznobody")])
        t.check(notes + "com.fakes.meeting.json", "app:\(paint.id)"); t.check(notes + "com.fakes.two.json", "unknown", "kept")
    }
    /// A browser leaves a clone of itself at every start, in a folder of macOS that has no name.
    @Test func aBrowsersClonesOfItselfAreIts() {
        let x = "/private/var/folders/zz/zzzz/X/"
        Town([paint, code], both + [Town.unit(x + paint.id + ".code_sign_clone", [7])]).check(x + paint.id + ".code_sign_clone", "app:\(paint.id)")
        // Another program of the same maker is signed by the same hand, and needs nothing of it (Google Drive and Chrome).
        let sister = Town.app("com.fakemaker.drive", "Fakedrive"), signed = Town.unit(x + paint.id + ".code_sign_clone", [7]) { $0.signers = ["AAAAAAAAAA", "AAAAAAAAAA/\(paint.id)"] }
        let judge = OriginJudge(Town([paint, code, sister], both + Town.usual(sister.id, "m3", [9, 50]) + [signed]).facts)
        #expect((judge.objection(to: signed.path, going: paint.id, seen: OriginWitness())?.bits ?? 0) < OriginObjection.doubts)
        #expect((judge.objection(to: signed.path, going: sister.id, seen: OriginWitness())?.bits ?? 0) >= OriginObjection.doubts)
        guard let place = OriginPlaces.all(in: .live, isLive: true).first(where: { $0.folder == "X" })?.url else { Issue.record("no such place"); return }
        #expect(OriginPlaces.holds(place.appending(path: "com.zz.sinov.code_sign_clone/a"), in: .live) && !OriginPlaces.holds(place.appending(path: "com.zz.sinov/a"), in: .live) && !OriginPlaces.holds(place, in: .live))
    }
    /// The engine of Safari keeps pictures for an app under both names.
    @Test func whatSafarisEngineKeepsForIt() {
        let c = "/private/var/folders/zz/zzzz/C/", at = "com.apple.WebKit.GPU+"
        let t = Town([paint, code], both + [Town.unit(c + at + paint.id, [7]), Town.unit(c + "com.apple.WebKit.GPU", [7])])
        t.check(c + at + paint.id, "app:\(paint.id)"); t.check(c + "com.apple.WebKit.GPU", "macOS")
        // One place the guard refuses would hold back the whole row (Spotify and IINA in the exam).
        let w = Workspace(home: URL(filePath: "/Users/zz"), applicationFolders: []), caches = "/Users/zz/Library/Caches/"
        for (n, may) in [(at + paint.id, true), (at + "com.apple.Safari", false), (at, false), ("com.apple.WebKit.GPU", false), ("com.apple.Safari", false), (paint.id, true)] { #expect(OriginPlaces.holds(URL(filePath: caches + n), in: w) == may, "\(n)") }
    }
    /// Two programs of one name: what the gone one brought, the other one does not miss.
    @Test func anotherOfTheSameName() throws {
        let twin = Town.other("com.fakeother.paintdesktop", "Fakepaint Desktop", names: ["fakepaint"]), u = Town.unit(place, [0, 30], "m1")
        var w = OriginWitness(); w.files = 10; w.read = 10; w.agents = ["Fakepaint": 9]
        let judge = OriginJudge(Town([paint, twin], Town.usual(paint.id, "m1") + Town.usual(twin.id, "m2", [5, 41, 77]) + [u]).facts)
        #expect((judge.objection(to: Town.home + "/" + place, going: paint.id, seen: w)?.bits ?? 0) < OriginObjection.doubts)
        w.agents = ["Fakecode": 9]
        let other = OriginJudge(Town([paint, code], both + [u]).facts).objection(to: Town.home + "/" + place, going: paint.id, seen: w); #expect(other?.reasons == [.brought] && other!.bits >= OriginObjection.doubts)
    }
    @Test func whatIsThePersonsOwnStays() throws {
        let u = Town.unit(place, [0, 30], "m1")
        for see in [{ $0.secrets = ["id_ed25519"] }, { $0.works = ["wedding.psd"] }, { $0.repositories = ["x"] }, { $0.isUnreadable = true }] as [(inout OriginWitness) -> Void] {
            let o = try #require(objection([u], see)); #expect(o.bits >= OriginObjection.keeps && o.who == nil)
        }
    }
    @Test func aPlaceThatOutlivedItsProgram() throws {
        let day = Town.start / 86_400, gone = Town.usual("com.fakegone.windy", "m5").map { var u = $0; u.days = [day]; return u }
        var w = OriginWitness(); w.files = 9; w.days = [day: 1, day + 40: 8]
        let judge = OriginJudge(Town([paint], Town.usual(paint.id, "m1", [200, 230, 290]) + gone + [Town.unit(place, [0, 30], "m5")]).facts)
        let o = try #require(judge.objection(to: Town.home + "/" + place, going: "com.fakegone.windy", seen: w))
        #expect(o.bits >= OriginObjection.keeps && o.reasons == [.aliveAfter])
        w.days = [day: 9]
        #expect((judge.objection(to: Town.home + "/" + place, going: "com.fakegone.windy", seen: w)?.bits ?? 0) < OriginObjection.doubts)
    }

    @Test func whatTheWitnessSees() throws {
        let s = try Sandbox(), names = OriginWitness.Names([("com.foo.bar", ["com.foo.bar", "/Foo Bar.app"]), ("com.zoo.aaa", ["com.zoo.aaa"]), ("com.zoo.bbb", ["com.zoo.bbb"]), ("com.zoo.ccc", ["com.zoo.ccc"])])
        let root = s.workspace.home.appending(path: "Library/Application Support/Zz")
        func write(_ name: String, _ data: Data) throws { try s.file("Library/Application Support/Zz/" + name); try data.write(to: root.appending(path: name)) }
        try write("a.json", Data(#"{"by":"Com.Foo.Bar.helper"}"#.utf8))
        try write("wide.bin", "opened /Applications/Foo Bar.app again and again, as it was before; opened once more by the same program, over and over until the end of the day, and then the same thing again on the next one, from the morning on, until nobody asked for it any more. And so on, and on, and on.".data(using: .utf16LittleEndian)!)
        try write("list.txt", Data("com.foo.bar com.zoo.aaa com.zoo.bbb com.zoo.ccc".utf8))
        try write("public.pem", Data("-----BEGIN CERTIFICATE-----".utf8))
        try write("deep/er/plain.txt", Data("nothing".utf8))
        var w = OriginWitness.read(root.path, names: names)
        #expect(w.files == 5 && w.read == 5 && w.named == ["com.foo.bar": 2] && w.secrets.isEmpty && w.works.isEmpty && w.repositories.isEmpty && !w.isUnreadable)
        // A password manager that stays has left its note in a browser that is gone (Bitwarden and Brave in the exam).
        try write("NativeMessagingHosts/com.zoo.aaa.json", Data(#"{"path":"/Applications/x","name":"com.zoo.aaa"}"#.utf8))
        w = OriginWitness.read(root.path, names: names); #expect(w.files == 6 && w.named == ["com.foo.bar": 2])
        #expect(OriginWitness.read(root.path + "/NativeMessagingHosts/com.zoo.aaa.json", names: names).named == ["com.zoo.aaa": 1])
        try s.fm.removeItem(at: root.appending(path: "NativeMessagingHosts"))
        try write("my.pem", Data("-----BEGIN PRIVATE KEY-----".utf8)); try write("house.blend", Data([1])); try write("code/.git/HEAD", Data("ref".utf8))
        w = .read(root.path, names: names, atWork: [.init(line: ["/x/a"], places: [root.path + "/deep"]), .init(line: ["/x/b"], places: [root.path + "2"])])
        #expect(w.secrets == ["my.pem"] && w.works == ["house.blend"] && w.repositories.count == 1 && w.atWork == [["/x/a"]])
        #expect(chmod(root.path, 0) == 0); defer { chmod(root.path, 0o755) }
        #expect(OriginWitness.read(root.path, names: names).isUnreadable)
    }

    /// What is read again because it changed must give the same facts as reading everything anew.
    @Test func readingOnlyWhatChangedMissesNothing() async throws {
        let s = try Sandbox(), reader = OriginReader(s.workspace)
        for n in 0..<6 { for f in ["Caches", "Application Support"] { for x in ["a", "deep/er/b"] { try s.file("Library/\(f)/com.foo.app\(n)/\(x).txt") } }; try s.file("Library/Preferences/com.foo.app\(n).plist") }
        try await Task.sleep(for: .seconds(1.2))
        var memory = try await reader.read(after: nil)
        #expect(memory.work.isWhole && memory.facts.units.count >= 18)
        // Something new deep inside, a file replaced, one place gone, one come.
        try s.file("Library/Application Support/com.foo.app1/deep/er/more/c.txt"); try s.file("Library/Preferences/com.foo.app2.plist", bytes: 40)
        try s.fm.removeItem(at: s.workspace.home.appending(path: "Library/Caches/com.foo.app3")); try s.file("Library/Caches/com.foo.new/a.txt")
        try s.file("Library/Application Support/com.foo.app4/link.json"); try Data(#"{"at":"~/Library/Caches/com.foo.app5/a.txt"}"#.utf8).write(to: s.workspace.home.appending(path: "Library/Application Support/com.foo.app4/link.json"))
        // The first project made with a program since.
        try s.file("Library/Application Support/com.foo.app5/Projects/Tatil/a.db")
        try s.fm.setAttributes([.creationDate: Date(timeIntervalSinceNow: -9000)], ofItemAtPath: s.workspace.home.appending(path: "Library/Application Support/com.foo.app5/Projects").path)
        try await Task.sleep(for: .seconds(1.2))
        memory = try await reader.read(after: memory)
        let anew = try await reader.read()
        #expect(memory.facts.treasure == anew.treasure && anew.treasure.values.contains(["Projects": "work"]))
        #expect(!memory.work.isWhole && memory.work.units < 8, "\(memory.work)")
        func told(_ f: OriginFacts) -> [String: String] {
            var all: [String: String] = [:]
            func look(_ u: OriginFacts.Unit) { all[u.path] = "\(u.looked) \(u.isFolder) \(u.births.sorted()) \(u.changes.sorted()) \(u.pointsAt.sorted()) \(u.changed as Any)"; u.parts.forEach(look) }
            f.units.forEach(look); return all
        }
        #expect(told(memory.facts) == told(anew))
        #expect(told(anew).values.contains { $0.contains("Library/Caches/com.foo.app5/a.txt") })
    }
}

@Suite struct OriginBirthTests {
    /// Whoever has a new file open when it comes to be made it; that is remembered when nothing on the disk tells it any more.
    @Test func theMakerOfANewPlaceIsSeen() async throws {
        let s = try Sandbox(), known = s.workspace.home.appending(path: "Library/Caches/com.known.app").path, place = s.workspace.home.appending(path: "Library/Application Support/Zznew").path
        try s.file("Library/Caches/com.known.app/a"); try s.file("Library/Application Support/other/a")
        let watch = OriginBirths(s.workspace, isLive: false, known: [known])
        #expect(watch.place(of: place + "/deep/er/a.txt") == place && watch.place(of: s.workspace.home.path + "/Projects/a") == nil && watch.place(of: s.workspace.home.path + "/.zz/a") == s.workspace.home.path + "/.zz")
        #expect(watch.place(of: s.workspace.home.path + "/.config/zz/a") == s.workspace.home.path + "/.config/zz")
        watch.start(); try await Task.sleep(for: .seconds(0.5))
        // Another program than the test itself.
        let p = Process(); p.executableURL = URL(filePath: "/bin/bash")
        p.arguments = ["-c", "mkdir -p '\(place)'; exec 3>'\(place)/a.db' 4>'\(known)/b' 5>'\(s.workspace.home.path)/mine.txt'; echo 1 >&3; read -t 3 x"]; p.standardInput = Pipe()
        try p.run(); try await Task.sleep(for: .seconds(1.5)); p.terminate()
        let seen = watch.take()
        #expect(Set(seen.keys) == [place], "\(seen) \(watch.births) \(watch.looks)")
        let who = try #require(seen[place]?.keys.first); #expect(who == "/bin/bash" && watch.take().isEmpty)
        // Kept beyond the next reading, as long as the place is there.
        var memory = try await OriginReader(s.workspace).read(after: nil, births: seen)
        memory = try await OriginReader(s.workspace).read(after: memory)
        #expect(memory.facts.units.first { $0.path == place }?.openBy == [who])
        try s.fm.removeItem(atPath: place)
        #expect(try await OriginReader(s.workspace).read(after: memory).seenOpen.isEmpty)
    }
}

/// Whose folder it is does not tell whose work lies in it.
@Suite struct HandMadeTests {
    private func make(_ s: Sandbox, _ path: String, daysAgo: Double) throws {
        let url = try s.file(path)
        try s.fm.setAttributes([.creationDate: Date(timeIntervalSinceNow: -daysAgo * 86_400)], ofItemAtPath: url.path)
    }
    private func age(_ s: Sandbox, _ path: String, daysAgo: Double) throws {
        try s.fm.setAttributes([.creationDate: Date(timeIntervalSinceNow: -daysAgo * 86_400)], ofItemAtPath: s.workspace.home.appending(path: path).path)
    }
    private func found(_ s: Sandbox, _ path: String) -> [String: String] { Treasure.find(in: s.workspace.home.appending(path: path).path) }

    /// Found on a real Mac: a film editor was long gone, and all projects made with it lay in its folder.
    @Test func theProjectsOfAGoneFilmEditorStay() async throws {
        let s = try Sandbox(), root = "Library/Application Support/Fake Design/Fake Editor"
        for (n, name) in ["Tatil 1-qism", "Tatil 2-qism", "Toy filmi"].enumerated() {
            try s.file(root + "/Library/Users/guest/Projects/\(name)/Project.db"); try age(s, root + "/Library/Users/guest/Projects/\(name)", daysAgo: 40 - Double(n) * 9)
        }
        try age(s, root + "/Library/Users/guest/Projects", daysAgo: 90)
        try s.file(root + "/logs/a.txt"); try s.file(root + "/LUT/Film Look A.cube"); try s.file(root + "/LUT/Film Look B.cube")
        #expect(found(s, "Library/Application Support/Fake Design") == ["Fake Editor/Library/Users/guest/Projects": "work"])
        // The one project of a person who only began counts as well, and what came along with the folder does not.
        for n in ["Tatil 1-qism", "Tatil 2-qism"] { try s.fm.removeItem(at: s.workspace.home.appending(path: root + "/Library/Users/guest/Projects/" + n)) }
        #expect(found(s, root).values.contains("work"))
        try age(s, root + "/Library/Users/guest/Projects/Toy filmi", daysAgo: 90); #expect(found(s, root).isEmpty)
    }
    @Test func namesOnlyAProgramGivesAreNoWork() throws {
        let s = try Sandbox(), root = "Library/Application Support/Fakeapp"
        for (n, x) in ["2026-08-11 11-40-11.csv", "2026-10-17 00-54-43.csv", "3f2a9b7c1d root.json", "settings.json", "main_window.json", "com.foo bar.json"].enumerated() { try make(s, root + "/data/" + x, daysAgo: Double(n) * 3 + 1) }
        // Databases of a browser engine have names of two words too.
        for (n, x) in ["Session Storage", "Site Data", "Shared Dictionary"].enumerated() { for f in ["CURRENT", "LOCK", "LOG"] { try s.file(root + "/web/\(x)/\(f)") }; try age(s, root + "/web/\(x)", daysAgo: Double(n) * 5 + 1) }
        // Folders with nothing in common; pictures that came in one go; the empty first project of every program.
        for (n, x) in ["Voice Data", "Crash Reports", "Local Notes"].enumerated() { try s.file(root + "/mix/\(x)/f\(n)"); try age(s, root + "/mix/\(x)", daysAgo: Double(n) * 5 + 1) }
        for x in ["Blue Sky.png", "Red Sun.png", "Green Hill.png"] { try make(s, root + "/art/" + x, daysAgo: 50) }
        try s.file(root + "/scenes/Untitled.json"); try age(s, root + "/scenes", daysAgo: 30)
        #expect(found(s, root).isEmpty, "\(found(s, root))")
    }
    @Test func whatWasMadeByHandOverSomeDaysIsWork() throws {
        let s = try Sandbox(), root = "Library/Application Support/Fakeapp"
        try make(s, root + "/a/Yozgi rejalar.fake", daysAgo: 9); try make(s, root + "/a/Qishki rejalar.fake", daysAgo: 2)
        try make(s, root + "/b/Обложка.fake", daysAgo: 9); try make(s, root + "/b/Музыка.fake", daysAgo: 2)
        #expect(found(s, root) == ["a": "work", "b": "work"])
        // The folder of a maker holds those of its programs, whose names have two words as well.
        for (n, x) in ["Fake Editor", "Fake Player", "Fake Painter"].enumerated() { try s.file("Library/Application Support/Fake Maker/\(x)/settings.json"); try age(s, "Library/Application Support/Fake Maker/\(x)", daysAgo: Double(n) * 5 + 1) }
        #expect(found(s, "Library/Application Support/Fake Maker").isEmpty)
        // More than a few such folders: none of them may be left out.
        for n in 0..<20 { try make(s, root + "/many/c\(n)/Bir narsa.fake", daysAgo: 9); try make(s, root + "/many/c\(n)/Boshqa narsa.fake", daysAgo: 2) }
        #expect(found(s, root).count == 22)
    }
}
