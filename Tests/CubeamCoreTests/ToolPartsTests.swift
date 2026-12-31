import Foundation
import Testing
@testable import CubeamCore

/// Parts of SDKs and libraries are nobody's large files. What a person has, and what their own project has built, still is.
@Suite struct ToolPartsTests {
    /// Folders as their installers lay them out, each with a command that can be run.
    private func lay(_ s: Sandbox) throws {
        func command(_ path: String) throws {
            let url = try s.file(path)
            try s.fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        }
        // Flutter: a repository of its own, its commands are scripts, and everything heavy lies under `bin`.
        for v in ["flutter", "flutter-3.50.0"] {
            try command("development/\(v)/bin/flutter")
            for p in [".git/HEAD", "pubspec.yaml", "bin/cache/pkg/sky_engine/pubspec.yaml"] { try s.file("development/\(v)/\(p)") }
        }
        // Java, Qt for iOS, Go, a database and an own prefix.
        for p in ["Downloads/jdk-21/bin/java", "Qt/6.9.0/ios/bin/qmake", "go/bin/gopls", "tools/mongodb/bin/mongod", "opt/bin/ffmpeg"] { try command(p) }
        for p in ["Downloads/jdk-21/lib/a", "Qt/6.9.0/ios/lib/a", "go/pkg/mod/cache/download/a", "go/pkg/mod/x.org/lib@v1/go.mod", "opt/share/a"] { try s.file(p) }
        try s.file("Android/sdk/system-images/android-36/source.properties").rewrite("Pkg.Desc=System Image\nPkg.Revision=4")
        try s.file("miniconda3/conda-meta/history")
        try s.file("Projects/ai/pyproject.toml")
        try s.file("Projects/ai/venv/pyvenv.cfg")
        for p in ["HEAD", "objects/a", "refs/a"] { try s.file("fvm/cache.git/\(p)") }
        // The person's own work.
        try s.file("Projects/app/.git/HEAD")
        try s.file("Projects/net/net.csproj")
        try s.file("Projects/net/.git/HEAD")
        try s.file("Projects/engine/CMakeLists.txt")
        try command("Projects/engine/build/bin/engine")
        try command("Projects/shop/bin/rails")
        for p in ["Gemfile", "lib/a", ".git/HEAD"] { try s.file("Projects/shop/\(p)") }
        try command("Projects/server/bin/server")
        try s.file("Projects/server/go.mod")
        try s.file("go/src/me/shop/go.mod")
        // A folder of scripts beside something large, and a stray file of a known name.
        try command("Sinov/bin/start")
        try s.file("Loyiha/source.properties").rewrite("rang=moviy")
    }

    private static let parts = [
        "development/flutter/bin/cache/artifacts/engine/android-arm64/flutter.jar",
        "development/flutter-3.50.0/bin/cache/artifacts/engine/ios/Flutter.xcframework/ios-arm64/dSYMs/Flutter.framework.dSYM",
        "development/flutter/bin/cache/pkg/sky_engine/lib/_embedder.dill",
        "Downloads/jdk-21/lib/modules", "Qt/6.9.0/ios/lib/libQt6WebEngine.a", "go/pkg/mod/x.org/lib@v1/libx.a", "go/bin/gopls", "tools/mongodb/bin/mongod", "opt/share/model.bin",
        "Android/sdk/system-images/android-36/google_apis/arm64-v8a/system.img",
        "miniconda3/lib/libtorch.dylib", "miniconda3/envs/ai/lib/libtorch.dylib", "Projects/ai/venv/lib/python3.12/site-packages/torch/lib/libtorch_cpu.dylib",
        "Projects/app/ios/Pods/WebRTC/WebRTC.framework", "Projects/app/Frameworks/Maps.xcframework/ios-arm64/libMaps.a", "fvm/cache.git/objects/pack/pack-1.pack",
    ]
    private static let own = [
        "Movies/film.mov", "Downloads/burp.jar", "Desktop/Figma.dmg", "whisper/ggml-large.bin",
        // Built by the person's own project, so it is made again.
        "Projects/app/build/app/outputs/flutter-apk/app-debug.apk", "Projects/app/build/ios/Runner.xcframework/ios-arm64/Runner.framework",
        "Projects/net/bin/Release/net10.0/publish/net", "Projects/engine/build/bin/engine", "Projects/server/bin/server",
        // Data that lies in a project.
        "Projects/app/storage/logs/laravel.log", "Projects/shop/storage/production.sqlite3", "Projects/engine/data/weights.bin", "go/src/me/shop/base.db",
        // Beside commands, but not theirs.
        "Sinov/models/llama.gguf", "Loyiha/baza.db",
        // A person's own even among the parts of a tool.
        "miniconda3/dars.mp4", "development/flutter/bin/cache/yozuv.zip", "tools/mongodb/bin/mongod.log",
    ]

    @Test func aPartOfAToolIsNotAFileOfThePerson() throws {
        let s = try Sandbox(), home = s.workspace.home, tools = ToolParts(home: home)
        try lay(s)
        for p in Self.parts { #expect(tools.holds(home.appending(path: p)), "\(p)") }
        for p in Self.own { #expect(!tools.holds(home.appending(path: p)), "\(p)") }
        // Asked in another order, and each by itself.
        for p in Self.own.reversed() + Self.parts { #expect(ToolParts.holds(home.appending(path: p), home: home) == Self.parts.contains(p), "\(p)") }
        #expect(!tools.holds(URL(filePath: "/opt/homebrew/bin/x")))
    }

    @Test func listSearchAndGuardAgree() async throws {
        let s = try Sandbox(), home = s.workspace.home, big = Int(LargeFileScanner.minimum) + 1
        try lay(s)
        let part = try s.file(Self.parts[0], bytes: big), symbols = home.appending(path: Self.parts[1]), film = try s.file("Movies/flutter.mov", bytes: big), apk = try s.file(Self.own[4], bytes: big)
        try s.file(Self.parts[1] + "/Contents/a", bytes: big)
        let found = try await LargeFileScanner(s.workspace).scan { _ in }
        #expect(Set(found.map(\.url.path)) == [film.path, apk.path])
        let named = EverydayFiles(s.workspace).find(SmartQuery("flutter")).map(\.url.path)
        #expect(named.contains(film.path) && !named.contains(part.path))
        let g = SafetyGuard(s.workspace)
        func item(_ u: URL) -> CleanItem { CleanItem(url: u, kind: .largeFile, name: "", group: "", size: 1, verdict: .review) }
        for u in [part, symbols] { #expect(throws: SafetyError.protectedPlace) { try g.check(item(u)) } }
        for u in [film, apk] { #expect(throws: Never.self) { try g.check(item(u)) } }
    }

    /// What a tool builds is one row, and what a project or a built program cannot do without is none.
    @Test func whatAProjectBuildsIsOneRowAndItsPiecesAreNone() async throws {
        let s = try Sandbox(), home = s.workspace.home, big = Int(LargeFileScanner.minimum) + 1
        for p in ["app/pubspec.yaml", "app/android/build.gradle", "tool/Cargo.toml", "engine/CMakeLists.txt", "engine/build/CMakeCache.txt", "desk/package.json", "game/ProjectSettings/ProjectVersion.txt",
                  "game/Assets/Sahna/yoruglik.exr.meta", "world/World.uproject", "Zal/Zal ekrani.exe"] { try s.file("Projects/" + p) }
        let folders = ["app/build", "app/android/build", "tool/target", "engine/build", "game/Library"].map { "Projects/" + $0 }
        for f in folders { try s.file(f + "/ichki/a.so", bytes: big); try s.file(f + "/ichki/b.so", bytes: big) }
        let pieces = try ["game/Assets/Sahna/yoruglik.exr", "world/Content/Odam.uasset", "Zal/Zal ekrani_Data/resources.assets.resS"].map { try s.file("Projects/" + $0, bytes: big) }
        // Somebody's own: beside a project, in a `build` that may hold more than a build, and with nothing that says what it is.
        let own = try ["game/suratga-oliş.mov", "game/Builds/oyin.apk", "game/Assets/yangi.mov", "desk/build/fon.psd", "Content/film.mov", "build/arxiv.zip"].map { try s.file("Projects/" + $0, bytes: big) }
        try s.file("Projects/desk/node_modules/x/a.node", bytes: big)

        let found = try await LargeFileScanner(s.workspace).scan { _ in }, built = found.filter { Reason.of($0) == .builds }
        #expect(Set(found.map(\.url.path)) == Set(own.map(\.path) + folders.map { home.appending(path: $0).path }))
        #expect(Set(built.map(\.name)) == ["app/build", "android/build", "tool/target", "engine/build", "game/Library"])
        #expect(built.allSatisfy { $0.size >= 2 * Int64(big) && $0.verdict == .review && !$0.preselected })

        let g = SafetyGuard(s.workspace)
        for i in found { #expect(throws: Never.self, "\(i.url.path)") { try g.check(i) } }
        func item(_ u: URL) -> CleanItem { CleanItem(url: u, kind: .largeFile, name: "", group: "", size: 1, verdict: .review) }
        let folderOfTheirs = ["Projects/app", "Projects/desk/build", "Projects/build", "Projects/game/Assets", "Projects/game/Builds"].map { home.appending(path: $0) }
        for u in pieces + folderOfTheirs + [home.appending(path: "Projects/game/Library/ichki/a.so")] { #expect(throws: SafetyError.protectedPlace, "\(u.path)") { try g.check(item(u)) } }

        let one = try #require(built.first { $0.name == "app/build" }), removed = try await s.remover().moveToTrash(one)
        #expect(!s.exists(one.url) && s.exists(removed.trashed) && s.exists(home.appending(path: "Projects/app/pubspec.yaml")))
    }

    /// A build comes back, the release that went out and what somebody saved there do not.
    @Test func whatNoBuildBringsBackIsFoundInABuildFolder() throws {
        let s = try Sandbox(), home = s.workspace.home
        func look(_ name: String, _ files: [String]) throws -> BuildInside? {
            try s.file("Projects/\(name)/pubspec.yaml")
            for f in files { try s.file("Projects/\(name)/build/\(f)") }
            return try BuildInside.look(in: home.appending(path: "Projects/\(name)/build"), home: home, git: s.git)
        }
        #expect(try look("toza", ["app/outputs/flutter-apk/app-debug.apk", "app/a.so", "cache.dill", "log.txt", "belgi/a.png", "x/mapping.txt"]) == nil)
        for (n, f) in ["Dars-1.1.0+7.aab", "ios/ipa/Dars.ipa", "ios/archive/Runner.xcarchive/Info.plist", "app/outputs/flutter-apk/app-release.apk", "app/outputs/mapping/release/mapping.txt"].enumerated() {
            #expect(try look("reliz\(n)", [f]) == .release, "\(f)")
        }
        #expect(try look("film", ["namoyiş.mov"]) == .work)
        #expect(try look("eslatma", ["reja.md"]) == .work)
        // A folder that does not open may hold anything.
        try s.file("Projects/yopiq/build/ichki/a.so")
        let closed = home.appending(path: "Projects/yopiq/build/ichki").path
        try s.fm.setAttributes([.posixPermissions: 0], ofItemAtPath: closed)
        defer { try? s.fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: closed) }
        #expect(try look("yopiq", []) == .unread)
        // Unity's own folder, and one that is no build folder at all.
        try s.file("Projects/oyin/ProjectSettings/ProjectVersion.txt"); try s.file("Projects/oyin/Temp/__Backupscenes/0.backup")
        #expect(try BuildInside.look(in: home.appending(path: "Projects/oyin/Temp"), home: home, git: s.git) == .scene)
        // On the way to the finished app, which Unity puts elsewhere.
        try s.file("Projects/oyin/Library/Bee/Android/launcher-release.apk")
        #expect(try BuildInside.look(in: home.appending(path: "Projects/oyin/Library"), home: home, git: s.git) == nil)
        #expect(try BuildInside.look(in: home.appending(path: "Projects/oyin"), home: home, git: s.git) == nil)
    }

    @Test func gitSaysWhatInABuildFolderIsWork() throws {
        let s = try Sandbox(), home = s.workspace.home, repo = try s.repository(), build = repo.appending(path: "app/build")
        func look(_ git: Git?) throws -> BuildInside? { try BuildInside.look(in: build, home: home, git: git) }
        try s.file("app/pubspec.yaml", in: repo); try s.file("app/build/a.so", in: repo)
        #expect(try look(s.git) == .work)
        try Data("build/\n".utf8).write(to: repo.appending(path: ".gitignore"))
        #expect(try look(s.git) == nil)
        // Nobody to ask.
        #expect(try look(nil) == .unread)
        try s.git.run(["add", "-f", "app/build/a.so"], in: repo)
        #expect(try look(s.git) == .work)
    }

    @Test func aReleaseIsToldNeverProposedAndLookedForAgain() async throws {
        let s = try Sandbox(), big = Int(LargeFileScanner.minimum) + 1
        for n in ["eski", "yangi", "reliz"] { try s.file("Projects/\(n)/pubspec.yaml"); try s.file("Projects/\(n)/build/a.so", bytes: big) }
        try s.file("Projects/reliz/build/Dars.aab")
        var items = try await LargeFileScanner(s.workspace).scan { _ in }
        func at(_ n: String) throws -> Int { try #require(items.firstIndex { $0.url.path.contains("/\(n)/") }) }
        let old = try at("eski"), new = try at("yangi"), release = try at("reliz")
        #expect(items[release].inside == .release && Reason.of(items[release]) == nil && items[old].inside == nil)
        let now = Date()
        for i in items.indices { items[i].lastUsed = now.addingTimeInterval(-60 * 86_400) }
        items[new].lastUsed = now.addingTimeInterval(-3 * 86_400)
        var source = Finding.Source(home: s.workspace.home); source.items = items
        #expect(Choice.of(source, now: now).flatMap(\.items).map(\.id) == [items[old].id])

        // Asked about by its place, it is what lies there and nothing else, and what is in it is said.
        #expect(Finding.may("reliz/build", source, now).kind == .may(.noted(BuildInside.release.words), name: "reliz/build", size: items[release].size))
        #expect(Finding.may("reliz/build", source, now).look.isEmpty && Finding.may("eski/build", source, now).look.map(\.id) == [items[old].id])
        #expect(Finding.may("begona_mobile_app/build", source, now).kind == .unclear("begona_mobile_app/build"))

        // Came in after the list was made.
        try s.file("Projects/eski/build/Dars.ipa")
        await #expect(throws: SafetyError.changedSinceScan(BuildInside.release.words)) { try await s.remover().moveToTrash(items[old]) }
        #expect(s.exists(items[old].url))
        // Told and ticked by hand, it goes.
        _ = try await s.remover().moveToTrash(items[release])
        #expect(!s.exists(items[release].url))
    }

    /// Two versions of one tool hold many equal files, and each needs its own.
    @Test func equalPartsOfToolsAreNoCopies() async throws {
        let s = try Sandbox()
        try lay(s)
        for v in ["Downloads/jdk-21", "miniconda3/envs/ai", "opt"] { try s.file("\(v)/lib/src.zip", bytes: 2_000_000) }
        for p in ["Documents/hisobot.pdf", "Downloads/hisobot (1).pdf"] { try s.file(p, bytes: 1_500_000) }
        let found = try await CopyScanner(s.workspace).scan { _ in }
        #expect(Set(found.map(\.name)) == ["hisobot.pdf", "hisobot (1).pdf"])
    }
}

private extension URL {
    func rewrite(_ text: String) throws { try Data(text.utf8).write(to: self) }
}
