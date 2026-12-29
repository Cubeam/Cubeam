import Foundation
import Testing
@testable import CubeamCore

/// Cubeam taken off a made-up Mac by itself: nothing of it stays, and nothing else goes.
@Suite struct OwnTracesTests {
    static let id = "uz.cubeam.app"
    static let own = [
        "Library/Application Support/uz.chinni.app/diary", "Library/Application Support/uz.chinni.app/worktrees/lock", "Library/Caches/uz.chinni.app/Cache.db", "Library/Caches/uz.chinni.app.sparkle/a",
        "Library/HTTPStorages/uz.chinni.app/httpstorages.sqlite", "Library/HTTPStorages/uz.chinni.app.binarycookies", "Library/Preferences/uz.chinni.app.plist", "Library/Preferences/uz.chinni.app.menu.plist",
        "Library/Saved Application State/uz.chinni.app.savedState/windows.plist", "Library/Application Support/uz.cubeam.app/networks", "Library/Preferences/uz.cubeam.app.plist",
        "Library/Preferences/ByHost/uz.chinni.app.\(UUID().uuidString).plist",
        "Library/Application Support/CrashReporter/Cubeam_\(UUID().uuidString).plist", "Library/Application Support/CrashReporter/ChinniMenu_\(UUID().uuidString).plist",
    ]
    static let others = [
        "Library/Application Support/uz.chinni.app-sinov/diary", "Library/Application Support/uz.chinni.sinov/diary", "Library/Preferences/uz.chinni.application.plist", "Library/Preferences/ByHost/uz.chinni.app.eslatma.plist",
        "Library/Application Support/com.other.app/a", "Library/Application Support/CrashReporter/Cubeam_eslatma.plist", "Library/Application Support/CrashReporter/Boshqa_\(UUID().uuidString).plist", "Documents/uz.chinni.app/xat.txt", "uz.chinni.app/a", "Cubeam Muzlatgich/loyiha/loyiha.aar",
    ]

    private func app(_ s: Sandbox, _ name: String, _ id: String) throws -> URL {
        let url = s.root.appending(path: "Applications/\(name).app")
        try s.fm.createDirectory(at: url.appending(path: "Contents"), withIntermediateDirectories: true)
        try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": id], format: .xml, options: 0).write(to: url.appending(path: "Contents/Info.plist"))
        return url
    }
    private func has(_ s: Sandbox, _ path: String) -> Bool { s.exists(s.workspace.home.appending(path: path)) }

    @Test func allOfItGoesAndNothingElse() async throws {
        let s = try Sandbox(), app = try app(s, "Cubeam", Self.id)
        for p in Self.own + Self.others { try s.file(p) }
        let look = OwnTraces.look(Self.id, app: app, in: s.workspace)
        #expect(look.app?.url == app && look.dataSize > 0)
        #expect(look.frozen.map(\.count) == [1] && look.frozen.first?.folder.lastPathComponent == "Cubeam Muzlatgich")
        try await s.remover().moveOwn(app, of: Self.id)
        #expect(await OwnTraces.clear(Self.id, app: app, in: s.workspace).isEmpty)
        #expect(!s.exists(app))
        #expect(Self.own.filter { has(s, $0) } == [])
        #expect(Self.others.filter { !has(s, $0) } == [])
        #expect(OwnTraces.look(Self.id, app: app, in: s.workspace).data == [])
    }

    /// An old copy beside this one keeps what it wrote.
    @Test func anOldCopyKeepsItsThings() async throws {
        let s = try Sandbox(), app = try app(s, "Cubeam", Self.id)
        _ = try self.app(s, "Chinni", "uz.chinni.app")
        for p in Self.own { try s.file(p) }
        try await s.remover().moveOwn(app, of: Self.id)
        _ = await OwnTraces.clear(Self.id, app: app, in: s.workspace)
        #expect(has(s, "Library/Application Support/uz.chinni.app/diary") && has(s, "Library/Preferences/uz.chinni.app.plist"))
        #expect(!has(s, "Library/Application Support/uz.cubeam.app") && !has(s, "Library/Preferences/uz.cubeam.app.plist"))
    }

    /// A crash report belongs to whoever its first line names, whatever the file is called.
    @Test func crashReports() async throws {
        let s = try Sandbox(), app = try app(s, "Cubeam", Self.id), folder = "Library/Logs/DiagnosticReports/"
        for (name, id) in [("Chinni-1.ips", Self.id), ("Retired/Chinni-2.ips", "uz.chinni.app.menu"), ("Chinni-3.ips", "com.other.app")] {
            try s.file(folder + name)
            try Data("{\"bundleID\":\"\(id)\"}\n{}".utf8).write(to: s.workspace.home.appending(path: folder + name))
        }
        _ = await OwnTraces.clear(Self.id, app: app, in: s.workspace)
        #expect(!has(s, folder + "Chinni-1.ips") && !has(s, folder + "Retired/Chinni-2.ips") && has(s, folder + "Chinni-3.ips"))
    }

    @Test func theGateLetsNothingElseThrough() throws {
        let s = try Sandbox(), gate = SafetyGuard(s.workspace), ours = try app(s, "Cubeam", Self.id), other = try app(s, "Boshqa", "com.other.app")
        try gate.check(own: ours, of: Self.id)
        #expect(throws: SafetyError.protectedPlace) { try gate.check(own: other, of: Self.id) }
        for id in ["", "com.other.app", "uz.chinni.", "uz.chinni..", "uz.chinni.a/../x"] { #expect(throws: SafetyError.protectedPlace) { try gate.check(own: ours, of: id) } }
        for p in Self.others + ["Library/Application Support/uz.chinni.app/diary", "Library/Containers/uz.chinni.app/a"] {
            let url = try s.file(p)
            #expect(throws: SafetyError.outsideAllowedArea) { try gate.check(own: url, of: Self.id) }
        }
        // A link in one of the places leads to somebody's documents.
        let documents = try s.file("Documents/a.txt").deletingLastPathComponent(), link = s.workspace.home.appending(path: "Library/Caches/uz.chinni.app")
        try s.fm.createDirectory(at: link.deletingLastPathComponent(), withIntermediateDirectories: true)
        try s.fm.createSymbolicLink(at: link, withDestinationURL: documents)
        #expect(throws: SafetyError.protectedPlace) { try gate.check(own: link, of: Self.id) }
    }

    /// The folder of the freezer goes only when nothing lies in it.
    @Test func theEmptyFreezerGoes() async throws {
        let s = try Sandbox(), app = try app(s, "Cubeam", Self.id)
        try s.file("Cubeam Muzlatgich/.DS_Store")
        try s.file("Chinni Muzlatgich/eski.txt")
        _ = await OwnTraces.clear(Self.id, app: app, in: s.workspace)
        #expect(!has(s, "Cubeam Muzlatgich") && has(s, "Chinni Muzlatgich/eski.txt"))
    }

    @Test func aTrialCopyFindsOnlyATrialCopy() {
        #expect(OwnTraces.ids(of: "uz.chinni.sinov-1").sorted() == ["uz.chinni.sinov-1", "uz.cubeam.sinov-1"])
        #expect(OwnTraces.ids(of: "uz.cubeam.app").sorted() == ["uz.chinni.app", "uz.cubeam.app"])
    }
}
