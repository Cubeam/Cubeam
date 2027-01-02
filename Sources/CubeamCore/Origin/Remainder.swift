import Foundation

/// Looks once more where an app kept its things, after it has gone: what is still there, however small, and why.
public enum Remainder {
    /// Empty when nothing is left in any of those places. Only reads.
    public static func of(_ app: InstalledApp) -> [Staying] {
        var whose: [String: Staying.Why] = [:]
        for i in [app.app] + app.leftovers { if case .trace(let t) = i.kind { for p in t.parts { whose[p.path] = .unticked }; for g in t.guests ?? [] { whose[g] = .shared } } }
        for p in app.yours?.places ?? [] { whose[p] = .yours }
        for s in app.staying ?? [] { for p in s.places ?? [s.path] { whose[p] = s.why } }
        var found: [Staying.Why: (size: Int64, files: Int, places: [String], most: (Int64, String))] = [:]
        func add(_ path: String, _ bytes: Int64, _ why: Staying.Why) {
            var x = found[why] ?? (0, 0, [], (-1, path)); x.size += bytes; x.files += 1
            if x.places.count < 200 { x.places.append(path) }; if bytes > x.most.0 { x.most = (bytes, path) }
            found[why] = x
        }
        func look(_ path: String, _ above: Staying.Why) {
            var st = stat()
            guard lstat(path, &st) == 0 else { return }
            let why = whose[path] ?? above
            guard st.st_mode & S_IFMT == S_IFDIR else { add(path, Int64(st.st_blocks) * 512, why); return }
            autoreleasepool {
                // One that cannot be read is no empty one.
                let all = ((try? FileManager.default.contentsOfDirectory(atPath: path)) ?? []).filter { $0 != ".DS_Store" }
                if all.isEmpty { add(path, 0, why) } else { for n in all { look(path + "/" + n, why) } }
            }
        }
        for r in Set(app.roots ?? []).sorted() { look(r, .unknown) }
        return found.map { Staying(why: $0, size: $1.size, path: $1.most.1, places: $1.places, files: $1.files) }.sorted { ($1.size, $0.why.rawValue) < ($0.size, $1.why.rawValue) }
    }
}
