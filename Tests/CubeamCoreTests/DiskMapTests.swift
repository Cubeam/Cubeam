import Foundation
import Testing
@testable import CubeamCore

@Suite struct DiskMapTests {
    private func scan(_ s: Sandbox, fullAccess: Bool = true, disk: DiskSpace? = nil) async throws -> DiskMap {
        try await DiskMapScanner(s.workspace, fullAccess: fullAccess).scan(disk: disk) { _ in }
    }
    private func find(_ node: DiskNode, _ names: String...) throws -> DiskNode {
        try names.reduce(node) { at, name in try #require(at.children.first { $0.name == name }) }
    }
    /// What must hold at every level: parts never exceed the whole, and the biggest comes first.
    private func check(_ node: DiskNode) {
        if !node.children.isEmpty {
            #expect(node.children.reduce(0) { $0 + $1.size } <= node.size)
            let real = node.children.filter { ![.small, .shared, .system, .free].contains($0.kind) }
            #expect(real.map(\.size) == real.map(\.size).sorted(by: >))
        }
        node.children.forEach(check)
    }

    @Test func addsUpEveryLevel() async throws {
        let s = try Sandbox()
        try s.file("Movies/trip/a.mov", bytes: 3_000_000)
        try s.file("Movies/trip/b.mov", bytes: 1_000_000)
        try s.file("Projects/app/code.bin", bytes: 2_000_000)
        let map = try await scan(s)
        let home = try #require(map.root.children.first { $0.kind == .home })
        #expect(try find(home, "Movies").size >= 4_000_000)
        #expect(try find(home, "Movies", "trip").children.map(\.name) == ["a.mov", "b.mov"])
        #expect(try find(home, "Movies").size + find(home, "Projects").size <= home.size)
        #expect(try find(home, "Movies", "trip").path == s.workspace.home.appending(path: "Movies/trip").path)
        #expect(home.count == 3)
        check(map.root)
    }

    /// The same folder must not show one size here and another in the other sections.
    @Test func agreesWithTheOtherSections() async throws {
        let s = try Sandbox()
        let folder = try s.file("Work/one.bin", bytes: 1_500_000).deletingLastPathComponent()
        try s.fm.linkItem(at: folder.appending(path: "one.bin"), to: folder.appending(path: "same.bin"))
        try s.fm.copyItem(at: folder.appending(path: "one.bin"), to: folder.appending(path: "clone.bin"))
        try s.file("Work/deep/er/two.bin", bytes: 700_000)
        let map = try await scan(s), home = try #require(map.root.children.first)
        #expect(try find(home, "Work").size == TreeWalker.measure(folder).size)
    }

    @Test func freeAndSystemCloseTheCircle() async throws {
        let s = try Sandbox()
        try s.file("a.bin", bytes: 5_000_000)
        let map = try await scan(s, disk: DiskSpace(total: 100_000_000, free: 30_000_000))
        #expect(map.root.size == 100_000_000)
        #expect(map.root.children.reduce(0) { $0 + $1.size } == 100_000_000)
        #expect(map.root.children.suffix(2).map(\.kind) == [.system, .free])
        // A disk that claims to use less than we read must not give a negative slice.
        let odd = try await scan(s, disk: DiskSpace(total: 6_000_000, free: 5_000_000))
        #expect(!odd.root.children.contains { $0.size <= 0 || $0.kind == .system })
        check(odd.root)
    }

    /// A Mac in short: every folder is told and none is read.
    private func split(used: Int64, _ beyond: Beyond?) throws -> [DiskNode] {
        let mb: Int64 = 1_000_000, assets = DiskMapScanner.assets
        let told: [String: [(name: String, size: Int64)]] = ["/private/tmp": [("claude-501", 0), ("own.bin", 5)], "/private/tmp/claude-501": [("a.bin", 300)],
                                                             assets: [("com_apple_MobileAsset_iOSSimulatorRuntime", 0), ("com_apple_MobileAsset_Siri", 0)], assets + "/com_apple_MobileAsset_iOSSimulatorRuntime": [("a.dmg", 160)], assets + "/com_apple_MobileAsset_Siri": [("a.bin", 90)],
                                                             "/usr": [("a.bin", 1_000)]]
        let census = Census(skipping: [], days: nil, meter: ProgressMeter { _ in }, list: { path, _, _, _, _, each in
            for one in told[path] ?? [] { each(.init(name: one.name, type: one.size == 0 ? VDIR.rawValue : VREG.rawValue, bytes: one.size * mb)) }
            return .whole
        })
        census.add(URL(filePath: "/usr"))
        for path in [assets, "/private/tmp"] { census.add(URL(filePath: path), isHidden: true) }
        try census.run(helpers: 0)
        let map = census.map(DiskOwners(home: "/Users/a", installed: [:]), disk: DiskSpace(total: 9_000 * mb, free: 9_000 * mb - used * mb), beyond: beyond)
        #expect(map.root.children.reduce(0) { $0 + $1.size } == map.root.size)
        check(map.root)
        return try #require(map.root.children.first { $0.kind == .system }).children
    }

    /// What lies beside the folders of the map is told in parts, and only as far as it is known.
    @Test func macOSIsNoBlackBox() throws {
        let mb: Int64 = 1_000_000, all = try split(used: 2_000, Beyond(swap: 100 * mb, macOS: 300 * mb))
        #expect(all.map(\.kind) == [.macOS, .folder, .folder, .swap, .guarded])
        #expect(all.map { $0.size / mb } == [390, 305, 160, 100, 45])
        #expect(all.map(\.path) == ["", "/private/tmp", DiskMapScanner.assets + "/com_apple_MobileAsset_iOSSimulatorRuntime", "", ""])
        // Nothing is left for what is closed.
        #expect(try split(used: 1_955, Beyond(swap: 100 * mb, macOS: 300 * mb)).map(\.kind) == [.macOS, .folder, .folder, .swap])
        // Something went while the disk was read: macOS is not told larger than there is room for it.
        #expect(try split(used: 1_600, Beyond(swap: 100 * mb, macOS: 300 * mb)).map { $0.size / mb } == [305, 160, 100, 35])
        // The parts would be more than the whole, or nobody knows them.
        #expect(try split(used: 1_100, Beyond(swap: 100 * mb, macOS: 300 * mb)).isEmpty && split(used: 2_000, nil).isEmpty)
    }

    /// The volume of the test itself: macOS holds gigabytes beside it, and never more than the disk is used.
    @Test func otherVolumesAreCounted() throws {
        let home = NSHomeDirectory()
        guard let others = Kernel.otherVolumes(beside: home) else { return }
        let disk = try #require(DiskSpace.current(at: URL(filePath: home)))
        #expect(others > 1_000_000_000 && others < disk.used, "\(others) of \(disk.used)")
    }

    /// Clones take space that no folder owns alone. It is named, not hidden inside "macOS".
    @Test func sharedBlocksGetTheirOwnSlice() async throws {
        let s = try Sandbox()
        let one = try s.file("Work/one.bin", bytes: 4_000_000)
        for i in 1...3 { try s.fm.copyItem(at: one, to: s.workspace.home.appending(path: "copy\(i).bin")) }
        let map = try await scan(s, disk: DiskSpace(total: 100_000_000, free: 30_000_000))
        let shared = try #require(map.root.children.first { $0.kind == .shared })
        #expect((3_900_000...4_200_000).contains(shared.size))
        #expect(map.root.children.reduce(0) { $0 + $1.size } == map.root.size)
    }

    @Test func bundlesAndLibrariesStayShut() async throws {
        let s = try Sandbox()
        try s.file("Pictures/Photos.photoslibrary/originals/1.heic", bytes: 2_000_000)
        try s.file("Tool.app/Contents/MacOS/Tool", bytes: 2_000_000, in: s.root.appending(path: "Applications"))
        let map = try await scan(s)
        let library = try find(try #require(map.root.children.first { $0.kind == .home }), "Pictures", "Photos.photoslibrary")
        #expect(library.kind == .file && !library.canOpen && library.size >= 2_000_000)
        let tool = try find(map.root, "Applications", "Tool.app")
        #expect(tool.kind == .file && !tool.canOpen)
    }

    @Test func foldsWhatIsTooSmallOrTooMuch() async throws {
        let s = try Sandbox()
        for i in 0..<(DiskMapScanner.most + 12) { try s.file("Many/\(i).bin", bytes: 300_000 + i * 5_000) }
        let map = try await scan(s)
        let many = try find(try #require(map.root.children.first), "Many")
        #expect(many.children.count == DiskMapScanner.most + 1)
        #expect(many.children.last?.kind == .small && many.children.last?.count == 12)
        #expect(many.children.reduce(0) { $0 + $1.size } == many.size)
    }

    @Test func closedFoldersAreCountedNotGuessed() async throws {
        let s = try Sandbox()
        try s.file("Shut/x.bin", bytes: 1_000_000)
        try s.file("Open/x.bin", bytes: 1_000_000)
        let shut = s.workspace.home.appending(path: "Shut")
        try s.fm.setAttributes([.posixPermissions: 0], ofItemAtPath: shut.path)
        defer { try? s.fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: shut.path) }
        let map = try await scan(s)
        #expect(map.closed == 1)
        #expect(try #require(map.root.children.first).children.map(\.name) == ["Open"])
    }

    /// Without Full Disk Access macOS would ask about other apps' data, so those folders are not opened.
    @Test func leavesOtherAppsAloneWithoutAccess() async throws {
        let s = try Sandbox()
        try s.file("Library/Containers/com.example/data", bytes: 2_000_000)
        try s.file("Library/Caches/com.example/data", bytes: 2_000_000)
        let without = try await scan(s, fullAccess: false), with = try await scan(s)
        func library(_ m: DiskMap) throws -> [String] { try find(try #require(m.root.children.first), "Library").children.map(\.name) }
        #expect(try library(without) == ["Caches"])
        #expect(without.closed == 1)
        #expect(try Set(library(with)) == ["Caches", "Containers"])
    }

    @Test func nestedApplicationsAreNotCountedTwice() async throws {
        let s = try Sandbox()
        let inside = s.workspace.home.appending(path: "Applications")
        try s.fm.createDirectory(at: inside, withIntermediateDirectories: true)
        let w = Workspace(home: s.workspace.home, applicationFolders: [s.root.appending(path: "Applications"), inside], trashOverride: s.root)
        #expect(DiskMapScanner(w, fullAccess: true).places.map(\.path) == [w.home.path, w.applicationFolders[0].path])
    }

    @Test func stopsWhenAsked() async throws {
        let s = try Sandbox()
        try s.file("a/b/c.bin")
        let task = Task { try await DiskMapScanner(s.workspace, fullAccess: true).scan(disk: nil) { _ in } }
        task.cancel()
        await #expect(throws: CancellationError.self) { try await task.value }
    }
}
