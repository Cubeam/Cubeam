import Foundation

/// One list with everything in it, for whoever came to see what there is and not why it could go. The reasons are words above it, and each of them leaves only its own rows. nil is the word for all.
public struct FlatList: Sendable, Equatable {
    public static let appWords: [Reason?] = [nil, .month, .halfYear]
    public static let fileWords: [Reason?] = [nil, .untouched, .phones, .builds, .recordings, .copies, .installers]

    /// What apps that are not here any more have left. The screen keeps them in one row above all others, whatever the order.
    public private(set) var gone: [InstalledApp] = []
    public private(set) var apps: [InstalledApp] = []
    public private(set) var files: [CleanItem] = []
    /// So many rows at the top are from the folder somebody came for.
    public private(set) var near = 0
    public private(set) var size: Int64 = 0
    public var isEmpty: Bool { gone.isEmpty && apps.isEmpty && files.isEmpty }

    public init(apps all: [InstalledApp], only: Reason? = nil, query: String = "", order: ListOrder = .size, now: Date = .now, isNear: (CleanItem) -> Bool = { _ in false }) {
        let found = all.filter { $0.matches(query) }
        let rows = order.sorted(found.filter { !$0.isGone && Self.lets($0, through: only, now: now) })
        (apps, near) = Self.parted(rows) { ([$0.app] + $0.leftovers).contains(where: isNear) }
        // Nobody knows when they were opened, so there the largest stay first.
        if only == nil { gone = (order.column == .date ? .size : order).sorted(found.filter(\.isGone)) }
        size = (gone + apps).reduce(0) { $0 + $1.total }
    }

    public init(files all: [CleanItem], only: Reason? = nil, query: String = "", order: ListOrder = .size, isNear: (CleanItem) -> Bool = { _ in false }) {
        let rows = order.sorted(all.filter { (only == nil || Reason.of($0) == only) && $0.matches(query) })
        (files, near) = Self.parted(rows, isNear)
        size = files.reduce(0) { $0 + $1.size }
    }

    /// A word that leads to nothing is not there. The one that is chosen stays, or the page would change under whoever has just emptied it.
    public static func words(_ all: [Reason?], with found: Set<Reason>, chosen: Reason?) -> [Reason?] {
        all.filter { w in
            guard let w, w != chosen else { return true }
            return found.contains(w) || w == .month && found.contains(.halfYear)
        }
    }

    /// Whatever nobody opened for half a year was not opened for a month either.
    static func lets(_ app: InstalledApp, through only: Reason?, now: Date) -> Bool {
        guard let only else { return true }
        let own = Reason.of(app, now: now)
        return own == only || only == .month && own == .halfYear
    }

    /// Those from the folder first, in the order they have. When all of them are from there, there is nothing to set apart.
    private static func parted<Row>(_ rows: [Row], _ isNear: (Row) -> Bool) -> ([Row], Int) {
        var first: [Row] = [], rest: [Row] = []
        for r in rows { if isNear(r) { first.append(r) } else { rest.append(r) } }
        return first.isEmpty || rest.isEmpty ? (rows, 0) : (first + rest, first.count)
    }
}

extension CleanItem {
    /// By its name, by the folder it lies in, or by what is said about it. Everything matches an empty question.
    public func matches(_ query: String) -> Bool {
        query.isEmpty || fullName.localizedStandardContains(query) || url.path.localizedStandardContains(query) || note.text.localizedStandardContains(query)
    }
}

extension InstalledApp {
    /// By its own name or by the name of something it has left.
    public func matches(_ query: String) -> Bool {
        query.isEmpty || app.name.localizedStandardContains(query) || leftovers.contains { $0.name.localizedStandardContains(query) }
    }
}

extension ListOrder {
    /// By what the row of an app says: all it takes together, and the day it was opened. One without a day comes last.
    public func sorted(_ apps: [InstalledApp]) -> [InstalledApp] { sorted(apps) { ($0.total, $0.opened, $0.app.name) } }
}
