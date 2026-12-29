import Foundation

/// Whether what a launch file starts is still there. "Missing" is said only when it is proven; whatever cannot be known is left alone.
struct LostFinder {
    enum Finding: Equatable {
        case here, unknown
        /// Not there at least since then.
        case missing(since: Date)
        /// On a disk that is not connected.
        case away(disk: String)
    }
    /// A script may be on its way to another place, or a disk slow to wake up.
    static let patience: TimeInterval = 3 * 86_400
    /// Tools make these anew, so for a while they may be gone.
    private static let remade: Set<String> = ["node_modules", "vendor", ".venv", "venv", "build", ".build", "target", "dist", "out", "Pods", "DerivedData"]

    let home: String
    var volumes = "/Volumes"

    func look(_ path: String, depth: Int = 0) -> Finding {
        guard path.hasPrefix("/"), depth < 8, let parts = Self.parts(path) else { return .unknown }
        if ["/Library/Mobile Documents", "/Library/CloudStorage"].contains(where: { path.hasPrefix(home + $0) }) || ["/opt/homebrew/", "/usr/local/"].contains(where: path.hasPrefix) { return .unknown }
        var at = "", st = stat()
        for (i, part) in parts.enumerated() {
            let next = at + "/" + part
            guard lstat(next, &st) == 0 else {
                guard errno == ENOENT else { return .unknown }
                if at == volumes { return .away(disk: part) }
                return parts[...i].contains(where: Self.remade.contains) ? .unknown : missing(from: at)
            }
            if st.st_mode & S_IFMT == S_IFLNK {
                guard let to = try? FileManager.default.destinationOfSymbolicLink(atPath: next) else { return .unknown }
                return look(([to.hasPrefix("/") ? to : at + "/" + to] + parts[(i + 1)...]).joined(separator: "/"), depth: depth + 1)
            }
            at = next
        }
        return .here
    }

    /// The folder it should be in is there, can be read, and is on the disk of the person's own files.
    private func missing(from folder: String) -> Finding {
        // To look into these macOS would ask the person first.
        if WorktreeScanner.guarded.contains(where: { folder == home + "/" + $0 || folder.hasPrefix(home + "/" + $0 + "/") }) { return .unknown }
        var st = stat(), own = stat()
        guard !folder.isEmpty, stat(folder, &st) == 0, stat(home, &own) == 0, st.st_dev == own.st_dev, let d = opendir(folder) else { return .unknown }
        closedir(d)
        // Whatever comes into a folder or leaves it moves this date on, and nobody can set it back.
        return .missing(since: Date(timeIntervalSince1970: TimeInterval(st.st_ctimespec.tv_sec)))
    }

    /// Without "." and "..", which is right as long as no link stands before them, and links are followed one by one.
    private static func parts(_ path: String) -> [String]? {
        var out: [String] = []
        for p in path.split(separator: "/") where p != "." {
            if p == ".." { guard !out.isEmpty else { return nil }; out.removeLast() } else { out.append(String(p)) }
        }
        return out
    }
}
