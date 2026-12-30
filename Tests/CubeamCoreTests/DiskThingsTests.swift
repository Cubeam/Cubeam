import Foundation
import Testing
@testable import CubeamCore

private let gb: Int64 = 1_000_000_000

/// Folders under the names people know. The disk here is made up, the shape of its folders is the real one of these programs.
@Suite struct DiskThingsTests {
    private final class Maker {
        private var next = 0
        /// `size` in tenths of a GB, for what has nothing in it.
        func node(_ path: String, _ size: Int64 = 0, _ kids: [DiskNode] = [], kind: DiskNode.Kind = .folder) -> DiskNode {
            next += 1
            let kids = kids.sorted { $0.size > $1.size }
            return DiskNode(id: next, kind: kind, name: (path as NSString).lastPathComponent, path: path, size: size * gb / 10 + kids.reduce(0) { $0 + $1.size }, children: kids)
        }
        /// "a/b/c": folder in folder down to the last one.
        func tree(_ base: String, _ all: [(String, Int64)], files: Set<String> = []) -> DiskNode {
            var groups: [String: [(String, Int64)]] = [:], own: Int64 = 0
            for (path, size) in all {
                guard !path.isEmpty else { own += size; continue }
                let head = String(path.prefix { $0 != "/" })
                groups[head, default: []].append((String(path.dropFirst(head.count + 1)), size))
            }
            let isFile = files.contains(base) || base.hasSuffix(".app") || base.hasSuffix(".photoslibrary")
            return node(base, own, isFile ? [] : groups.sorted { $0.key < $1.key }.map { tree(base + "/" + $0.key, $0.value, files: files) }, kind: isFile ? .file : base == "/Users/a" ? .home : .folder)
        }
        func map(_ top: [DiskNode], installed: [String: String]) -> DiskMap {
            DiskMap(root: node("", 0, top + [node("", 600, kind: .system), node("", 800, kind: .free)], kind: .disk), closed: 0, names: DiskNames(home: "/Users/a", installed: installed))
        }
    }
    private static let apps = ["com.docker.docker": "Docker", "com.google.android.studio": "Android Studio", "ru.keepcoder.Telegram": "Telegram", "com.spotify.client": "Spotify", "com.valvesoftware.steam": "Steam"]
    private func disk(_ home: [(String, Int64)], apps list: [(String, Int64)] = [], opt: [(String, Int64)] = [], files: Set<String> = [], installed: [String: String] = apps) -> DiskMap {
        let m = Maker()
        return m.map([m.tree("/Users/a", home, files: Set(files.map { "/Users/a/" + $0 }))] + (list.isEmpty ? [] : [m.tree("/Applications", list)]) + (opt.isEmpty ? [] : [m.tree("/opt", opt)]), installed: installed)
    }
    /// What lies at the end of these names.
    private func things(_ map: DiskMap, _ way: String...) throws -> [DiskThing] {
        try way.reduce(map.names.things(in: map.names.disk(map))) { all, name in
            let one = try #require(all.first { $0.name.text(in: .uz) == name }, "\(name) in \(all.map { $0.name.text(in: .uz) })")
            #expect(one.canOpen, "\(name)")
            return map.names.things(in: one)
        }
    }
    private func names(_ all: [DiskThing]) -> [String] { all.map { $0.name.text(in: .uz) } }

    @Test func homeIsNoStepAndLibraryIsParted() throws {
        let map = disk([("Library/Containers/com.docker.docker/Data/vms/0/data/Docker.raw", 314), ("Library/Group Containers/6N38VWS5BX.ru.keepcoder.Telegram/stable", 97), ("Library/Caches/ru.keepcoder.Telegram/x", 3),
                        ("Library/Caches/com.spotify.client/Data", 14), ("Library/Application Support/Spotify/Users", 2), ("Movies/a.mov", 30), ("Movies/b.mov", 20)], files: ["Movies/a.mov", "Movies/b.mov"])
        #expect(try names(things(map)).filter { !$0.isEmpty } == ["Library", "Movies"])
        let all = try things(map, "Library")
        #expect(names(all) == ["Docker", "Telegram", "Spotify"])
        // One program in several places is one thing, and nothing of it is lost.
        #expect(all.map(\.places.count) == [1, 2, 2] && all.map(\.size) == [314, 100, 16].map { $0 * gb / 10 })
        #expect(all.allSatisfy { $0.isWhole && !$0.canOpen })
        #expect(all[1].places[0].path.contains("Group Containers"))
        // A dot folder of a known program says what it is as well.
        #expect(try things(disk([(".colima/_lima/disk", 700), ("Movies/a", 1)])).first { $0.name.text(in: .uz) == "Colima" }?.about != nil)
        #expect(all[0].about != nil && all[1].about != nil && all[2].about == nil)
    }

    /// Whatever is passed over, put together or folded: the sum stays the same.
    @Test func nothingIsLost() throws {
        let map = disk([("Library/Containers/com.docker.docker/Data", 314), ("Library/Caches/Google/Chrome/Default", 20), ("Library/Caches/Google/AndroidStudio2026.1", 7), ("Library/Application Support/Google/Chrome/Default", 60),
                        ("Library/Android/sdk/ndk/28.2.13676358/toolchains", 29), ("Library/Android/sdk/licenses", 1), ("Library/Metadata/x", 5), ("Library/Fonts/x", 1), (".claude/projects", 9), (".cache/huggingface/hub", 40), ("Projects/shop/node_modules/a", 8), ("Projects/bakery/src", 9)],
                       apps: [("Blender.app", 145), ("Adobe/One.app", 10), ("Adobe/Two.app", 20)], opt: [("homebrew/Cellar/node/26", 5), ("homebrew/Cellar/ffmpeg/8", 7), ("homebrew/lib/x", 1)])
        func check(_ thing: DiskThing, _ depth: Int) {
            let all = map.names.things(in: thing)
            #expect(all.reduce(0) { $0 + $1.size } == thing.size, "\(thing.name.text)")
            #expect(Set(all.map(\.id)).count == all.count)
            #expect(depth < 12)
            for t in all where t.canOpen { check(t, depth + 1) }
        }
        check(map.names.disk(map), 0)
        #expect(try names(things(map, "Library")).contains("Google Chrome") && names(things(map, "Library")).contains("macOS fayllari"))
        #expect(try names(things(map, "Homebrew")) == ["ffmpeg", "node", "lib"])
        #expect(try names(things(map)).contains("Claude") && names(things(map)).contains("Hugging Face"))
    }

    @Test func partsOfTheAndroidKit() throws {
        let sdk = "Library/Android/sdk/"
        let map = disk([(sdk + "ndk/28.2.13676358/toolchains/llvm", 29), (sdk + "ndk/27.1.12297006/toolchains/llvm", 28), (sdk + "system-images/android-36.1/google_apis_playstore/arm64-v8a", 71), (sdk + "platforms/android-34", 4), (sdk + "platforms/android-37.0", 6),
                        (sdk + "build-tools/36.0.0", 3), (sdk + "build-tools/37.0.0-rc2", 2), (sdk + "sources/android-36", 5), (sdk + "emulator", 13), (sdk + "cmake/3.22.1", 1), ("Library/Developer/Xcode/DerivedData/a", 50), (".android/avd/Pixel_8.avd", 60), (".android/cache", 1)])
        let all = try things(map, "Library", "Android")
        #expect(Set(names(all)) == ["Android NDK 28.2", "Android NDK 27.1", "Android 16 (36.1) emulyator tizimi", "Android 14 kutubxonasi", "Android 17 kutubxonasi", "Build Tools 36", "Build Tools 37-rc2", "Android 16 manba kodi", "Android Emulator", "CMake"])
        #expect(all.allSatisfy(\.isWhole) && all.map(\.size) == all.map(\.size).sorted(by: >))
        #expect(try names(things(map, "Android")) == ["Emulyator: Pixel 8", "cache"])
        // Without Android Studio nobody can remove it there, so nothing is said.
        let bare = disk([(sdk + "ndk/28.2.13676358/x", 29), (sdk + "emulator", 13), ("Library/Logs/x", 1)], installed: [:])
        #expect(try things(bare, "Library", "Android").allSatisfy { $0.about == nil })
        // The same kit in a folder of somebody's own.
        let own = disk([("dev/kit/ndk/28.2.13676358", 29), ("dev/kit/platforms/android-36", 6), ("dev/notes", 9)])
        #expect(try names(things(own, "dev", "Android")) == ["Android NDK 28.2", "Android 16 kutubxonasi"])
    }

    @Test func versionsOfAndroid() {
        #expect(["android-28", "android-30", "android-31", "android-32", "android-33", "android-36", "android-36.1", "android-37.0", "android-21"].map { DiskNames.android($0) } ==
                ["Android 9", "Android 11", "Android 12", "Android 12 (32)", "Android 13", "Android 16", "Android 16 (36.1)", "Android 17", "Android API 21"])
        #expect(DiskNames.android("extras") == nil && DiskNames.android("android-Baklava") == nil)
    }

    @Test func partsOfXcodeAndSteam() throws {
        let map = disk([("Library/Developer/Xcode/DerivedData/a", 121), ("Library/Developer/Xcode/Archives/a", 21), ("Library/Developer/CoreSimulator/Devices/a", 146), ("Library/Developer/Xcode/UserData/a", 2), ("Library/Caches/com.apple.dt.Xcode/a", 4),
                        ("Library/Application Support/Steam/steamapps/common/Hades", 200), ("Library/Application Support/Steam/steamapps/common/Dota", 100), ("Library/Application Support/Steam/logs", 1)])
        #expect(try names(things(map, "Library", "Xcode")) == ["Simulyatorlar", "Yiğiş natijalari", "Arxivlar", "com.apple.dt.Xcode", "UserData"])
        #expect(try names(things(map, "Library", "Steam")) == ["Hades", "Dota", "logs"])
    }

    @Test func foldersOfOnesOwn() throws {
        let map = disk([("Movies/Zoom/2026-08-14/video.mp4", 48), ("Movies/Trip/a.mov", 30), ("Movies/Trip/b.mov", 20), ("Movies/film.mov", 9), ("Course/all/videos/1.mp4", 9), ("Course/all/videos/2.mp4", 8), ("Pictures/One.photoslibrary", 90), ("Pictures/Two.photoslibrary", 20), ("Projects/shop/.claude/worktrees/x", 30), ("Projects/shop/src", 9), ("Projects/shop/.claude/worktrees/y", 30), (".Trash/a", 5), (".Trash/b", 5)],
                       apps: [("Xcode.app", 80), ("Xcode-beta.app", 90), ("Unity/Hub/Editor/6000.2.7f2/x", 70), ("Unity/Hub/Editor/6000.1.1f1/x", 60)],
                       files: ["Movies/Zoom/2026-08-14/video.mp4", "Movies/Trip/a.mov", "Movies/Trip/b.mov", "Movies/film.mov", "Course/all/videos/1.mp4", "Course/all/videos/2.mp4"])
        let movies = try things(map, "Movies")
        #expect(names(movies) == ["Trip", "Zoom", "film.mov"])
        // One film in folder after folder is that film, under the name somebody has given it.
        #expect(movies[1].isWhole && movies[1].heart.name == "video.mp4" && !movies[0].isWhole)
        // A folder with only one more in it is no step of its own.
        #expect(try names(things(map, "Course")) == ["1.mp4", "2.mp4"])
        #expect(try names(things(map, "Pictures")) == ["One", "Two"])
        #expect(try names(things(map, "Projects")) == ["Loyiha nusxalari", "src"])
        #expect(try names(things(map, "Savat")).count == 2)
        // Two versions of one app are two things.
        let apps = try things(map, "Applications")
        #expect(names(apps) == ["Unity", "Xcode-beta", "Xcode"] && apps[1].isWhole)
        #expect(try names(things(map, "Applications", "Unity")) == ["Unity 6000.2.7f2", "Unity 6000.1.1f1"])
    }

    @Test func smallThingsStayTogether() throws {
        let m = Maker()
        func shelf(_ name: String, _ id: String) -> DiskNode {
            let path = "/Users/a/Library/" + name
            return m.node(path, 0, [m.node(path + "/" + id, 20), DiskNode(id: 9000 + name.count, kind: .small, size: gb, count: 12)])
        }
        let map = m.map([m.node("/Users/a", 0, [m.node("/Users/a/Library", 0, [shelf("Caches", "com.spotify.client"), shelf("Containers", "com.docker.docker")]), m.node("/Users/a/Music", 5)], kind: .home)], installed: Self.apps)
        let all = try things(map, "Library")
        #expect(all.map(\.kind) == [.folder, .folder, .small] && all.last?.count == 24 && all.last?.size == 2 * gb)
    }

    /// What lies beside the person's folders goes by names as well.
    @Test func partsOfMacOS() throws {
        let m = Maker(), folders = "/private/var/folders"
        let passing = [m.tree("/private/tmp", [("claude-501/s", 200), ("build/x", 25)]), m.tree(folders, [("ab/cd/C/org.blender", 60), ("ab/cd/C/com.apple.Safari", 4), ("ab/cd/C/com.apple.dock", 1), ("ab/cd/T/com.spotify.client", 6), ("ab/cd/C/com.spotify.client", 5), ("zz", 2)]), m.node("/private/var/tmp", 1)]
        let assets = "/System/Library/AssetsV2/com_apple_MobileAsset_"
        let system = m.node("", 0, passing + [m.node(assets + "iOSSimulatorRuntime", 90), m.node(assets + "appleTVOSSimulatorRuntime", 50), m.node(assets + "MetalToolchain", 30), m.node("", 70, kind: .swap), m.node("", 350, kind: .macOS), m.node("", 420, kind: .guarded)], kind: .system)
        let map = DiskMap(root: m.node("", 0, [m.tree("/Users/a", [("Movies/x", 9)]), system, m.node("", 800, kind: .free)], kind: .disk), closed: 0, names: DiskNames(home: "/Users/a", installed: Self.apps))
        let whole = try #require(map.names.things(in: map.names.disk(map)).first { $0.kind == .system }), all = map.names.things(in: whole)
        #expect(whole.canOpen && all.reduce(0) { $0 + $1.size } == whole.size)
        #expect(all.map(\.kind) == [.guarded, .macOS, .folder, .folder, .swap, .folder, .folder])
        #expect(names(all.filter { $0.kind == .folder }) == ["Vaqtinça fayllar", "iOS simulyatori", "tvOS simulyatori", "Metal Toolchain"])
        #expect(all.filter(\.canOpen).map { $0.name.text(in: .uz) } == ["Vaqtinça fayllar"])
        let passed = try #require(all.first { $0.canOpen }), inside = map.names.things(in: passed)
        #expect(passed.places.count == 3 && inside.reduce(0) { $0 + $1.size } == passed.size)
        #expect(names(inside) == ["Claude", "org.blender", "build", "Spotify", "Safari", "macOS fayllari", ""])
        #expect(inside[3].places.count == 2 && inside.last?.kind == .small && !inside.contains(where: \.canOpen))
        #expect(all.filter { $0.about != nil }.count == 3)
        // What a section has found in it counts, and is found again.
        let spare = SpareRoom([("/private/tmp/claude-501/s/1", 150 * gb / 10)])
        #expect(spare.size(in: whole) == 15 * gb && map.names.loose(in: map.names.disk(map), spare).map { $0.name.text(in: .uz) } == ["Claude"])
    }

    /// The page of an app can clear what the app has put aside. Only its own inner name leads there: not a likeness of it, not one of macOS's own, not Cubeam's.
    @Test func passingFilesLeadToTheirApp() throws {
        let m = Maker(), ids = ["org.Blender": "Blender", "com.apple.dt.Xcode": "Xcode", "uz.cubeam.app": "Cubeam", "com.spotify.client": "Spotify"]
        let map = DiskMap(root: m.node("", 0, [m.node("", 0, [m.tree("/private/var/folders", [("ab/cd/C/org.blender", 45), ("ab/cd/T/org.blender", 3), ("ab/cd/C/org.blender.helper", 9), ("ab/cd/C/com.apple.dt.Xcode", 4), ("ab/cd/C/uz.cubeam.app", 2)]), m.tree("/private/tmp", [("com.spotify.client", 6)])], kind: .system)], kind: .disk),
                          closed: 0, names: DiskNames(home: "/Users/a", installed: ids, places: ids.mapValues { "/Applications/\($0).app" }))
        let all = try things(map, "", "Vaqtinça fayllar"), led = all.compactMap { t in map.names.app(keeping: t).map { (t.name.text(in: .uz), $0.path, $0.size) } }
        #expect(led.count == 1 && led[0] == ("Blender", "/Applications/Blender.app", 48 * gb / 10), "\(led)")
    }

    /// Letters by chance go, whatever a person or a program has meant stays.
    @Test func chanceIsNoName() throws {
        for (name, told) in [("flutter_tools.AbCdEf", "flutter_tools"), ("tmp.A1b2C3d4E5", "tmp"), ("cache-3f9a1c07be", "cache")] { #expect(DiskNames.named(name) == told) }
        for name in ["com.maker.App2Go", "com.unity3d.UnityEditor5.x", "node-compile-cache", "v8-compile-cache-501", "My-MacBook", "phpstan", "build-20261229", "Photos.noindex", "report.final2", "rv.aBc1", ".tmpA1b2C3", "6F9619FF-8B86-D011-B42D-00CF4FC964FF"] { #expect(DiskNames.named(name) == name) }
        let m = Maker(), one = m.tree("/private/tmp", [("flutter_tools.AbCdEf/a", 4), ("flutter_tools.GhIjKl/a", 3), ("tmp.A1b2C3d4E5/a", 2), ("own/a", 1)])
        let map = DiskMap(root: m.node("", 0, [m.node("", 0, [one], kind: .system)], kind: .disk), closed: 0, names: DiskNames(home: "/Users/a", installed: [:]))
        let all = try things(map, "", "Vaqtinça fayllar")
        #expect(names(all) == ["Flutter", "tmp", "own"] && all[0].places.count == 2 && all[0].size == 7 * gb / 10)
    }

    @Test func thingsOfOneNameSayWhereTheyLie() throws {
        let m = Maker()
        let map = m.map([m.tree("/Users/a", [("Library/Fonts/x", 10), ("Library/Google/x", 2), ("Library/Application Support/Google/GoogleUpdater", 30), ("Movies/x", 9)]), m.tree("/Library", [("Fonts/x", 5)])], installed: Self.apps)
        let all = try things(map), twins = map.names.twins(all)
        #expect(names(all.filter { twins[$0.id] != nil }) == ["Library", "Library"])
        #expect(all.compactMap { twins[$0.id]?.text(in: .uz) } == ["Uy papkasi", "Disk"])
        let home = try #require(all.first), inside = map.names.things(in: home), google = map.names.twins(inside)
        #expect(inside.compactMap { google[$0.id]?.text(in: .uz) } == (google.isEmpty ? [] : ["Application Support", "Library"]))
        #expect(map.names.twins([]).isEmpty && map.names.twins([home]).isEmpty)
    }

    /// Out of their folders two things of one program stand side by side, each of several places.
    @Test func looseTwinsSayWhereMostOfThemLies() throws {
        let m = Maker(), one = m.tree("/private/tmp", [("claude-501/a", 6), ("claude-502/b", 2), ("own/c", 20)])
        let home = m.tree("/Users/a", [("Library/Application Support/Claude/x", 5), ("Library/Caches/Claude/y", 3), ("Library/Fonts/x", 40)])
        let map = DiskMap(root: m.node("", 0, [home, m.node("", 0, [one], kind: .system)], kind: .disk), closed: 0, names: DiskNames(home: "/Users/a", installed: [:]))
        let found: [(String, Int64)] = [("/private/tmp/claude-501/a", 6), ("/private/tmp/claude-502/b", 2), ("/Users/a/Library/Application Support/Claude/x", 5), ("/Users/a/Library/Caches/Claude/y", 3)]
        let loose = map.names.loose(in: map.names.disk(map), SpareRoom(found.map { ($0.0, $0.1 * gb / 10) })), twins = map.names.twins(loose)
        #expect(names(loose) == ["Claude", "Claude"] && loose.allSatisfy { $0.places.count == 2 })
        #expect(loose.compactMap { twins[$0.id]?.text(in: .uz) } == ["Vaqtinça fayllar", "Application Support"])
    }

    /// The scan hands its own knowledge of the apps on.
    @Test func afterARealScan() async throws {
        let s = try Sandbox()
        try s.file("Library/Containers/com.docker.docker/Data/Docker.raw", bytes: 4_000_000)
        try s.file("Library/Caches/com.docker.docker/x", bytes: 1_000_000)
        try s.file("Movies/a.mov", bytes: 3_000_000)
        try s.file("Movies/b.mov", bytes: 2_000_000)
        let map = try await DiskMapScanner(s.workspace, fullAccess: true).scan(disk: nil) { _ in }
        #expect(try names(things(map)) == ["Library", "Movies"] || names(things(map)) == ["Movies", "Library"])
        #expect(try things(map, "Library").first?.places.count == 2)
    }
}
