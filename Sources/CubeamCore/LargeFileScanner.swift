import Foundation

public struct LargeFileScanner: Sendable {
    public static let minimum: Int64 = 100_000_000
    static let oldAfter: TimeInterval = 365 * 86_400, recordingAfter: TimeInterval = 90 * 86_400

    static let old: Phrase = "Bir yildan beri oçilmagan", recent: Phrase = "Bir yil içida oçilgan"
    static let recordings: Phrase = "Ekran va Zoom yozuvlari", installers: Phrase = "Örnatuvçi fayllar"
    static let builds: Phrase = "Yiğiş natijalari", phones: Phrase = "iPhone nusxalari"

    /// Libraries whose contents only their own app may manage.
    private static let hiddenBundles: Set<String> = ["photoslibrary", "photolibrary", "musiclibrary", "tvlibrary", "imovielibrary", "fcpbundle"]
    private static let bundles: Set<String> = ["app", "bundle", "framework", "xcarchive", "sparsebundle", "pvm", "utm", "vmwarevm", "logicx", "band", "pkg", "mpkg", "key", "pages", "numbers", "rtfd", "docset", "xcodeproj", "playground"]

    static func isBundle(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        guard !ext.isEmpty, !hiddenBundles.contains(ext) else { return false }
        return bundles.contains(ext) || (try? url.resourceValues(forKeys: [.isPackageKey]).isPackage) == true
    }

    /// True for anything Finder shows as a single file, libraries included.
    static func isOneFile(_ url: URL) -> Bool { hiddenBundles.contains(url.pathExtension.lowercased()) || isBundle(url) }
    /// What the name alone tells of that. nil: macOS has to be asked, and that takes a fifth of a thousandth of a second.
    static func isOneFile(named name: String) -> Bool? {
        guard let dot = name.utf8.lastIndex(of: UInt8(ascii: ".")), dot != name.utf8.startIndex else { return false }
        let ext = name[name.utf8.index(after: dot)...].lowercased()
        return bundles.contains(ext) || hiddenBundles.contains(ext) ? true : nil
    }

    /// A part of an SDK or of a library, which this list never offers.
    public static func isPart(_ url: URL, home: URL) -> Bool { ToolParts.holds(url, home: home) }

    let workspace: Workspace
    public init(_ workspace: Workspace) { self.workspace = workspace }

    public func scan(progress: @escaping ProgressHandler, found: @escaping FoundHandler = { _ in }) async throws -> [CleanItem] {
        let meter = ProgressMeter(progress)
        let top = (try? FileManager.default.contentsOfDirectory(at: workspace.home, includingPropertiesForKeys: nil)) ?? []
        let starts = top.filter { !$0.lastPathComponent.hasPrefix(".") && $0.lastPathComponent != "Library" && !Workspace.freezerNames.contains($0.lastPathComponent) }
        let now = Date(), spent = Installers(workspace), git = Git.locate()
        let all = try await concurrentMap(starts) { start -> [CleanItem] in
            var items: [CleanItem] = []
            var bundles: [URL] = []
            let tools = ToolParts(home: workspace.home)
            func add(_ url: URL, size: Int64, used: Date, inside: BuildInside? = nil) {
                guard size >= Self.minimum, !tools.holds(url) else { return }
                let idle = now.timeIntervalSince(used)
                let isBuilt = ToolParts.isBuildFolder(url)
                let group = isBuilt ? Self.builds : spent.isSpent(url) ? Self.installers : idle > Self.recordingAfter && Recording.isOne(url, home: workspace.home) ? Self.recordings : idle > Self.oldAfter ? Self.old : Self.recent
                meter.note(path: url.path, bytes: size, items: 1)
                var item = CleanItem(
                    url: url, kind: .largeFile, name: isBuilt ? url.pathComponents.suffix(2).joined(separator: "/") : url.lastPathComponent,
                    group: group,
                    note: .plain(url.deletingLastPathComponent().path.replacingOccurrences(of: workspace.home.path, with: "~")),
                    size: size, lastUsed: used, verdict: .review)
                item.inside = inside
                items.append(item)
                found([item])
            }
            try TreeWalker.walk(start) { e in
                if e.name.hasPrefix(".") { return .skipChildren }
                if e.isDirectory {
                    meter.note(path: e.path)
                    let ext = (e.name as NSString).pathExtension.lowercased()
                    if Self.hiddenBundles.contains(ext) || e.name == "node_modules" { return .skipChildren }
                    let url = URL(filePath: e.path)
                    if Self.isBundle(url) || ToolParts.isBuildFolder(url) { bundles.append(url); return .skipChildren }
                } else if e.isRegularFile, e.allocated >= Self.minimum {
                    // With a second name somewhere else, nothing comes back when this one goes.
                    add(URL(filePath: e.path), size: e.links > 1 ? 0 : TreeWalker.reclaimable(e.path, allocated: e.allocated), used: LastUse.date(e.path, modified: e.modified, accessed: e.accessed))
                }
                return .go
            }
            for b in bundles {
                let m = try TreeWalker.measure(b)
                add(b, size: m.size, used: LastUse.date(b.path, modified: m.newest, accessed: m.newest),
                    inside: m.size < Self.minimum ? nil : try BuildInside.look(in: b, home: workspace.home, git: git))
            }
            return items
        }
        let phones = try PhoneBackups.find(in: workspace) { meter.note(path: $0, bytes: $1, items: 1) }
        found(phones)
        return (all.flatMap { $0 } + phones).sorted { $0.size > $1.size }
    }
}
