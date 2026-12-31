import Darwin
import Foundation

/// Whether a temporary folder may hold something that exists nowhere else: notes, scripts, changes to code.
///
/// Nothing in a file says who wrote it, so the question is turned round. Known are only the things a program puts out by itself.
/// One file of any other sort, or a folder that does not open, and the person has to look.
enum HandWritten {
    /// Files by the ending of their names. A name without one says nothing. Not here on purpose: `svg`, which is written as text, and archives, which may hold anything.
    private static let madeByPrograms: Set<String> = [
        "png", "jpg", "jpeg", "gif", "webp", "avif", "heic", "bmp", "tiff", "ico", "icns", "ppm",
        "mp4", "mov", "m4v", "webm", "wav", "mp3", "m4a", "aac", "ogg", "caf", "ttf", "otf", "woff", "woff2",
        "log", "output", "out", "err", "pid", "sample", "ips",
        "o", "a", "so", "dylib", "dll", "class", "dex", "pyc", "pdb", "swiftmodule", "tsbuildinfo",
    ]
    /// Folders the Finder shows as one thing, all of them built.
    private static let built: Set<String> = ["app", "appex", "framework", "xcframework"]
    /// Made by a program as well, but the only record of one build or one test run: nothing makes the same again.
    private static let kept: Set<String> = ["xcarchive", "xcresult", "dSYM"]
    /// Whole apps for a phone in one file.
    private static let builtFiles: Set<String> = ["apk", "aab", "ipa"]

    private static func isMade(_ name: String) -> Bool {
        name == ".DS_Store" || madeByPrograms.contains((name as NSString).pathExtension.lowercased())
    }
    /// What a package manager or a build puts there, whatever lies inside. Plain words such as `build` are not enough: that one may be somebody's own.
    private static func isOfTool(_ url: URL) -> Bool { url.lastPathComponent == "site-packages" || WorktreeScanner.isCacheFolder(url, listed: false) }
    private static func isBuilt(_ url: URL) -> Bool {
        guard built.contains(url.pathExtension) else { return false }
        // Any folder may be called "narsa.app".
        return !["app", "appex"].contains(url.pathExtension) || ["Info.plist", "Contents/Info.plist"].contains { FileManager.default.fileExists(atPath: url.appending(path: $0).path) }
    }
    private static func isMade(folder path: String) -> Bool {
        let url = URL(filePath: path)
        return kept.contains(url.pathExtension) || isOfTool(url) || isBuilt(url)
    }
    /// Downloaded or built again when somebody needs it.
    static func isRebuilt(_ path: String, isFolder: Bool) -> Bool {
        let url = URL(filePath: path)
        return isFolder ? isOfTool(url) || isBuilt(url) : builtFiles.contains(url.pathExtension.lowercased())
    }

    /// The outermost of these below the folders a chat has there. In a repository only what tools name: a library or an app there may be a part of the work.
    static func rebuilt(in root: String) throws -> [String] {
        var st = stat(), out: [String] = []
        guard lstat(root, &st) == 0 else { return [] }
        let capacity = 128 * 1024, buffer = UnsafeMutableRawPointer.allocate(byteCount: capacity, alignment: 16)
        defer { buffer.deallocate() }
        var queue = [(path: root, inRepository: false)]
        while let (folder, isInside) = queue.popLast() {
            try Task.checkCancellation()
            var folders: [String] = [], files: [String] = [], inRepository = isInside
            _ = BulkMeasure.list(folder, st.st_dev, buffer, capacity) { e in
                if e.name == ".git" { inRepository = true } else if e.type == VDIR.rawValue { folders.append(folder + "/" + e.name) } else if e.type == VREG.rawValue { files.append(folder + "/" + e.name) }
            }
            if folder != root, !inRepository { out += files.filter { isRebuilt($0, isFolder: false) } }
            for f in folders {
                if folder != root, inRepository ? isOfTool(URL(filePath: f)) : isRebuilt(f, isFolder: true) { out.append(f) } else { queue.append((f, inRepository)) }
            }
        }
        return out.sorted()
    }

    /// Stops at the first such file. Links are passed over: what they lead to stays where it is.
    static func mayBe(in root: String) throws -> Bool {
        var st = stat()
        guard lstat(root, &st) == 0 else { return false }
        let capacity = 128 * 1024, buffer = UnsafeMutableRawPointer.allocate(byteCount: capacity, alignment: 16)
        defer { buffer.deallocate() }
        var queue = [root]
        while let folder = queue.popLast() {
            try Task.checkCancellation()
            var folders: [String] = [], found = false
            let opened = BulkMeasure.list(folder, st.st_dev, buffer, capacity) { e in
                if e.type == VDIR.rawValue { folders.append(folder + "/" + e.name) } else if e.type == VREG.rawValue, !isMade(e.name) { found = true }
            }
            if found || !opened { return true }
            queue += folders.filter { !isMade(folder: $0) }
        }
        return false
    }
}
