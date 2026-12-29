import CryptoKit
import Foundation

/// What lies in a worktree and in no commit, because git was told to look past it.
struct OwnFiles: Sendable, Equatable {
    struct File: Sendable, Equatable { let path: String, size: Int64; var isFolder = false, stamp: String? }
    /// Small ones, `.env` and the like. They are laid aside before the worktree goes.
    var small: [File] = []
    /// Large or unclear, and found nowhere else. Nobody but the person can say what they are worth.
    var onlyHere: [File] = []
    /// Large, with the same contents in the main folder. Brought back from there.
    var same: [String] = []
    /// Submodules that were filled. Git opens a worktree with empty ones.
    var modules: [String] = []

    static let smallFile: Int64 = 10_000_000, smallPlace: Int64 = 20_000_000, smallAll: Int64 = 100_000_000, most = 5000

    /// Goes by what git itself names, a file or a folder at a time. Whatever tools fill by themselves is left out.
    /// `nested` are submodules and the like: git says nothing of what it hides in them unless it is asked right there.
    static func read(_ url: URL, repository: URL, git: Git, nested: [URL] = []) throws -> OwnFiles {
        var out = OwnFiles(), budget: Int64 = 3_000_000_000, places: [String] = []
        for folder in [url] + nested where folder == url || !isInsideCache(folder, of: url) {
            let above = folder == url ? "" : String(folder.path.dropFirst(url.path.count).drop { $0 == "/" }) + "/"
            if folder != url { out.modules.append(String(above.dropLast())) }
            for named in try git.run(["ls-files", "--others", "--ignored", "--exclude-standard", "--directory", "-z"], in: folder).split(separator: "\0") {
                let place = above + (named.hasSuffix("/") ? String(named.dropLast()) : String(named))
                if !places.contains(where: { place == $0 || place.hasPrefix($0 + "/") }) { places.append(place) }
            }
        }
        func isSame(_ relative: String, _ size: Int64) -> Bool {
            guard budget > size else { return false }
            budget -= size
            return FileManager.default.contentsEqual(atPath: url.appending(path: relative).path, andPath: repository.appending(path: relative).path)
        }
        /// What is in these files at this moment. nil when one of them has just gone: then nobody can have been asked about it.
        func stamp(_ files: [File]) -> String? {
            var hash = SHA256()
            for f in files.sorted(by: { $0.path < $1.path }) {
                guard let s = FileStamp(url.appending(path: f.path)) else { return nil }
                hash.update(data: Data("\(f.path)\0\(s.mark.node) \(s.mark.born) \(s.size) \(s.modified)\0".utf8))
            }
            return hash.finalize().map { String(format: "%02x", $0) }.joined()
        }
        for place in places {
            var small: [File] = [], large: [File] = [], product: String?
            try TreeWalker.walk(url.appending(path: place)) { e in
                if e.isDirectory {
                    if product == nil, isProduct(URL(filePath: e.path)) { product = e.path + "/" }
                    return WorktreeScanner.isCacheFolder(URL(filePath: e.path), listed: e.level == 0) ? .skipChildren : .go
                }
                if isMadeByTools(e.name) { return .go }
                if let product, e.path.hasPrefix(product), !isData(e.name) { return .go }
                let f = File(path: String(e.path.dropFirst(url.path.count).drop { $0 == "/" }), size: e.allocated)
                if e.allocated <= smallFile { small.append(f) } else if isSame(f.path, f.size) { out.same.append(f.path) } else { large.append(f) }
                return .go
            }
            let sum = total(small)
            // Thousands of small files are somebody's work as well, a folder of pictures perhaps.
            if sum > smallPlace || small.count > most {
                out.onlyHere.append(File(path: place, size: sum + total(large), isFolder: true, stamp: stamp(small + large)))
            } else {
                out.small += small
                out.onlyHere += large.map { f in File(path: f.path, size: f.size, stamp: stamp([f])) }
            }
        }
        // Many modest places can add up too. The largest of them are asked about, until the rest is small.
        var sum = total(out.small)
        if sum > smallAll || out.small.count > most {
            let tops: [String: [File]] = Dictionary(grouping: out.small) { f in f.path.split(separator: "/").first.map { String($0) } ?? f.path }
            let places: [File] = tops.map { t in File(path: t.key, size: total(t.value), isFolder: t.value.first?.path != t.key) }.sorted { $0.size > $1.size }
            for place in places where sum > smallAll || out.small.count > most {
                let files = tops[place.path] ?? [], gone = Set(files.map { $0.path })
                out.onlyHere.append(File(path: place.path, size: place.size, isFolder: place.isFolder, stamp: stamp(files)))
                out.small.removeAll { gone.contains($0.path) }
                sum -= place.size
            }
        }
        out.onlyHere.sort { $0.size > $1.size }
        return out
    }

    /// A package a tool has fetched into a folder of its own.
    private static func isInsideCache(_ folder: URL, of root: URL) -> Bool {
        var up = folder.deletingLastPathComponent()
        while up.path.count > root.path.count {
            if WorktreeScanner.isCacheFolder(up, listed: false) { return true }
            up.deleteLastPathComponent()
        }
        return false
    }
    private static func total(_ files: [File]) -> Int64 { files.reduce(0) { $0 + $1.size } }

    /// `bin` and `obj` of .NET, which a build fills anew. A program run from there may have kept something beside itself, so its data is still looked at.
    private static func isProduct(_ folder: URL) -> Bool {
        guard ["bin", "obj"].contains(folder.lastPathComponent) else { return false }
        let beside = (try? FileManager.default.contentsOfDirectory(atPath: folder.deletingLastPathComponent().path)) ?? []
        return beside.contains { name in [".csproj", ".fsproj", ".vbproj"].contains { name.hasSuffix($0) } }
    }
    private static func isData(_ name: String) -> Bool {
        let n = name.lowercased()
        return n.hasPrefix(".env") || n.hasPrefix("secrets") || [".db", ".sqlite", ".sqlite3", ".mdf", ".pfx", ".pem", ".key", ".user"].contains { n.hasSuffix($0) }
    }
    private static func isMadeByTools(_ name: String) -> Bool { WorktreeScanner.isToolFile(name) || name.hasSuffix(".cache") }
}
