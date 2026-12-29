import Foundation

/// What everybody can read about apps: by which names an app goes, and which folders it keeps that do not bear its inner name.
/// "notion.id" keeps its things in "Notion", and once the app is gone nothing on the Mac ties the two together.
/// One witness among others, never enough by itself: it speaks where the code of the app would, had it stayed.
public struct Atlas: Sendable {
    struct Entry: Sendable { let ids: [String], names: [String], places: [String] }
    public static let known = Atlas(AtlasText.all)

    private let entries: [Entry], byID: [String: [Int]]

    public init(_ text: String) {
        let all: [Entry] = text.split(separator: "\n").compactMap { line in
            let c = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard c.count == 3 else { return nil }
            return Entry(ids: c[0].split(separator: ",").map(String.init), names: c[1].split(separator: "|").map(String.init), places: c[2].split(separator: "|").map { $0.lowercased() })
        }
        entries = all; byID = Dictionary(all.indices.flatMap { n in all[n].ids.map { ($0, [n]) } }, uniquingKeysWith: +)
    }

    /// `ids`: the inner names seen, in small letters. One of a part leads to its app.
    func entry(for ids: Set<String>) -> Entry? {
        var found: Set<Int> = []
        for i in ids {
            var p = i.split(separator: ".", omittingEmptySubsequences: false)
            while p.count > 1 { if let e = byID[p.joined(separator: ".")] { found.formUnion(e); break }; p.removeLast() }
        }
        // Editions of one app share an inner name: the plain one has the shortest name. Two apps of different names tell nothing.
        let all = found.sorted().map { entries[$0] }
        guard let best = all.min(by: { ($0.names[0].count, $0.ids.count) < ($1.names[0].count, $1.ids.count) }) else { return nil }
        let word = best.names[0].lowercased().prefix { $0 != " " }
        return all.allSatisfy { $0.names[0].lowercased().hasPrefix(word) } ? best : nil
    }
    /// `place`: from the home folder on, in small letters.
    static func has(_ places: [String], _ place: String) -> Bool { places.contains { $0.hasSuffix("*") ? place.hasPrefix($0.dropLast()) && !place.dropFirst($0.count - 1).contains("/") : $0 == place } }
}
