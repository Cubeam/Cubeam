import Foundation

/// One thing in the journal with all that has happened to it: to the Trash, and later erased or brought back.
/// Somebody who looks for a file they miss wants to see at once where it is now, not three lines on three days.
public struct JournalRow: Identifiable, Sendable, Equatable {
    public let id: Int
    /// The first one first.
    public private(set) var steps: [Deed]
    public var last: Deed { steps[steps.count - 1] }
    public var name: String { last.name }
    /// Of the last step that knows it.
    public var size: Int64? { steps.last { $0.size != nil }?.size }
    public var hasTrouble: Bool { steps.contains(where: \.isTrouble) }

    /// The newest first. `deeds` as the journal gives them, the oldest first.
    public static func rows(_ deeds: [Deed], calendar: Calendar = .current) -> [JournalRow] {
        var rows: [JournalRow] = [], known: [String: [Int]] = [:]
        for d in deeds {
            guard let key = key(d) else { rows.append(JournalRow(id: rows.count, steps: [d])); continue }
            if let i = known[key]?.last(where: { goesOn(rows[$0].last, d, calendar) }) { rows[i].steps.append(d); continue }
            known[key, default: []].append(rows.count)
            rows.append(JournalRow(id: rows.count, steps: [d]))
        }
        return rows.sorted { ($0.last.at, $0.id) > ($1.last.at, $1.id) }
    }

    /// Closing an app, a new version and a crash stand each for themselves.
    private static func key(_ d: Deed) -> String? {
        switch d.act {
        case .trashed, .erased, .returned, .frozen, .thawed: [d.kind ?? "", d.places?.first ?? d.name].joined(separator: "\n")
        case .problem: ["", d.area?.rawValue ?? "", d.trouble?.code ?? ""].joined(separator: "\n")
        // What was told while it hung goes on with how long it was.
        case .hung: "hung \(d.part.rawValue)"
        case .closed, .forced, .updated, .crashed, .slow, .scanned, .cleaned, .left, .started, .ended, .lost: nil
        }
    }
    private static func goesOn(_ a: Deed, _ b: Deed, _ calendar: Calendar) -> Bool {
        // The same fault all day long is one row.
        if a.act == .problem { return calendar.isDate(a.at, inSameDayAs: b.at) }
        if a.act == .hung { return a.details?.contains("still") == true }
        // Tried once more.
        if a.trouble != nil, a.act == b.act { return true }
        let after: Set<Deed.Act> = [.erased, .returned, .thawed]
        guard after.contains(b.act) else { return false }
        // A project lives on in the freezer when its original has been erased.
        return a.trouble != nil ? after.contains(a.act) : [.trashed, .frozen].contains(a.act) || a.act == .erased && b.act == .thawed
    }

    /// Everything a person may look for: the name, the places, the app.
    public func matches(_ words: String) -> Bool {
        let asked = words.split(separator: " ")
        return asked.allSatisfy { w in steps.contains { d in ([d.name, d.app ?? ""] + (d.places ?? [])).contains { $0.range(of: w, options: [.caseInsensitive, .diacriticInsensitive]) != nil } } }
    }
}
