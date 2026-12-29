import Foundation

/// The Trash at this moment, as a person finds it in Finder.
public struct Bin: Sendable, Equatable {
    /// What comes back when it is emptied.
    public var size: Int64
    /// Not told by the size: an empty folder and a copy that shares its blocks take no room, and lie there all the same.
    public var isEmpty: Bool
    public init(size: Int64 = 0, isEmpty: Bool) { self.size = size; self.isEmpty = isEmpty }

    /// Finder keeps its own notes in the Trash and writes them anew after every emptying. Nobody can get rid of them, so they are no contents.
    private static let notes = ".DS_Store"

    /// nil when macOS does not let us look (no Full Disk Access): an unknown size is not zero.
    public static func look(in w: Workspace) -> Bin? {
        let folder = w.trashOverride ?? w.home.appending(path: ".Trash")
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: folder.path) else { return nil }
        guard names.contains(where: { $0 != notes }) else { return Bin(isEmpty: true) }
        guard let all = try? TreeWalker.measure(folder).size else { return nil }
        let own = names.contains(notes) ? (try? TreeWalker.measure(folder.appending(path: notes)).size) ?? 0 : 0
        return Bin(size: max(0, all - own), isEmpty: false)
    }
}
