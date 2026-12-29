import Foundation

/// What one press does with the chosen things, known before it: the line above the button says it, and the sheet behind that line shows it thing by thing.
public struct CleanPlan: Sendable, Equatable {
    /// Gone at once: the program it belongs to fills it again.
    public private(set) var erased: [CleanItem] = []
    /// Gone at once too, by the tool that made it, but nothing brings it back. Only ever ticked by hand, and never taken by one press alone.
    public private(set) var lost: [CleanItem] = []
    /// In the Trash until somebody empties it.
    public private(set) var trashed: [CleanItem] = []

    public init(_ items: [CleanItem]) {
        for i in items { if i.skipsTrash { lost.append(i) } else if i.comesBack { erased.append(i) } else { trashed.append(i) } }
    }
    /// The words for it: how much goes for good, and how much only to the Trash.
    public var goneSize: Int64 { Self.sum(erased) + Self.sum(lost) }
    public var trashedSize: Int64 { Self.sum(trashed) }
    /// Whether any room comes free by the press itself.
    public var makesRoom: Bool { !erased.isEmpty || !lost.isEmpty }
    /// The line has no room for this: a password will be asked for, or something goes that nobody can bring back.
    public var needsLook: Bool { !lost.isEmpty || trashed.contains(where: \.asksPassword) }

    public static func sum(_ items: [CleanItem]) -> Int64 { items.reduce(0) { $0 + $1.size } }
}

/// What lies in the Trash, by the reason it went for. What the person ticked by hand comes first: that is where a second look pays.
public struct TrashGroup: Sendable, Equatable, Identifiable {
    /// nil where there was no reason but the person's own wish, and for what an older version has moved.
    public let reason: Reason?
    public let isOfApps: Bool
    public let all: [Removed]
    public var id: String { reason?.rawValue ?? (isOfApps ? "apps" : "rest") }
    public var size: Int64 { all.reduce(0) { $0 + $1.item.size } }

    public static func make(_ removed: [Removed]) -> [TrashGroup] {
        struct Key: Hashable { let reason: Reason?, isOfApps: Bool }
        func isOfApp(_ i: CleanItem) -> Bool { switch i.kind { case .application, .trace: true; default: false } }
        return Dictionary(grouping: removed) { Key(reason: $0.why.reason, isOfApps: $0.why.reason == nil && isOfApp($0.item)) }
            .map { k, all in TrashGroup(reason: k.reason, isOfApps: k.isOfApps, all: all.sorted { ($0.item.size, $1.item.id) > ($1.item.size, $0.item.id) }) }
            .sorted { a, b in
                let (byHandA, byHandB) = (a.all.contains(where: \.why.isByHand), b.all.contains(where: \.why.isByHand))
                return byHandA != byHandB ? byHandA : (a.size, b.id) > (b.size, a.id)
            }
    }
}
