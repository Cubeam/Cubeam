import Foundation

/// A backup lies untouched on purpose and may be the only copy there is. The assistant never proposes one, nor anything inside one, whoever asks for it:
/// the person can still find it on the pages of Cubeam and decide there.
enum Backups {
    static func holds(_ i: CleanItem) -> Bool {
        if Reason.of(i) == .phones { return true }
        // Tools name these themselves, and a cache "…backup" is no backup. The folders around them count all the same.
        let isMadeAnew = switch i.kind { case .junk, .worktree, .buildCache, .trace: true; default: false }
        return ([i.url.path] + i.places).contains { holds($0, itself: !isMadeAnew) } || !isMadeAnew && isOne(i.name)
    }
    static func holds(_ a: InstalledApp) -> Bool { a.parts.contains(where: holds) }

    /// `itself`: its own name counts too, not only the folders around it.
    static func holds(_ path: String, itself: Bool = true) -> Bool {
        var parts = path.split(separator: "/").map(String.init)
        // A person may be called anything.
        if parts.first == "Users" { parts.removeFirst(min(2, parts.count)) }
        return (itself ? parts[...] : parts.dropLast()).contains(where: isOne)
    }
    private static func isOne(_ name: String) -> Bool {
        let s = SmartQuery.fold(name), words = s.split { !$0.isLetter }.map(String.init), joined = words.joined()
        return parts.contains(where: joined.contains) || words.contains { w in whole.contains(w) || beginnings.contains(where: w.hasPrefix) }
    }
    /// As `SmartQuery.fold` writes them, so Cyrillic is among them.
    private static let parts = ["backup", "bekap", "timemachine", "mobilesync"]
    private static let whole: Set<String> = ["bak", "baks", "bkp", "bkup", "bckp", "sparsebundle", "restic", "borg"]
    private static let beginnings = ["zaxira", "zahira", "zapasn", "rezerv", "arxiv", "bakap", "yedek"]
}
