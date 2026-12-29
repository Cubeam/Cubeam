import Foundation

/// Copies of an iPhone or iPad that Finder keeps on this Mac. They are often the largest thing nobody remembers, and the only copy of somebody's photos,
/// so each is a row of its own with its day, and only the person decides about it.
enum PhoneBackups {
    static func folder(in w: Workspace) -> URL { w.library.appending(path: "Application Support/MobileSync/Backup") }

    /// Exactly one whole copy: a folder right there that tells whose it is. Somebody may have led that place to another disk, and what lies there takes no room here.
    static func isOne(_ url: URL, in w: Workspace) -> Bool {
        let here = folder(in: w), name = url.lastPathComponent
        var st = stat()
        return Workspace.real(here).path == Workspace.real(w.home).path + "/Library/Application Support/MobileSync/Backup" && url.deletingLastPathComponent().path == Workspace.real(here).path
            && !name.hasPrefix(".") && lstat(url.path, &st) == 0 && st.st_mode & S_IFMT == S_IFDIR && facts(url) != nil
    }

    struct Facts { let device: String, name: String, sort: String, at: Date }
    static func facts(_ url: URL) -> Facts? {
        guard let data = try? Data(contentsOf: url.appending(path: "Info.plist")), let all = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              let at = all["Last Backup Date"] as? Date else { return nil }
        func text(_ keys: String...) -> String? { keys.lazy.compactMap { (all[$0] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty } }
        let sort = ["iPad", "iPod"].first { text("Product Type", "Product Name")?.hasPrefix($0) == true } ?? "iPhone"
        return Facts(device: text("Unique Identifier", "Target Identifier") ?? url.lastPathComponent, name: text("Device Name", "Display Name") ?? sort, sort: sort, at: at)
    }

    /// Without access to the whole disk macOS shows nothing of them, and asks nobody.
    static func find(in w: Workspace, note: (String, Int64) -> Void) throws -> [CleanItem] {
        let here = Workspace.real(folder(in: w))
        let all = ((try? FileManager.default.contentsOfDirectory(atPath: here.path)) ?? []).map { here.appending(path: $0) }.filter { isOne($0, in: w) }.compactMap { u in facts(u).map { (url: u, $0) } }
        let newest = Dictionary(all.map { ($0.1.device, $0.1.at) }, uniquingKeysWith: max)
        return try all.compactMap { url, f in
            let size = try TreeWalker.measure(url).size
            guard size >= LargeFileScanner.minimum else { return nil }
            note(url.path, size)
            return CleanItem(url: url, kind: .largeFile, name: f.name, group: LargeFileScanner.phones,
                             note: f.at == newest[f.device] ? "\(f.sort) nusxasi, \(f.at). Eng yangisi" : "\(f.sort) nusxasi, \(f.at)", size: size, lastUsed: f.at, verdict: .review)
        }
    }
}
