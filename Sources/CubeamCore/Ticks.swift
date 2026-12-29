/// Which rows stay ticked when a list is read anew: what the person ticked or unticked by hand holds, the rest is ticked as on the first look.
public enum Ticks {
    /// `lost` counts what was ticked by hand and is gone, or is no longer what the person saw when they ticked it.
    public static func carry(_ ticked: Set<String>, from old: [CleanItem], to new: [CleanItem]) -> (ticked: Set<String>, lost: Int) {
        let before = Dictionary(old.map { ($0.id, $0) }) { a, _ in a }
        var next: Set<String> = [], kept = 0
        for item in new {
            guard let was = before[item.id], was.preselected != ticked.contains(item.id) else {
                if item.preselected { next.insert(item.id) }
                continue
            }
            // Unticked by hand.
            if was.preselected { continue }
            // The same rule as at the moment of removal: anything new since the person looked needs another look.
            if item.verdict <= was.verdict, item.verdict == .safe || item.note == was.note { next.insert(item.id); kept += 1 }
        }
        // Either the whole worktree goes or only its caches, never both.
        for item in new { if let parent = item.parentID, next.contains(parent) { next.remove(item.id) } }
        return (next, old.count { !$0.preselected && ticked.contains($0.id) } - kept)
    }

    /// The sign-ins, settings and parts of an app go only while the app itself is ticked: one that stays needs them.
    public static func isFree(_ item: CleanItem, _ ticked: Set<String>, with apps: [InstalledApp]) -> Bool {
        guard let id = item.goesOnlyWith else { return true }
        return apps.contains { $0.bundleID.lowercased() == id && ticked.contains($0.id) }
    }
    /// Of these, what a press on the button really takes.
    public static func going(_ items: [CleanItem], _ ticked: Set<String>, with apps: [InstalledApp]) -> [CleanItem] {
        items.filter { ticked.contains($0.id) && isFree($0, ticked, with: apps) }
    }
    /// An app loses its tick together with all it keeps: a cache that stayed ticked would still go, and for that the app would be closed.
    /// `among`: only these get one, where nothing else is in sight.
    public static func turned(_ app: InstalledApp, in ticked: Set<String>, among: Set<String>? = nil) -> Set<String> {
        if ticked.contains(app.id) { return ticked.subtracting([app.id] + app.leftovers.map(\.id)) }
        // The memory of an app that is gone waits for a tick of its own, unless it is all there is.
        return ticked.union(([app.id] + app.parts.map(\.id)).filter { among?.contains($0) ?? true })
    }
}
