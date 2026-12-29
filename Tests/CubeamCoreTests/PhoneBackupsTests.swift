import Foundation
import Testing
@testable import CubeamCore

/// Copies of a phone among the large files: named, dated, never ticked, and nothing else in that folder can go.
@Suite struct PhoneBackupsTests {
    static let place = "Library/Application Support/MobileSync/Backup/"
    private static func day(_ y: Int, _ m: Int, _ d: Int) -> Date { Calendar.current.date(from: DateComponents(year: y, month: m, day: d, hour: 12))! }

    @discardableResult private func backup(_ s: Sandbox, _ id: String, _ name: String, _ device: String, _ at: Date, sort: String = "iPhone17,1", bytes: Int = Int(LargeFileScanner.minimum) + 1) throws -> URL {
        let url = try s.file(Self.place + id + "/ab/abcdef", bytes: bytes).deletingLastPathComponent().deletingLastPathComponent()
        let facts: [String: Any] = ["Device Name": name, "Unique Identifier": device, "Product Type": sort, "Last Backup Date": at]
        try PropertyListSerialization.data(fromPropertyList: facts, format: .xml, options: 0).write(to: url.appending(path: "Info.plist"))
        return url
    }

    @Test func eachIsARowOfItsOwn() async throws {
        let s = try Sandbox()
        try backup(s, "0001", "Aliʼning iPhoneʼi", "0001", Self.day(2026, 12, 6))
        try backup(s, "0001-20251114-101010", "Aliʼning iPhoneʼi", "0001", Self.day(2025, 11, 14))
        try backup(s, "0002", "iPad", "0002", Self.day(2024, 3, 1), sort: "iPad14,1")
        try backup(s, "0003", "Kiçkina", "0003", Self.day(2026, 1, 1), bytes: 10)
        try s.file(Self.place + "begona/film.mov", bytes: Int(LargeFileScanner.minimum) + 1)
        let items = try await LargeFileScanner(s.workspace).scan { _ in }
        let notes = Dictionary(uniqueKeysWithValues: items.map { ($0.url.lastPathComponent, $0.note.text(in: .uz)) })
        #expect(notes == ["0001": "iPhone nusxasi, 2026-yil 6-dekabr. Eng yangisi", "0001-20251114-101010": "iPhone nusxasi, 2025-yil 14-noyabr", "0002": "iPad nusxasi, 2024-yil 1-mart. Eng yangisi"])
        #expect(items.allSatisfy { Reason.of($0) == .phones && $0.verdict == .review && !$0.preselected && $0.lastUsed != nil })
        let first = try #require(items.first { $0.url.lastPathComponent == "0001" })
        #expect(first.name == "Aliʼning iPhoneʼi" && first.note.text(in: .ru) == "Копия iPhone, 6 декабря 2026. Самая новая" && first.note.text(in: .en) == "iPhone backup, December 6, 2026. The latest one")
        // It is kept with the list, and the day follows the language later on.
        #expect(try JSONDecoder().decode(CleanItem.self, from: JSONEncoder().encode(first)).note == first.note)
    }

    @Test func itGoesWholeAndComesBack() async throws {
        let s = try Sandbox(), url = try backup(s, "0001", "Ali", "0001", Self.day(2026, 12, 6))
        let item = try #require(try await LargeFileScanner(s.workspace).scan { _ in }.first), gone = try await s.remover().moveToTrash(item)
        #expect(!s.exists(url) && s.exists(gone.trashed))
        try s.remover().putBack(gone)
        #expect(s.exists(url.appending(path: "ab/abcdef")))
    }

    @Test func theGateLetsOnlyAWholeOneThrough() throws {
        let s = try Sandbox(), gate = SafetyGuard(s.workspace), url = try backup(s, "0001", "Ali", "0001", Self.day(2026, 12, 6), bytes: 10)
        func item(_ u: URL) -> CleanItem { CleanItem(url: u, kind: .largeFile, name: "", group: LargeFileScanner.phones, size: 1, verdict: .review) }
        try gate.check(item(url))
        let bare = try s.file(Self.place + "begona/film.mov").deletingLastPathComponent(), link = url.deletingLastPathComponent().appending(path: "havola")
        try s.fm.createSymbolicLink(at: link, withDestinationURL: url)
        for bad in [url.deletingLastPathComponent(), url.deletingLastPathComponent().deletingLastPathComponent(), url.appending(path: "ab"), url.appending(path: "ab/abcdef"), url.appending(path: "Info.plist"), bare, link] {
            #expect(throws: SafetyError.protectedPlace, "\(bad.path)") { try gate.check(item(bad)) }
        }
    }

    /// Led to another disk, they take no room here.
    @Test func thoseOnAnotherDiskAreLeftAlone() async throws {
        let s = try Sandbox(), url = try backup(s, "0001", "Ali", "0001", Self.day(2026, 12, 6)), folder = url.deletingLastPathComponent(), away = s.root.appending(path: "disk")
        try s.fm.moveItem(at: folder, to: away)
        try s.fm.createSymbolicLink(at: folder, withDestinationURL: away)
        #expect(try await LargeFileScanner(s.workspace).scan { _ in }.isEmpty)
    }

    /// "50 GB kerak" never leads to somebody's phone, however large its copy is.
    @Test func noPlanBringsThemUp() {
        let backup = CleanItem(url: URL(filePath: "/Users/x/" + Self.place + "0001"), kind: .largeFile, name: "Ali", group: LargeFileScanner.phones, size: 60_000_000_000, lastUsed: Self.day(2024, 1, 1), verdict: .review)
        var source = Finding.Source(home: URL(filePath: "/Users/x")), told = MacFacts.Source(home: URL(filePath: "/Users/x"))
        source.items = [backup]
        told.large = [backup]
        #expect(Choice.of(source, now: .now).isEmpty)
        #expect(!MacFacts(told).rows.contains { if case .items(let all) = $0.target { all.contains { $0.id == backup.id } } else { false } })
    }
}
