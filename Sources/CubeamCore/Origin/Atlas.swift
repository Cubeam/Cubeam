import Foundation

/// What everybody can read about apps: by which names an app goes, and which folders it keeps that do not bear its inner name.
/// "notion.id" keeps its things in "Notion", and once the app is gone nothing on the Mac ties the two together.
/// One witness among others, never enough by itself: it speaks where the code of the app would, had it stayed.
public struct Atlas: Sendable {
    /// `team`: the maker's number at Apple, where the app's own seal told it.
    struct Entry: Sendable { let ids: [String], names: [String], places: [String], team: String? }
    public static let known = Atlas(AtlasText.all)

    private let entries: [Entry], byID: [String: [Int]]

    public init(_ text: String) {
        // Byte by byte: thousands of lines are read this way in a third of the time.
        func cut(_ s: Substring.UTF8View, _ at: String) -> [String] { s.split(separator: at.utf8.first!).map { String(Substring($0)) } }
        let all: [Entry] = text.utf8.split(separator: 10).compactMap { line in
            let c = line.split(separator: 9, omittingEmptySubsequences: false)
            guard c.count > 2, !c[0].isEmpty, !c[1].isEmpty else { return nil }
            return Entry(ids: cut(c[0], ","), names: cut(c[1], "|"), places: cut(c[2], "|").map { $0.lowercased() }, team: c.count > 3 && !c[3].isEmpty ? String(Substring(c[3])) : nil)
        }
        entries = all; byID = Dictionary(all.indices.flatMap { n in all[n].ids.map { ($0, [n]) } }, uniquingKeysWith: +)
    }

    /// Whether an app goes by just this inner name, in small letters.
    func isID(_ id: String) -> Bool { byID[id] != nil }
    /// `ids`: the inner names seen, in small letters. One of a part leads to its app.
    func entry(for ids: Set<String>) -> Entry? {
        var found: Set<Int> = []
        for i in ids {
            var p = i.split(separator: ".", omittingEmptySubsequences: false)
            // A few go by one word alone, as "blockbench" does: only that very word is theirs.
            if let e = byID[i] { found.formUnion(e); continue }
            while p.count > 1 { if let e = byID[p.joined(separator: ".")] { found.formUnion(e); break }; p.removeLast() }
        }
        // Editions of one app share an inner name: the plain one has the shortest name. Two apps of different names tell nothing.
        let all = found.sorted().map { entries[$0] }
        guard let best = all.min(by: { ($0.names[0].count, $0.ids.count) < ($1.names[0].count, $1.ids.count) }) else { return nil }
        let word = best.names[0].lowercased().prefix { $0 != " " }
        return all.allSatisfy { $0.names[0].lowercased().hasPrefix(word) } ? best : nil
    }
    /// Whether one of `places` is this one. `place`: from the home folder on, in small letters.
    /// "Telegram*" stands for all of an app's folders, and "Telegram Desktop" is another app's: a full name comes first.
    func has(_ places: [String], _ place: String) -> Bool {
        places.contains(place) || places.contains { $0.hasSuffix("*") && place.hasPrefix($0.dropLast()) && !place.dropFirst($0.count - 1).contains("/") } && !entries.contains { $0.places.contains(place) }
    }
}
