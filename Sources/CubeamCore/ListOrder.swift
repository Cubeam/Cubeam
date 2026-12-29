import Foundation
import UniformTypeIdentifiers

/// The kinds a person tells big files apart by.
public enum FileSort: CaseIterable, Sendable {
    case video, picture, sound, archive, image, app, document, other

    public var title: Phrase {
        switch self {
        case .video: "Videolar"
        case .picture: "Suratlar"
        case .sound: "Musiqa va ovoz"
        case .archive: "Arxivlar"
        case .image: "Örnatiş fayllari va disk obrazlari"
        case .app: "Ilovalar va virtual kompyuterlar"
        case .document: "Hujjatlar"
        case .other: "Boşqa fayllar"
        }
    }

    /// By the ending of the name alone: nothing is opened.
    public static func of(_ url: URL) -> FileSort {
        let ext = url.pathExtension.lowercased()
        switch ext {
        case "iso", "dmg", "img", "ipsw", "pkg", "mpkg", "sparsebundle", "sparseimage": return .image
        case "app", "pvm", "utm", "vmwarevm", "vmdk", "vdi", "qcow2": return .app
        case "rar", "7z", "xz", "zst", "tar", "tgz": return .archive
        case "mkv", "webm", "ts": return .video
        default: break
        }
        guard let type = UTType(filenameExtension: ext) else { return .other }
        if type.conforms(to: .audiovisualContent) { return type.conforms(to: .audio) ? .sound : .video }
        if type.conforms(to: .image) { return .picture }
        if type.conforms(to: .archive) { return .archive }
        if type.conforms(to: .content) { return .document }
        return .other
    }
}

/// How a list is laid out: by which column, and which way. What the person chose stays for that section.
public struct ListOrder: Hashable, Sendable {
    public enum Column: String, CaseIterable, Sendable { case size, date, name }
    public let column: Column
    /// First come the largest, the oldest and the letter A. Reversed, those are the last.
    public let isReversed: Bool
    public init(_ column: Column, isReversed: Bool = false) { (self.column, self.isReversed) = (column, isReversed) }
    public static let size = ListOrder(.size), date = ListOrder(.date), name = ListOrder(.name)

    /// After a press on the head of this column: another one begins the usual way, and the same one turns its rows round.
    public func pressed(_ column: Column) -> ListOrder { ListOrder(column, isReversed: column == self.column && !isReversed) }

    /// As it is kept until the next start. Versions up to 0.22 know only the name of the column, and read anything else as nothing.
    public var word: String { (isReversed ? "-" : "") + column.rawValue }
    public init?(word: String) {
        let isReversed = word.hasPrefix("-")
        guard let column = Column(rawValue: isReversed ? String(word.dropFirst()) : word) else { return nil }
        self.init(column, isReversed: isReversed)
    }

    /// What the columns say of one row.
    public typealias Row = (size: Int64, date: Date?, name: String)
    public func sorted<Thing>(_ all: [Thing], by row: (Thing) -> Row) -> [Thing] { all.sorted { comes(row($0), row($1)) } }
    public func comes(_ a: Row, _ b: Row) -> Bool {
        switch column {
        case .size: return isReversed ? a.size < b.size : a.size > b.size
        case .date:
            // Without a date nobody can say that it is old, nor that it is new, so those come last either way.
            guard let x = a.date, let y = b.date, x != y else { return (a.date == nil) == (b.date == nil) ? a.size > b.size : a.date != nil }
            return (x < y) != isReversed
        case .name: return a.name.localizedStandardCompare(b.name) == (isReversed ? .orderedDescending : .orderedAscending)
        }
    }

    /// Caches stay under the worktree they belong to. The scanners give things by size, but one reason can hold what several of them found.
    public func sorted(_ items: [CleanItem]) -> [CleanItem] {
        let ids = Set(items.map(\.id)), isUnder = { (i: CleanItem) in i.parentID.map(ids.contains) == true }
        let under = Dictionary(grouping: items.filter(isUnder), by: { $0.parentID! })
        return sorted(items.filter { !isUnder($0) }) { ($0.size, $0.lastUsed, $0.name) }.flatMap { [$0] + (under[$0.id] ?? []) }
    }
}
