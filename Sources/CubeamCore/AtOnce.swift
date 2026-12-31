import Foundation

/// One question may take a thing from its place to nothing only when its own program fills it again by itself: a cache, and no more.
/// A finished copy of a project, an old log, what an agent or a gone app left, an app, a film: nothing makes those anew, so they wait in the Trash for a question of their own.
extension CleanItem {
    /// By its kind and the list it is from, for the words on the screen. `Remover.eraseAtOnce` believes neither and looks again.
    public var comesBack: Bool {
        guard verdict == .safe else { return false }
        return switch kind {
        case .junk: group == JunkScanner.appCaches
        case .developer: true
        case .pieces(let p): p.sort == .cache && p.parts.allSatisfy { !Self.isNoCache($0.path) }
        default: false
        }
    }
    /// Agents keep these next to their caches: what was done and asked, and pictures somebody put in.
    static func isNoCache(_ path: String) -> Bool { ["logs", "log", "debug", "todos", "image-cache"].contains((path as NSString).lastPathComponent.lowercased()) }
}

extension Remover {
    /// Erases what has just come to the Trash, by the yes that was given for the way there. false: it is not surely a cache, so it stays in the Trash and can be put back.
    /// Stopped in the middle, it throws `Stopped`.
    public func eraseAtOnce(_ removed: Removed, _ meter: EraseMeter? = nil) throws -> Bool {
        guard comesBack(moved: removed) else { return false }
        try erase(removed, meter, stops: true)
        return true
    }
    func comesBack(moved removed: Removed) -> Bool { comesBack(removed.item, removed.moves.map { ($0.from, $0.to) }) }
    /// The same look at a thing in its place. Nothing is moved.
    public func comesBack(_ item: CleanItem) -> Bool { comesBack(item, item.places.map { (URL(filePath: $0), URL(filePath: $0)) }) }

    /// By the place it was taken from and by what lies in it now, whatever the list says.
    private func comesBack(_ item: CleanItem, _ all: [(from: URL, now: URL)]) -> Bool {
        item.comesBack && !all.isEmpty && all.allSatisfy { from, now in
            switch item.kind {
            // Any program writes there whatever it likes, so the folder alone proves nothing.
            case .junk: SafetyGuard.isInside(SafetyGuard.canonical(from), workspace.library.appending(path: "Caches")) && OriginContents.isCache(now.path)
            case .pieces: AgentScanner.allows(from, .cache, in: workspace) && !CleanItem.isNoCache(from.path) && OriginContents.isCache(now.path)
            // A fixed list of exact folders, each of which one tool fills by itself. Packages hold keys and documents of their makers.
            case .developer: DeveloperScanner.place(of: from, in: workspace)?.verdict == .safe
            default: false
            }
        }
    }
}
