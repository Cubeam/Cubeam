import Darwin
import Foundation

/// Tells a file of the person from a part of something programmers work with: an SDK, a language, a library a project is built from.
/// Such a thing goes whole, by its own uninstaller or by hand. One file taken out of it frees a little and stops somebody's work, so a part is never offered.
///
/// Known by how these things lie on the disk, never by the name of the product: commands in `bin` beside their libraries, the receipt an installer leaves, the store of a package manager.
/// What a person's own project has built is no part. It is made again by the next build.
final class ToolParts {
    private let home: String
    private var known: [String: Bool] = [:]
    init(home: URL) { self.home = home.path }

    /// A film, a table, a log or an archive is somebody's own wherever it lies.
    static func holds(_ url: URL, home: URL) -> Bool { ToolParts(home: home).holds(url) }
    func holds(_ url: URL) -> Bool { isPiece(url.path) || !Self.isPersonal(url) && isInTool((url.path as NSString).deletingLastPathComponent, directly: url.path) }

    static func isPersonal(_ url: URL) -> Bool {
        // By name, for macOS takes a library of Java and any `.bin` for an archive too.
        return archives.contains(url.pathExtension.lowercased()) || [.video, .picture, .sound, .document].contains(FileSort.of(url))
    }
    private static let archives: Set<String> = ["zip", "rar", "7z", "tar", "tgz", "gz", "bz2", "xz", "zst"]

    // MARK: Pieces of a game

    /// Without this file a project or a program that was built from it does not open any more. Here a picture or a sound is a piece too.
    private func isPiece(_ file: String) -> Bool {
        var at = (file as NSString).deletingLastPathComponent
        while at.hasPrefix(home + "/") {
            let name = (at as NSString).lastPathComponent, over = (at as NSString).deletingLastPathComponent
            switch name {
            // Unity writes a paper beside everything it has taken in.
            case "Assets", "Packages": if Self.has(over, "ProjectSettings/ProjectVersion.txt"), access(file + ".meta", F_OK) == 0 { return true }
            case "Library", "Temp", "Obj": if Self.has(over, "ProjectSettings/ProjectVersion.txt") { return true }
            case "Content": if isUnreal(over) { return true }
            default:
                // What Unity builds is a program and its data beside it, under one name.
                if name.hasSuffix("_Data") { let program = over + "/" + name.dropLast(5); if [".exe", ".x86_64"].contains(where: { access(program + $0, F_OK) == 0 }) { return true } }
            }
            at = over
        }
        return false
    }
    private var unreal: [String: Bool] = [:]
    private func isUnreal(_ folder: String) -> Bool {
        if let answer = unreal[folder] { return answer }
        let answer = ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? []).contains { $0.hasSuffix(".uproject") }
        unreal[folder] = answer
        return answer
    }

    /// A folder a tool has made from somebody's project and makes anew by itself: the list shows it as one row, for a file of it means nothing to anybody.
    /// Only where the tool itself would empty it. `build` beside a `package.json` can hold pictures somebody drew for the installer, so that is not enough.
    static func isBuildFolder(_ folder: URL) -> Bool {
        let path = folder.path, over = (path as NSString).deletingLastPathComponent
        func beside(_ names: String...) -> Bool { names.contains { has(over, $0) } }
        switch folder.lastPathComponent {
        case "build": return beside("pubspec.yaml", "build.gradle", "build.gradle.kts", "settings.gradle", "settings.gradle.kts") || beside("CMakeLists.txt") && has(path, "CMakeCache.txt")
        case "target": return beside("Cargo.toml", "pom.xml")
        case "Library", "Temp", "Obj": return beside("ProjectSettings/ProjectVersion.txt")
        case let name: return name.hasPrefix("cmake-build-") && has(path, "CMakeCache.txt")
        }
    }

    // MARK: Folders

    /// Folders of a package manager. Whatever lies in them was fetched, also what looks like a project of its own.
    private static let stores: Set<String> = ["node_modules", "bower_components", "Pods", "Carthage", "site-packages"]
    /// Folders that are one thing to those who use them, though Finder shows what is inside.
    private static let wholes: Set<String> = ["xcframework", "artifactbundle", "sdk", "xctoolchain", "toolchain", "jdk"]
    /// What an installer writes down about what it has put there: Conda, a Python environment, Homebrew, Unity.
    private static let receipts = ["conda-meta", "pyvenv.cfg", "INSTALL_RECEIPT.json", "PlaybackEngines"]
    /// What commands bring with them. A `bin` alone may be anybody's folder of scripts.
    private static let companions = ["lib", "lib64", "libs", "libexec", "share", "include", "pkg", "jars"]
    /// Where builds put what they make.
    private static let outputs: Set<String> = ["build", "builds", "out", "dist", "target", "deriveddata"]
    /// The person's own work is known by one of these.
    static let projects: Set<String> = [
        ".git", ".hg", ".svn", "package.json", "Package.swift", "composer.json", "pubspec.yaml", "Cargo.toml", "go.mod", "pyproject.toml", "requirements.txt",
        "Gemfile", "pom.xml", "build.gradle", "build.gradle.kts", "settings.gradle", "CMakeLists.txt", "Makefile", "ProjectSettings", "node_modules", "Podfile", "project.godot",
    ]

    private static func has(_ folder: String, _ name: String) -> Bool { access(folder + "/" + name, F_OK) == 0 }
    private static func isProject(_ folder: String) -> Bool { projects.contains { has(folder, $0) } }
    private static func isRepository(_ folder: String) -> Bool { [".git", ".hg", ".svn"].contains { has(folder, $0) } }

    /// The folders above a file, the nearest first. The home folder and the Mac's own folders in it are nobody's tool, whatever lies in them.
    private func above(_ folder: String) -> [String] {
        guard folder.hasPrefix(home + "/") else { return [] }
        var out: [String] = [], at = folder
        while at.count > home.count + 1 { out.append(at); at = (at as NSString).deletingLastPathComponent }
        if let top = out.last, ProjectScanner.ordinary.contains((top as NSString).lastPathComponent) { out.removeLast() }
        return out
    }

    private func isInTool(_ folder: String, directly file: String) -> Bool {
        // What lies in the `bin` of a project without anything between is what that project has made.
        if (folder as NSString).lastPathComponent == "bin", Self.isProject((folder as NSString).deletingLastPathComponent) { return false }
        if let answer = known[folder] { return answer }
        let answer = look(above(folder))
        known[folder] = answer
        return answer
    }

    private func look(_ folders: [String]) -> Bool {
        var isOwnWork = false
        for (i, folder) in folders.enumerated() {
            if Self.isStore(folder) || Self.hasReceipt(folder) || Self.isCommands(folder) { return !Self.isBuilt(folders[i...]) }
            // Everything of a repository without a working copy is in these few files.
            if Self.has(folder, "HEAD"), Self.has(folder, "objects"), Self.has(folder, "refs") { return true }
            if Self.isRepository(folder) { return false }
            isOwnWork = isOwnWork || Self.isProject(folder)
            if !isOwnWork, Self.isCommands(folder + "/bin"), Self.companions.contains(where: { Self.has(folder, $0) }) { return !Self.isBuilt(folders[i...]) }
        }
        return false
    }

    private static func isStore(_ folder: String) -> Bool {
        let name = (folder as NSString).lastPathComponent
        if stores.contains(name) || wholes.contains((name as NSString).pathExtension.lowercased()) { return true }
        return switch name {
        case "vendor": has(folder, "autoload.php") || has(folder, "modules.txt")
        case "mod": has(folder, "cache/download") // Go
        default: false
        }
    }

    private static func hasReceipt(_ folder: String) -> Bool {
        if receipts.contains(where: { has(folder, $0) }) { return true }
        // Every package of an Android SDK has one, but a file of this name can also be somebody's own.
        guard let file = FileHandle(forReadingAtPath: folder + "/source.properties") else { return false }
        defer { try? file.close() }
        return (try? file.read(upToCount: 4096)).map { String(decoding: $0, as: UTF8.self).contains("Pkg.") } ?? false
    }

    /// A `bin` with a program or a script in it that can be run. One that holds only folders, such as `bin/Release`, is where a build puts things.
    private static func isCommands(_ folder: String) -> Bool {
        guard folder.hasSuffix("/bin"), let list = opendir(folder) else { return false }
        defer { closedir(list) }
        while let entry = readdir(list) {
            let name = withUnsafePointer(to: &entry.pointee.d_name) { $0.withMemoryRebound(to: CChar.self, capacity: Int(NAME_MAX) + 1) { String(cString: $0) } }
            var st = stat()
            // Through links: Homebrew and Python environments have nothing else there.
            if !name.hasPrefix("."), stat(folder + "/" + name, &st) == 0, st.st_mode & S_IFMT == S_IFREG, st.st_mode & S_IXUSR != 0 { return true }
        }
        return false
    }

    /// Somewhere above it is the output folder of a project, so all of it was built there.
    private static func isBuilt(_ folders: ArraySlice<String>) -> Bool {
        folders.contains { f in
            let name = (f as NSString).lastPathComponent.lowercased()
            return (outputs.contains(name) || name.hasPrefix("cmake-build-")) && isProject((f as NSString).deletingLastPathComponent)
        }
    }

    /// For whoever walks from the top and reads the names on the way: the whole folder can be passed over.
    static func isTool(_ folder: String, holding names: (String) -> Bool) -> Bool {
        let name = (folder as NSString).lastPathComponent
        if isStore(folder) || name == "bin" && isCommands(folder) || receipts.contains(where: names) || names("source.properties") && hasReceipt(folder) { return true }
        return names("bin") && companions.contains(where: names) && isCommands(folder + "/bin")
    }
}
