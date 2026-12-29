import Foundation
import Testing
@testable import CubeamCore

/// Data people have agreed to send. What matters most here is what is not in it.
@Suite struct ShareTests {
    private static let share = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "../../share").standardizedFileURL
    private func put(_ s: Sandbox, _ path: String, _ text: String = "x") throws {
        let url = s.workspace.home.appending(path: path)
        try s.fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true); try Data(text.utf8).write(to: url)
    }
    private func app(_ s: Sandbox, _ name: String, _ id: String, _ version: String = "4.61.0") throws {
        let url = s.root.appending(path: "Applications/\(name).app/Contents")
        try s.fm.createDirectory(at: url.appending(path: "MacOS"), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": id, "CFBundleName": name, "CFBundleExecutable": name, "CFBundleShortVersionString": version], format: .xml, options: 0).write(to: url.appending(path: "Info.plist"))
        try Data("#!/bin/sh".utf8).write(to: url.appending(path: "MacOS/\(name)"))
    }
    private func keeper(_ s: Sandbox, terms: Int = 1) -> ShareKeeper { ShareKeeper(ShareKeeper.file(in: s.workspace, id: "uz.cubeam.test"), terms: terms) }

    // MARK: Names

    @Test func foldersAreNamedOnlyByTheAppsOwnName() throws {
        let all = try JSONDecoder().decode([[String?]].self, from: Data(contentsOf: Self.share.appending(path: "cases.json")))
        #expect(all.count > 15)
        let began = ContinuousClock.now
        defer { #expect(ContinuousClock.now - began < .seconds(5)) }
        for c in all {
            let id = try #require(c[0]), path = try #require(c[1]), full = path.replacingOccurrences(of: "~", with: "/Users/aziz")
            let name = PublicApps.known.app(id).flatMap { PublicApps.known.template(full, home: "/Users/aziz", of: $0) }
            #expect(name == c[2], "\(id) \(path)")
        }
    }
    /// The other side looks at everything once more, by the same words.
    @Test func theServerKnowsTheSameWords() throws {
        #expect(try String(contentsOf: Self.share.appending(path: "rules.js"), encoding: .utf8).contains("\"\(PublicApps.words)\""))
        let known = try JSONDecoder().decode([String].self, from: Data(contentsOf: Self.share.appending(path: "known.json")))
        let here: [String] = (AtlasText.all + "\n" + PublicText.rest).split(separator: "\n").map(String.init)
        #expect(known == here)
        // Both number the terms alike, or everything sent would be turned away.
        let app = try String(contentsOf: Self.share.appending(path: "../Sources/Cubeam/Sharing.swift"), encoding: .utf8), rules = try String(contentsOf: Self.share.appending(path: "rules.js"), encoding: .utf8)
        let terms = try #require(app.firstMatch(of: /return ([0-9]+)\n    \}\(\)/)?.1), all = try #require(rules.firstMatch(of: /TERMS = \[([0-9, ]+)\]/)?.1)
        #expect(all.split(separator: ", ").last == terms)
    }
    @Test func onlyTheExactInnerNameIsPublic() {
        #expect(PublicApps.known.app("com.microsoft.VSCode")?.name == "Visual Studio Code" && PublicApps.known.app("us.zoom.xos") != nil && PublicApps.known.app("com.google.drivefs") != nil)
        for id in ["com.microsoft.vscode.aziz", "com.dock", "uz.company.secret", ""] { #expect(PublicApps.known.app(id) == nil, "\(id)") }
    }
    @Test func figuresAreRounded() {
        for (n, about) in [(0, 0), (999, 999), (1234, 1230), (987_654_321, 988_000_000), (-5, 0)] as [(Int64, Int64)] { #expect(ShareFact.about(n) == about) }
        for (bytes, gb) in [(994_662_584_320, 1000), (494_384_795_648, 512), (245_107_195_904, 256)] as [(Int64, Int)] { #expect(ShareGather.diskSize(bytes) == gb) }
        #expect(PublicApps.version("4.61.0") != nil && PublicApps.version("4.61-aziz") == nil && PublicApps.version("") == nil)
    }

    // MARK: A whole Mac

    @Test func nothingOfThePersonIsTold() async throws {
        let s = try Sandbox()
        try app(s, "Docker", "com.docker.docker"); try app(s, "Maxfiy loyiha", "uz.company.secret"); try app(s, "Slack", "com.tinyspeck.slackmacgap", "4.1-aziz")
        for p in ["Library/Containers/com.docker.docker/Data/aziz.txt", "Library/Preferences/com.docker.docker.plist", "Library/Caches/com.docker.docker.aziz/a", "Library/Application Support/Docker Desktop/a.json",
                  "Library/Caches/uz.company.secret/Cache.db", "Library/Preferences/uz.company.secret.plist", "Library/Application Support/Maxfiy loyiha/baza.sqlite", "Library/Application Support/Aziz ishlari/shartnoma.docx", "Documents/Diplom.docx"] { try put(s, p, String(repeating: "x", count: 5000)) }
        let memory = try await OriginReader(s.workspace).read(), gather = ShareGather(s.workspace, version: "0.21.0", looks: s.root.appending(path: "looks"), fullAccess: true)
        let all = gather.facts(memory: memory)
        #expect(all.contains(ShareFact(.app, "com.docker.docker")) && all.contains(ShareFact(.version, "com.docker.docker", "4.61.0")) && all.contains(ShareFact(.cubeam, "0.21.0")))
        #expect(all.contains(ShareFact(.app, "com.tinyspeck.slackmacgap")) && !all.contains { $0.kind == .version && $0.a == "com.tinyspeck.slackmacgap" })
        #expect(all.contains { $0.kind == .folder && $0.b == "~/Library/Containers/com.docker.docker" && $0.sum > 0 })
        #expect(all.contains(ShareFact(.others, "apps", sum: 1)) && all.first { $0.kind == .others && $0.a == "folders" }!.sum >= 2)
        // As it goes, letter for letter.
        let sent = String(decoding: try JSONEncoder().encode(SharePacket(terms: 1, month: "2026-12", facts: all)), as: UTF8.self).lowercased()
        for word in ["aziz", "maxfiy", "company", "secret", "diplom", "shartnoma", "/users/", s.root.lastPathComponent.lowercased(), NSUserName().lowercased(), ProcessInfo.processInfo.hostName.lowercased()] where word.count > 2 { #expect(!sent.contains(word), "\(word)") }

        // Without the access no folder is even looked for, and what was told already is left out.
        #expect(!ShareGather(s.workspace, version: "0.21.0", looks: s.root, fullAccess: false).facts(memory: memory).contains { $0.kind == .folder })
        #expect(gather.facts(memory: memory) { _ in true }.isEmpty)
    }

    // MARK: Sending

    private static let ok = "HTTP/1.1 200 OK\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
    private static let mac = [ShareFact(.mac), ShareFact(.app, "com.docker.docker"), ShareFact(.found, "large", sum: 5000)]
    private func packets(_ server: PretendServer) throws -> [SharePacket] { try server.seen.map { try JSONDecoder().decode(SharePacket.self, from: Data($0.body.utf8)) } }

    @Test func toldOnceAMonthAndOnceADay() async throws {
        let s = try Sandbox(), k = keeper(s), server = try await PretendServer([Self.ok, Self.ok, Self.ok]), day = 86_400.0, start = Date(timeIntervalSince1970: 1_796_731_200) // 2026-12-08
        func go(_ days: Double) async -> ShareKeeper.End { await k.send(to: server.url, now: start.addingTimeInterval(days * day), mayGo: { true }) { isTold in Self.mac.filter { !isTold($0.once!) } } }
        #expect(await go(0) == .sent(3))
        #expect(await go(0.5) == .nothing && server.seen.count == 1)
        // Nothing new, so nothing leaves.
        #expect(await go(1) == .nothing && server.seen.count == 1)
        k.note([ShareFact(.freed, "junk", sum: 1234)]); k.note([ShareFact(.freed, "junk", sum: 1000), ShareFact(.failed, "apps", "running")])
        #expect(await go(2) == .sent(2))
        #expect(try packets(server)[1].facts == [ShareFact(.freed, "junk", count: 2, sum: 2230), ShareFact(.failed, "apps", "running")])
        // A new month begins from the start.
        #expect(await go(30) == .sent(3))
        let all = try packets(server)
        #expect(all.map(\.month) == ["2026-12", "2026-12", "2027-01"] && Set(all.map(\.id)).count == 3 && all.allSatisfy { $0.id.wholeMatch(of: /[0-9a-f]{32}/) != nil })
        // Nothing beside the packet tells who it is from.
        let head = server.seen[0].head.lowercased()
        #expect(head.hasPrefix("post /hisob") && head.contains("user-agent: cubeam\r\n") && head.contains("accept-language: *\r\n") && !head.contains("cookie") && !head.contains("darwin"))
    }

    /// The answer may be lost although the packet has arrived, so the very same one goes again and the server counts it once.
    @Test func goesAgainUnchanged() async throws {
        let s = try Sandbox(), k = keeper(s), server = try await PretendServer(["HTTP/1.1 503 X\r\nContent-Length: 0\r\nConnection: close\r\n\r\n", Self.ok]), now = Date.now
        func go(_ t: Double) async -> ShareKeeper.End { await k.send(to: server.url, now: now.addingTimeInterval(t), mayGo: { true }) { _ in Self.mac } }
        #expect(await go(0) == .offline)
        k.note([ShareFact(.freed, "junk", sum: 7)])
        #expect(await go(60) == .nothing && server.seen.count == 1)
        let end = await go(4000)
        #expect(end == .sent(3), "\(end)")
        let all = try packets(server)
        #expect(all.count == 2 && all[0] == all[1] && k.waiting == [ShareFact(.freed, "junk", sum: 7)])
    }

    /// What the window shows has to hold everything that may still go, also what lies in a packet that did not arrive.
    @Test func nothingThatWaitsIsHidden() async throws {
        let s = try Sandbox(), k = keeper(s), server = try await PretendServer([]), stuck = ShareFact(.stuck, "us.zoom.xos", "running")
        k.note([stuck])
        #expect(await k.send(to: server.url, mayGo: { true }) { _ in Self.mac } == .offline)
        k.note([ShareFact(.freed, "junk", sum: 7)])
        #expect(Set(k.waiting) == Set(Self.mac + [stuck, ShareFact(.freed, "junk", sum: 7)]))
        // What cannot be gathered a second time goes before the rest, when not all of it fits.
        #expect(k.load().packet?.facts.first == stuck)
    }

    @Test func neverTwiceOnOneDate() async throws {
        let s = try Sandbox(), k = keeper(s), server = try await PretendServer([Self.ok, Self.ok]), midnight = Calendar.current.startOfDay(for: Date(timeIntervalSince1970: 1_796_731_200))
        func go(_ hour: Double) async -> ShareKeeper.End { k.note([ShareFact(.freed, "junk", sum: 7)]); return await k.send(to: server.url, now: midnight.addingTimeInterval(hour * 3600), mayGo: { true }) { _ in [] } }
        #expect(await go(1) == .sent(1))
        #expect(await go(23) == .nothing)
        #expect(await go(24.5) == .sent(1))
        #expect(server.seen.count == 2)
    }

    @Test func aNoStopsEverything() async throws {
        let s = try Sandbox(), k = keeper(s), server = try await PretendServer([])
        k.note([ShareFact(.freed, "junk", sum: 7)])
        #expect(await k.send(to: server.url, mayGo: { false }) { _ in Issue.record("gathered without a yes"); return [] } == .nothing)
        #expect(await k.send(to: server.url, mayGo: { true }) { _ in Self.mac } == .offline)
        k.forget()
        #expect(k.load().packet == nil && k.waiting.isEmpty && server.seen.count == 1)
        // Somebody says no while it is being gathered.
        nonisolated(unsafe) var isOn = true
        #expect(await k.send(to: server.url, now: .now + 4000, mayGo: { isOn }) { _ in isOn = false; return Self.mac } == .nothing)
        #expect(server.seen.count == 1 && k.load().packet == nil)
        // A clean-up that ends just after the no.
        k.note([ShareFact(.freed, "junk", sum: 7)], mayGo: { isOn })
        #expect(k.waiting.isEmpty)
        #expect(try s.fm.attributesOfItem(atPath: k.file.path)[.posixPermissions] as? Int == 0o600)
    }

    // MARK: The terms

    @Test func aYesHoldsForItsOwnTermsOnly() {
        func consent(_ isOn: Bool, _ answered: Int) -> ShareConsent { ShareConsent(isOn: isOn, answered: answered) }
        // Not asked yet, yes, no, and then the terms change.
        #expect(!consent(false, 0).holds(for: 1) && consent(false, 0).isAskedAgain(for: 1))
        #expect(consent(true, 1).holds(for: 1) && !consent(true, 1).isAskedAgain(for: 1))
        #expect(!consent(true, 1).holds(for: 2) && consent(true, 1).isAskedAgain(for: 2))
        #expect(!consent(false, 1).holds(for: 2) && !consent(false, 1).isAskedAgain(for: 2))
        #expect(consent(true, 2).holds(for: 2) && !consent(true, 2).isAskedAgain(for: 2))
        // An older version put back in its place knows nothing of the newer terms.
        #expect(!consent(true, 2).holds(for: 1) && !consent(true, 2).isAskedAgain(for: 1))
    }

    /// What was gathered under the first terms goes under them or not at all.
    @Test func newTermsStartAfresh() async throws {
        let s = try Sandbox(), old = keeper(s), new = keeper(s, terms: 2), server = try await PretendServer(["HTTP/1.1 503 X\r\nContent-Length: 0\r\nConnection: close\r\n\r\n", Self.ok, Self.ok]), now = Date.now
        #expect(await old.send(to: server.url, now: now, mayGo: { true }) { _ in Self.mac } == .offline)
        old.note([ShareFact(.freed, "junk", sum: 7)])
        // Changed, and not answered yet.
        #expect(await new.send(to: server.url, now: now.addingTimeInterval(4000), mayGo: { false }) { _ in Issue.record("gathered without a yes"); return [] } == .nothing)
        #expect(server.seen.count == 1)
        // Agreed: the packet that was on its way still says the first, and what was noted then is dropped.
        #expect(await new.send(to: server.url, now: now.addingTimeInterval(8000), mayGo: { true }) { _ in [] } == .sent(3))
        new.note([ShareFact(.freed, "large", sum: 9)])
        #expect(await new.send(to: server.url, now: now.addingTimeInterval(200_000), mayGo: { true }) { _ in [] } == .sent(1))
        let all = try packets(server)
        #expect(all.map(\.terms) == [1, 1, 2] && all[0] == all[1] && all[2].facts == [ShareFact(.freed, "large", sum: 9)])
    }

    @Test func aCleanUpIsCountedByListAndReason() throws {
        let s = try Sandbox(), k = keeper(s)
        func item(_ name: String, _ kind: CleanItem.Kind, _ size: Int64) -> CleanItem { CleanItem(url: s.workspace.home.appending(path: name), kind: kind, name: name, group: "Ilovalar", size: size, verdict: .review) }
        k.note(freed: [item("Diplom.mov", .largeFile, 100), item("b", .junk, 5), item("c", .junk, 6)],
               failed: [RemovalFailure(item: item("Docker", .application(bundleID: "com.docker.docker"), 50), SafetyError.appIsRunning), RemovalFailure(item: item("Maxfiy", .application(bundleID: "uz.company.secret"), 9), SafetyError.changedSinceScan("Diplom"))])
        #expect(Set(k.waiting) == [ShareFact(.freed, "large", sum: 100), ShareFact(.freed, "junk", count: 2, sum: 11), ShareFact(.failed, "apps", "running", sum: 50), ShareFact(.failed, "apps", "changed", sum: 9), ShareFact(.stuck, "com.docker.docker", "running")])
        #expect(!String(decoding: try Data(contentsOf: k.file), as: UTF8.self).contains("Diplom"))
    }
}
