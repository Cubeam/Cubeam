@testable import ChinniCore
import Foundation
import Testing

/// The two pages that open as one list: apps and large files.
@Suite struct FlatListTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)
    private func ago(_ days: Double) -> Date { now.addingTimeInterval(-days * 86_400) }

    private func app(_ name: String, _ size: Int64, days: Double? = nil, left: [(String, Int64)] = [], isGone: Bool = false) -> InstalledApp {
        let id = "com.x." + name.lowercased()
        let own = CleanItem(url: URL(filePath: "/Applications/\(name).app"), kind: isGone ? .trace(Trace(id, ["/Library/\(name)"])) : .application(bundleID: id), name: name, group: "Ilovalar", note: "", size: size, lastUsed: ago(1), verdict: .review)
        let rows = left.map { CleanItem(url: URL(filePath: "/Library/\(name)/\($0.0)"), kind: .junk, name: $0.0, group: "Ilovalar", note: "", size: $0.1, verdict: .safe) }
        return InstalledApp(app: own, leftovers: rows, bundleID: id, opened: days.map(ago), isGone: isGone)
    }
    private var apps: [InstalledApp] {
        [app("Notion", 30, days: 40), app("Blender", 90, days: 0), app("Figma", 20, days: 200, left: [("Kesh", 50)]), app("Unzip", 5), app("Dia", 7, isGone: true), app("Spotify", 60, isGone: true)]
    }
    private func file(_ name: String, _ size: Int64, _ group: Phrase, days: Double, in folder: String = "/Users/x/Movies") -> CleanItem {
        CleanItem(url: URL(filePath: "\(folder)/\(name)"), kind: .largeFile, name: name, group: group, note: .plain(folder), size: size, lastUsed: ago(days), verdict: .review)
    }
    private var files: [CleanItem] {
        [file("toy.mov", 40, LargeFileScanner.old, days: 500), file("dars.mp4", 90, LargeFileScanner.recent, days: 3), file("zoom_0.mp4", 20, LargeFileScanner.recordings, days: 120),
         file("Figma.dmg", 10, LargeFileScanner.installers, days: 60, in: "/Users/x/Downloads")]
    }

    @Test func everythingIsThereAtOnceAndTheLargestFirst() {
        let all = FlatList(apps: apps, now: now)
        // What an app keeps elsewhere counts with it.
        #expect(all.apps.map(\.app.name) == ["Blender", "Figma", "Notion", "Unzip"])
        #expect(all.gone.map(\.app.name) == ["Spotify", "Dia"] && all.size == 262 && all.near == 0)
        #expect(FlatList(files: files).files.map(\.name) == ["dars.mp4", "toy.mov", "zoom_0.mp4", "Figma.dmg"])
    }

    @Test func halfAYearIsAMonthToo() {
        #expect(FlatList(apps: apps, only: .month, now: now).apps.map(\.app.name) == ["Figma", "Notion"])
        #expect(FlatList(apps: apps, only: .halfYear, now: now).apps.map(\.app.name) == ["Figma"])
        // Of one that is gone no day is known, and "all" is the only word that has it.
        #expect(FlatList(apps: apps, only: .month, now: now).gone.isEmpty)
    }

    @Test func aWordLeavesOnlyItsFiles() {
        let left: [Reason: [String]] = [.untouched: ["toy.mov"], .recordings: ["zoom_0.mp4"], .installers: ["Figma.dmg"], .copies: []]
        for (word, names) in left { #expect(FlatList(files: files, only: word).files.map(\.name) == names, "\(word)") }
    }

    @Test func noOrderMovesWhatIsGoneAmongTheApps() {
        let byDay = FlatList(apps: apps, order: .date, now: now), byName = FlatList(apps: apps, order: .name, now: now)
        // Without a day nobody can say that it is old, though a file inside was read yesterday.
        #expect(byDay.apps.map(\.app.name) == ["Figma", "Notion", "Blender", "Unzip"] && byDay.gone.map(\.app.name) == ["Spotify", "Dia"])
        #expect(byName.apps.map(\.app.name) == ["Blender", "Figma", "Notion", "Unzip"] && byName.gone.map(\.app.name) == ["Dia", "Spotify"])
    }

    @Test func turnedRoundTheSmallestIsFirst() {
        let all = FlatList(apps: apps, order: ListOrder(.size, isReversed: true), now: now), byDay = FlatList(apps: apps, order: ListOrder(.date, isReversed: true), now: now)
        #expect(all.apps.map(\.app.name) == ["Unzip", "Notion", "Figma", "Blender"] && all.gone.map(\.app.name) == ["Dia", "Spotify"])
        // The one without a day stays last, and those that are gone have none at all.
        #expect(byDay.apps.map(\.app.name) == ["Blender", "Notion", "Figma", "Unzip"] && byDay.gone.map(\.app.name) == ["Spotify", "Dia"])
    }

    @Test func aWordThatLeadsNowhereIsNotThere() {
        func words(_ found: Set<Reason>, _ chosen: Reason? = nil) -> [Reason?] { FlatList.words(FlatList.fileWords, with: found, chosen: chosen) }
        #expect(words([]) == [nil] && words([.installers, .untouched]) == [nil, .untouched, .installers])
        // Whoever has just emptied a word stays on it.
        #expect(words([.untouched], .recordings) == [nil, .untouched, .recordings])
        // Half a year is a month too.
        #expect(FlatList.words(FlatList.appWords, with: [.halfYear], chosen: nil) == [nil, .month, .halfYear])
        #expect(FlatList.words(FlatList.appWords, with: [.month, .orphans], chosen: nil) == [nil, .month])
    }

    @Test func searchLooksIntoWhatIsGoneAndIntoFolders() {
        let dia = FlatList(apps: apps, query: "dia", now: now)
        #expect(dia.apps.isEmpty && dia.gone.map(\.app.name) == ["Dia"] && dia.size == 7)
        // By something it has left.
        #expect(FlatList(apps: apps, query: "kesh", now: now).apps.map(\.app.name) == ["Figma"])
        #expect(FlatList(files: files, query: "downloads").files.map(\.name) == ["Figma.dmg"])
        #expect(FlatList(files: files, only: .untouched, query: "dars").isEmpty)
    }

    @Test func theFolderSomebodyCameForIsOnTop() {
        let some = FlatList(files: files) { $0.url.path.hasPrefix("/Users/x/Downloads/") }
        #expect(some.files.map(\.name) == ["Figma.dmg", "dars.mp4", "toy.mov", "zoom_0.mp4"] && some.near == 1)
        // With everything from there nothing is set apart.
        #expect(FlatList(files: files) { _ in true }.near == 0)
        #expect(FlatList(apps: apps, now: now) { $0.name == "Kesh" }.apps.first?.app.name == "Figma")
    }

    @Test func everyWordIsSaidInThreeLanguages() {
        for word in (FlatList.appWords + FlatList.fileWords).compactMap(\.self) { #expect(Translations.table[word.title.key] != nil) }
        #expect(FlatList.appWords.first == .some(nil) && FlatList.fileWords.first == .some(nil))
    }
}
