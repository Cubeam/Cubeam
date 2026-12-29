import CoreServices
import Foundation

/// From which app a program ran, by what it wrote down itself: its logs and its store of compiled code name files inside its own app.
/// The names of folders are not asked, and nothing the person wrote or opened is read: an editor's list of projects speaks of many apps that are not the editor.
enum OwnCode {
    private static let folders: Set<String> = ["log", "logs", "cacheddata", "cachedprofilesdata", "code cache"]
    private static let start = Array("/Applications/".utf8), end = Array(".app/Contents/".utf8)

    /// The apps, by their place, with the hours in which the files that name them were written.
    static func read(_ folder: String, files limit: Int = 60, bytes: Int = 256 << 10) -> [String: [Date]] {
        var found: [(path: String, at: Double)] = [], queue: [(path: String, level: Int, isOwn: Bool)] = [(folder, 0, false)], next = 0, seen = 0, st = stat()
        while next < queue.count, seen < 3000 {
            let (path, level, isOwn) = queue[next]; next += 1
            for n in (try? FileManager.default.contentsOfDirectory(atPath: path)) ?? [] {
                seen += 1
                let p = path + "/" + n
                guard lstat(p, &st) == 0 else { continue }
                if st.st_mode & S_IFMT == S_IFDIR {
                    let own = isOwn || folders.contains(n.lowercased())
                    // In other folders only the logs that lie right in them.
                    if own ? level < 6 : level < 1 { queue.append((p, level + 1, own)) }
                } else if st.st_mode & S_IFMT == S_IFREG, st.st_size > 0, isOwn || n.lowercased().hasSuffix(".log") { found.append((p, Double(st.st_mtimespec.tv_sec))) }
            }
        }
        var apps: [String: [Date]] = [:]
        // A few of each folder: one busy day of logs would hide all the rest.
        var taken: [String: Int] = [:]
        let some = found.sorted { ($1.at, $0.path) < ($0.at, $1.path) }.filter { taken[($0.path as NSString).deletingLastPathComponent, default: 0] += 1; return taken[($0.path as NSString).deletingLastPathComponent]! <= 3 }
        for f in some.prefix(limit) {
            guard let h = FileHandle(forReadingAtPath: f.path) else { continue }
            let d = (try? h.read(upToCount: bytes)) ?? Data(); try? h.close()
            for a in named(in: d) { apps[a, default: []].append(Date(timeIntervalSince1970: f.at)) }
        }
        return apps
    }
    static func named(in d: Data) -> Set<String> {
        var out: Set<String> = [], from = d.startIndex
        while let r = d.range(of: Data(start), in: from..<d.endIndex) {
            from = r.upperBound
            // "/System/Applications" and "/Volumes/Old/Applications" are other places.
            if r.lowerBound > d.startIndex { let b = d[r.lowerBound - 1]; if b >= 48 && b <= 57 || b >= 65 && b <= 90 || b >= 97 && b <= 122 || b > 127 || [46, 45, 95, 37].contains(b) { continue } }
            let part = d[r.lowerBound..<min(d.endIndex, r.upperBound + 200)]
            guard let e = part.range(of: Data(end)) else { continue }
            let text = String(decoding: d[r.lowerBound..<e.lowerBound], as: UTF8.self), app = (text.removingPercentEncoding ?? text) + ".app"
            if app.split(separator: "/").count <= 3, !app.contains(where: { $0.isNewline || $0.unicodeScalars.contains { $0.value < 32 } || "\"'<>\u{FFFD}".contains($0) }), !app.dropLast(4).contains(".app/") { out.insert(app) }
        }
        return out
    }
    /// An app of this name anywhere on the disks Spotlight knows: moved by the person, not removed.
    static func isAnywhere(_ app: String) -> Bool {
        let name = (app as NSString).lastPathComponent.replacing("\\", with: "\\\\").replacing("'", with: "\\'")
        guard let q = MDQueryCreate(nil, "kMDItemFSName == '\(name)'c" as CFString, nil, nil) else { return false }
        MDQuerySetMaxCount(q, 20)
        guard MDQueryExecute(q, CFOptionFlags(kMDQuerySynchronous.rawValue)) else { return false }
        return (0..<MDQueryGetResultCount(q)).contains { i in
            MDQueryGetResultAtIndex(q, i).flatMap { MDItemCopyAttribute(Unmanaged<MDItem>.fromOpaque($0).takeUnretainedValue(), kMDItemPath) as? String }.map { isOfPerson($0) && FileManager.default.fileExists(atPath: $0) } ?? false
        }
    }
    /// Where a person puts an app. The copy that a program fetched for itself and keeps among its own things (Discord) is a part of what it leaves behind.
    static func isOfPerson(_ app: String, home: String = NSHomeDirectory()) -> Bool { !app.contains("/.Trash") && !app.hasPrefix(home + "/Library/") }
}
