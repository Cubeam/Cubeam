import Foundation
import Testing
@testable import CubeamCore

/// An app may keep a background service inside itself (`SMAppService`). Cubeam does not stop it, and tells so when it really runs on.
@Suite struct InnerServiceTests {
    enum Kind: String, CaseIterable, Sendable { case daemon = "LaunchDaemons/a.plist", agent = "LaunchAgents/a.plist", login = "LoginItems/Helper.app/x", none = "Fonts/a.plist" }

    /// A program that runs until the test lets it go. macOS ends a copy of one of its own at once, so it is made here.
    private static let program: Result<URL, any Error> = Result {
        let box = Scratch.place("inner-"), source = box.appending(path: "a.c"), made = box.appending(path: "a"), cc = Process()
        try FileManager.default.createDirectory(at: box, withIntermediateDirectories: true)
        try Data("#include <stdio.h>\nint main(int n, char **a) { fclose(fopen(a[1], \"w\")); while (getchar() != EOF) {} return 0; }\n".utf8).write(to: source)
        cc.executableURL = URL(filePath: "/usr/bin/cc"); cc.arguments = ["-o", made.path, source.path]
        try cc.run(); cc.waitUntilExit()
        guard cc.terminationStatus == 0 else { throw CocoaError(.executableNotLoadable) }
        return made
    }
    private func app(_ s: Sandbox, _ kind: Kind, _ name: String = "Fakestudio") throws -> CleanItem {
        let app = s.root.appending(path: "Applications/\(name).app"), id = "com.fakemaker.\(name.lowercased())", inside = app.appending(path: "Contents/Library/\(kind.rawValue)")
        for x in [inside.deletingLastPathComponent(), app.appending(path: "Contents/MacOS")] { try s.fm.createDirectory(at: x, withIntermediateDirectories: true) }
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": id, "CFBundleName": name], format: .xml, options: 0).write(to: app.appending(path: "Contents/Info.plist"))
        try Data("x".utf8).write(to: inside)
        try s.fm.copyItem(at: Self.program.get(), to: app.appending(path: "Contents/MacOS/service"))
        return CleanItem(url: app, kind: .application(bundleID: id), name: name, group: "Ilovalar", note: "", size: 1, lastUsed: nil, verdict: .review, preselected: false)
    }
    /// Its service at work. Moved before it has quite begun, it would end by itself: macOS looks for it at the old place.
    private func start(_ item: CleanItem, _ s: Sandbox) async throws -> Sitter {
        let sign = s.root.appending(path: "begun"), sitter = Sitter(tool: item.url.appending(path: "Contents/MacOS/service").path, [sign.path])
        try sitter.sit()
        for _ in 0..<600 where !s.exists(sign) { try await Task.sleep(for: .milliseconds(50)) }
        try #require(s.exists(sign))
        return sitter
    }
    private func service(_ r: Removed) -> String { SafetyGuard.canonical(r.moves[0].to).path + "/Contents/MacOS/service" }

    /// With a real program, for all hangs on macOS telling where it lies now.
    @Test(arguments: Kind.allCases) func saidWhenItRunsOn(_ kind: Kind) async throws {
        let s = try Sandbox(), item = try app(s, kind), sitter = try await start(item, s)
        defer { sitter.leave() }
        let r = try await s.remover().moveToTrash(item)
        #expect(r.innerRuns == (kind != .none) && !r.stillRuns && !s.exists(item.url) && sitter.process.isRunning)
        #expect(InnerService.programs().contains(service(r)))
        sitter.leave()
        #expect(await !InnerService.runs(in: r.moves[0].to))
    }
    @Test func nothingIsSaidWhenNothingRuns() async throws {
        let s = try Sandbox(), item = try app(s, .daemon), twin = try app(s, .daemon, "Fakestudio 2"), sitter = try await start(twin, s)
        defer { sitter.leave() }
        #expect(try await !s.remover().moveToTrash(item).innerRuns)
    }
    /// It may end a moment after its app.
    @Test func itIsGivenAMoment() async throws {
        let s = try Sandbox(), item = try app(s, .agent), r = try await s.remover().moveToTrash(item), path = service(r), began = ContinuousClock.now
        #expect(await !InnerService.runs(in: r.moves[0].to, programs: { ContinuousClock.now - began < .milliseconds(500) ? [path] : [] }))
        #expect(await InnerService.runs(in: r.moves[0].to, patience: .milliseconds(300), programs: { [path] }))
    }
    /// An app of the administrator goes by the password, and is asked about in the same way.
    @Test func alsoWhenThePasswordWasNeeded() async throws {
        let s = try Sandbox(), item = try app(s, .daemon), sitter = try await start(item, s)
        defer { sitter.leave() }
        let all = await s.remover().moveToTrash(asking: [item])
        #expect(try all[0].get().innerRuns)
    }
}
