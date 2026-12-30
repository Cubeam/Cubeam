import Foundation
import Synchronization
import Testing
@testable import CubeamCore

private let gb: Int64 = 1_000_000_000

@Suite struct HistoryTests {
    // MARK: Whose it is

    private let owners = DiskOwners(home: "/Users/a", installed: ["com.spotify.client": "Spotify", "ru.keepcoder.telegram": "Telegram", "com.foo.app": "Foo", "com.foo.app.helper": "Foo Helper"])

    /// Walks down a path the way the scanner does.
    private func owner(_ path: String, repositories: Set<String> = []) -> DiskOwner {
        let top = ["/Users/a", "/Applications", "/Library", "/opt", DiskMapScanner.assets].first { path == $0 || path.hasPrefix($0 + "/") }!
        var part = owners.top(top), at = top
        for name in path.dropFirst(top.count).split(separator: "/").map(String.init) {
            at += "/" + name
            part = owners.part(name, at: at, in: part, isRepository: repositories.contains(at)) ?? part
        }
        return part.owner
    }

    @Test func knowsPrograms() {
        for path in ["/Users/a/Library/Developer/Xcode/DerivedData/x", "/Applications/Xcode-beta.app/Contents", "/Library/Developer/CoreSimulator", "/Users/a/Library/Caches/com.apple.dt.Xcode",
                     DiskMapScanner.assets + "/com_apple_MobileAsset_iOSSimulatorRuntime/x"] { #expect(owner(path) == .program("Xcode"), "\(path)") }
        for path in ["/Users/a/Library/Caches/com.spotify.client/data", "/Users/a/Library/Application Support/Spotify", "/Applications/Spotify.app"] { #expect(owner(path) == .program("Spotify"), "\(path)") }
        #expect(owner("/Users/a/Library/Group Containers/6N38VWS5BX.ru.keepcoder.Telegram/x") == .program("Telegram"))
        #expect(owner("/Users/a/Library/Containers/com.docker.docker/Data/vms") == .program("Docker"))
        #expect(owner("/Users/a/Library/Caches/com.foo.app.helper.x") == .program("Foo Helper"))
        #expect(owner("/Users/a/Library/Caches/com.foo.application") == .program("com.foo.application"))
        #expect(owner("/Users/a/.claude/projects") == .program("Claude"))
        #expect(owner("/Users/a/Library/CloudStorage/GoogleDrive-someone@example.com/x") == .program("Google Drive"))
        #expect(owner("/Users/a/Library/Application Support/Google/Chrome/Default") == .program("Google Chrome"))
        #expect(owner("/opt/homebrew/Cellar") == .program("Homebrew"))
    }

    @Test func knowsFoldersAndProjects() {
        let repositories: Set<String> = ["/Users/a/Projects/dokon", "/Users/a/Projects/dokon/vendor/lib", "/Users/a/bozor"]
        func whose(_ p: String) -> DiskOwner { owner(p, repositories: repositories) }
        #expect(whose("/Users/a/Downloads/x/y") == .place("~/Downloads"))
        #expect(whose("/Users/a/Projects/boshqa") == .place("~/Projects"))
        #expect(whose("/Users/a/Projects/dokon/src") == .place("~/Projects/dokon"))
        #expect(whose("/Users/a/Projects/dokon/vendor/lib/x") == .place("~/Projects/dokon"))
        #expect(whose("/Users/a/Projects/dokon/.claude/worktrees/yangi/node_modules") == .worktrees)
        #expect(whose("/Users/a/Projects/dokon/.claude/settings") == .place("~/Projects/dokon"))
        #expect(whose("/Users/a/bozor/.codex/worktrees/x") == .worktrees)
        #expect(whose("/Users/a/Pictures/Photos Library.photoslibrary/originals") == .photos)
        #expect(whose("/Users/a/.Trash/x") == .trash)
        #expect(whose("/Users/a/Library/Application Support/MobileSync/Backup") == .backups)
        #expect(whose("/Users/a/Library/Caches/com.apple.bird") == .system)
        #expect(whose("/Library/Application Support/Apple") == .program("Apple"))
    }

    @Test func ownersSurviveSaving() throws {
        for o: DiskOwner in [.program("Xcode"), .place("~/a:b"), .worktrees, .system, .small] { #expect(DiskOwner(word: o.word) == o) }
    }

    // MARK: Reading a disk

    private func read(_ s: Sandbox, since: Date = .init(timeIntervalSinceNow: -86_400), used: Int64 = 500_000_000) async throws -> (map: DiskMap, reading: DiskReading, arrivals: [Arrival]) {
        try await DiskMapScanner(s.workspace, fullAccess: true).read(since: since, disk: DiskSpace(total: 1000 * gb, free: 1000 * gb - used), isQuiet: true) { _ in }
    }

    @Test func readsWhoseAndWhen() async throws {
        let s = try Sandbox()
        try s.file("Library/Developer/Xcode/DerivedData/a/b.bin", bytes: 130_000_000)
        try s.file("Downloads/film.mov", bytes: 5_000_000)
        try s.file("Downloads/kichik.txt", bytes: 5_000)
        let r = try await read(s), today = DiskHistory.day()
        #expect(r.reading.roots["~/Library/Developer"]?.owner == .program("Xcode"))
        let xcode = try #require(r.arrivals.first { $0.owner == .program("Xcode") })
        #expect(xcode.day == today && xcode.bytes >= 130_000_000)
        #expect(xcode.place == "~/Library/Developer/Xcode/DerivedData/a")
        // Every owner together with the system makes up exactly what the disk says is used.
        #expect(r.reading.sizes(comparedWith: r.reading).values.reduce(0, +) == 500_000_000)
        // The map made on the same walk is the ordinary one.
        let map = try await DiskMapScanner(s.workspace, fullAccess: true).scan(disk: nil) { _ in }
        #expect(map.root.children.first?.size == r.map.root.children.first?.size)
    }

    /// Copying and unpacking set the other dates back; this one tells when a file came here.
    @Test func datesFilesByTheirArrival() async throws {
        let s = try Sandbox()
        let f = try s.file("Movies/eski.mov", bytes: 3_000_000)
        try s.fm.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_000_000_000), .creationDate: Date(timeIntervalSince1970: 1_000_000_000)], ofItemAtPath: f.path)
        let r = try await read(s)
        #expect(r.arrivals.first { $0.owner == .place("~/Movies") }?.day == DiskHistory.day())
        #expect(try await read(s, since: .init(timeIntervalSinceNow: 5)).arrivals.isEmpty)
    }

    /// A worktree is made as a clone of the folder it belongs to. When it goes, the folder has not grown: it only holds alone what the two held together.
    @Test func aCopyThatGoesIsNotGrowth() async throws {
        let s = try Sandbox(), gone = s.workspace.home.appending(path: "Projects/oyin/.claude/worktrees/yangi")
        try s.file("Projects/oyin/.git/HEAD")
        let one = try s.file("Projects/oyin/Library/a.bin", bytes: 30_000_000)
        try s.fm.createDirectory(at: gone, withIntermediateDirectories: true)
        try s.fm.copyItem(at: one, to: gone.appending(path: "a.bin"))
        let project = DiskOwner.place("~/Projects/oyin")
        let before = try await read(s, used: 100_000_000)
        #expect(try #require(before.reading.roots[":shared"]).size >= 30_000_000 && before.reading.roots["~/Projects/oyin"]!.size < 1_000_000)
        #expect(before.reading.shares?["~/Projects/oyin"] ?? 0 >= 30_000_000)
        // It is there since it was first written, whoever else holds on to it.
        #expect(before.arrivals.first { $0.owner == project }?.bytes ?? 0 >= 30_000_000)
        try s.fm.removeItem(at: gone)
        let after = try await read(s, used: 100_000_000)
        #expect(after.reading.roots["~/Projects/oyin"]!.size >= 30_000_000)
        let old = before.reading.sizes(comparedWith: after.reading), new = after.reading.sizes(comparedWith: before.reading)
        #expect(abs((new[project] ?? 0) - (old[project] ?? 0)) < 100_000)
        #expect(old[.shared] ?? 0 == 0 && new[.shared] ?? 0 == 0)
    }

    // MARK: In goes

    /// Says no after so many folders.
    private final class Patience: @unchecked Sendable {
        var left: Int
        init(_ left: Int) { self.left = left }
        func isOver() -> Bool { left -= 1; return left < 0 }
    }
    private func go(_ s: Sandbox, _ part: URL, _ diary: DiskDiary = DiskDiary(), folders: Int = .max) throws -> DiskGo {
        let patience = Patience(folders)
        return try DiskMapScanner(s.workspace, fullAccess: true).readOn(part, for: diary, disk: DiskSpace(total: 1000 * gb, free: 999 * gb), seconds: 60) { patience.isOver() }
    }
    private func whole(_ go: DiskGo) throws -> (reading: DiskReading, arrivals: [Arrival]) {
        guard case .whole(let r, let a) = go else { throw CocoaError(.featureUnsupported) }
        return (r, a)
    }
    private func manyFolders() throws -> Sandbox {
        let s = try Sandbox()
        for i in 0..<6 { try s.file("Projects/p\(i)/ichida/yana/f.bin", bytes: 1_200_000 + i * 100_000) }
        try s.file("Projects/p0/.git/HEAD")
        try s.fm.linkItem(at: s.workspace.home.appending(path: "Projects/p1/ichida/yana/f.bin"), to: s.workspace.home.appending(path: "Projects/p5/ulangan.bin"))
        try s.fm.copyItem(at: s.workspace.home.appending(path: "Projects/p2/ichida/yana/f.bin"), to: s.workspace.home.appending(path: "Projects/p0/nusxa.bin"))
        return s
    }

    @Test func aReadingCutOffAgainAndAgainIsCarriedOn() async throws {
        let s = try manyFolders(), part = s.root.appending(path: "diary.part")
        let once = try whole(try go(s, s.root.appending(path: "other.part")))
        var goes = 0, last = DiskGo.part(folders: 0, waiting: 0), read = 0
        while case .part(let folders, _) = last {
            #expect(goes == 0 || folders > read)
            read = folders
            // Everything it knows goes over the disk and comes back between two goes.
            last = try go(s, part, folders: 4)
            goes += 1
            #expect(goes < 50)
        }
        let many = try whole(last)
        #expect(goes > 4)
        #expect(many.reading.roots == once.reading.roots && many.reading.shares == once.reading.shares && many.reading.closed == once.reading.closed && many.reading.places == once.reading.places)
        func plain(_ a: [Arrival]) -> [String] { a.map { "\($0.owner.word) \($0.day) \($0.bytes)" }.sorted() }
        #expect(plain(many.arrivals) == plain(once.arrivals) && !many.arrivals.isEmpty)
        #expect((try s.fm.attributesOfItem(atPath: part.path)[.posixPermissions] as? Int) == 0o600)
    }

    @Test func aFolderThatWentBetweenTwoGoesIsNotAClosedOne() throws {
        let s = try manyFolders(), part = s.root.appending(path: "diary.part")
        guard case .part = try go(s, part, folders: 2) else { Issue.record("read in one go"); return }
        try s.fm.removeItem(at: s.workspace.home.appending(path: "Projects"))
        #expect(try whole(try go(s, part)).reading.closed.isEmpty)
    }

    @Test func onlyAFittingPartIsCarriedOn() async throws {
        let s = try manyFolders(), part = s.root.appending(path: "diary.part"), places: Set = ["~"]
        // A broken file begins anew instead of stopping the diary for good.
        try Data("buzilgan".utf8).write(to: part)
        #expect(try whole(try go(s, part)).reading.roots["~"] != nil)
        let now = Date.now, empty = DiskDiary()
        func head(_ ago: Double, since: Date? = nil) -> CensusPart.Head {
            let began = now.addingTimeInterval(-ago)
            return .init(since: since ?? empty.since(began), began: began, disk: DiskSpace(total: gb, free: 0), swap: 0, places: places, fullAccess: true)
        }
        #expect(head(3600).fits(empty, places, true, now))
        #expect(!head(25 * 3600).fits(empty, places, true, now) && !head(-60).fits(empty, places, true, now))
        #expect(!head(3600, since: now).fits(empty, places, true, now) && !head(3600).fits(empty, ["~", "/opt"], true, now) && !head(3600).fits(empty, places, false, now))
        // The app has read the whole disk in the meantime.
        var diary = DiskDiary()
        diary.note(reading(now.addingTimeInterval(-600), used: 100 * gb, [:]), arrivals: [])
        #expect(!head(3600, since: diary.since(now.addingTimeInterval(-3600))).fits(diary, places, true, now))
    }

    @Test func aFinishedReadingTakesThePartAway() async throws {
        let s = try manyFolders(), keeper = DiaryKeeper(s.root.appending(path: "x/diary"))
        guard case .part = try go(s, keeper.part, folders: 3) else { Issue.record("read in one go"); return }
        #expect(keeper.hasPart)
        let r = try whole(try go(s, keeper.part))
        #expect(keeper.hasPart)
        _ = try await keeper.keep(r.reading, arrivals: r.arrivals, levels: DiskHistory())
        #expect(!keeper.hasPart && keeper.load().lastRead == r.reading.at)
        #expect(DiaryRule.rest(after: 0) == 6 * 3600 && DiaryRule.rest(after: 1) < 1800 && DiaryRule.rest(after: 9) == 6 * 3600)
    }

    // MARK: Folders macOS gives no answer about

    /// Stands for a macOS too busy to answer about some folders the first so many times it is asked.
    private final class Busy: Sendable {
        private let asked = Mutex<[String: Int]>([:])
        let names: Set<String>, times: Int
        init(_ names: Set<String>, times: Int) { self.names = names; self.times = times }
        var count: Int { asked.withLock { $0.values.reduce(0, +) } }
        func list(_ path: String, _ device: dev_t, _ buffer: UnsafeMutableRawPointer, _ capacity: Int, _ arrivals: Bool, _ each: (BulkMeasure.Entry) -> Void) -> BulkMeasure.Listing {
            let name = (path as NSString).lastPathComponent
            if names.contains(name), asked.withLock({ $0[name, default: 0] += 1; return $0[name]! }) <= times { return .unanswered }
            return BulkMeasure.ask(path, device, buffer, capacity, arrivals: arrivals, each: each)
        }
    }
    private func read(_ s: Sandbox, _ busy: Busy, used: Int64 = gb) throws -> DiskReading {
        var scanner = DiskMapScanner(s.workspace, fullAccess: true)
        scanner.list = { busy.list($0, $1, $2, $3, $4, $5) }
        return try whole(scanner.readOn(s.root.appending(path: "busy.part"), for: DiskDiary(), disk: DiskSpace(total: 1000 * gb, free: 1000 * gb - used), seconds: 60)).reading
    }

    @Test func aFolderWithoutAnAnswerIsAskedAboutAgain() throws {
        let s = try manyFolders()
        try s.file("Movies/film.mov", bytes: 5_000_000)
        let plain = try read(s, Busy([], times: 0)), busy = Busy(["Movies", "p3"], times: 1), again = try read(s, busy)
        #expect(busy.count == 4)
        #expect(again.roots == plain.roots && again.closed == plain.closed && again.partial == nil)
        #expect(again.roots["~/Movies"]?.size ?? 0 >= 5_000_000)
    }

    @Test func whatStaysWithoutAnAnswerIsNotPutDownToMacOS() throws {
        let s = try manyFolders()
        try s.file("Movies/film.mov", bytes: 60_000_000)
        try s.file("Downloads/toplam/a.bin", bytes: 40_000_000)
        try s.file("Downloads/b.bin", bytes: 30_000_000)
        var before = try read(s, Busy(["Movies", "toplam"], times: 9)), after = try read(s, Busy([], times: 0), used: 2 * gb)
        #expect(before.closed == ["~/Movies"] && before.partial == ["~/Movies", "~/Downloads"] && after.partial == nil)
        // The answer survives the disk.
        #expect(try PropertyListDecoder().decode(DiskReading.self, from: PropertyListEncoder().encode(before)) == before)
        (before.at, after.at) = (noon(1000), noon(1001))
        // Neither the folder nor what it is a part of has grown, and nobody knows whose the gigabyte is.
        var d = DiskDiary()
        d.note(before, arrivals: [])
        d.note(after, arrivals: [])
        #expect(d.pages.map(\.changes) == [[.init(.unknown, gb)]])
        // With every folder open on both days it is macOS again.
        var next = after
        (next.at, next.free) = (noon(1002), after.free - gb)
        d.note(next, arrivals: [])
        #expect(d.pages.last?.changes == [.init(.system, gb)])
    }

    /// Each question without an answer costs five seconds.
    @Test func aMacThatNeverAnswersIsNotAskedForLong() throws {
        let s = try Sandbox(), names = (0..<8).map { "jim\($0)" }
        for n in names { try s.file("\(n)/a.bin", bytes: 1_200_000) }
        let busy = Busy(Set(names), times: 99), r = try read(s, busy)
        #expect(busy.count == names.count + Census.silence)
        #expect(r.partial?.isEmpty == false)
    }

    @Test func aRefusalIsNotASilence() throws {
        let s = try Sandbox(), shut = try s.file("Shut/x.bin", bytes: 1_000_000).deletingLastPathComponent()
        chmod(shut.path, 0)
        defer { chmod(shut.path, 0o755) }
        #expect(try read(s, Busy([], times: 0)).partial == nil)
    }

    // MARK: Comparing two readings

    private let calendar = Calendar.current
    private func noon(_ day: Int, hour: Int = 12) -> Date { calendar.date(bySettingHour: hour, minute: 0, second: 0, of: calendar.date(byAdding: .day, value: day - DiskHistory.day(), to: .now)!)! }
    private func reading(_ at: Date, used: Int64, _ parts: [String: (DiskOwner, Int64)], closed: Set<String> = []) -> DiskReading {
        DiskReading(at: at, total: 1000 * gb, free: 1000 * gb - used, roots: parts.mapValues { .init(owner: $0.0, size: $0.1) }, closed: closed)
    }
    private let xcode = DiskOwner.program("Xcode"), docker = DiskOwner.program("Docker")

    @Test func firstReadingTracesTheMonth() {
        var d = DiskDiary()
        #expect(d.isEmpty && calendar.isDate(d.since(noon(1000)), inSameDayAs: noon(971)))
        d.note(reading(noon(1000), used: 100 * gb, ["x": (xcode, 50 * gb)]), arrivals: [.init(owner: xcode, day: 995, bytes: 14 * gb), .init(owner: docker, day: 999, bytes: 2 * gb)])
        #expect(d.pages.map(\.day) == [995, 999] && d.pages.allSatisfy(\.isTraced))
        #expect(d.started == 1000)
        #expect(d.answer(today: 1000) == .day(995, xcode, 14 * gb))
        // Later the same day the month is traced again, not added twice.
        d.note(reading(noon(1000, hour: 18), used: 100 * gb, ["x": (xcode, 50 * gb)]), arrivals: [.init(owner: xcode, day: 995, bytes: 14 * gb)])
        #expect(d.pages.map(\.added) == [14 * gb])
    }

    @Test func growthIsDatedByFilesAndNeverExceedsTheDifference() throws {
        var d = DiskDiary()
        d.note(reading(noon(1000), used: 100 * gb, ["x": (xcode, 50 * gb), "d": (docker, 20 * gb)]), arrivals: [])
        #expect(d.since(noon(1003)) == noon(1000))
        // Xcode wrote 20 GB on the 1002nd day, half of it over older files. Docker's one file grew by 6 GB.
        d.note(reading(noon(1003), used: 116 * gb, ["x": (xcode, 60 * gb), "d": (docker, 26 * gb)]),
               arrivals: [.init(owner: xcode, day: 1002, bytes: 20 * gb, place: "~/x")],
               levels: DiskHistory([.init(day: 1000, free: 900 * gb), .init(day: 1001, free: 894 * gb), .init(day: 1002, free: 884 * gb)]))
        #expect(d.pages == [.init(day: 1001, changes: [.init(docker, 6 * gb)]), .init(day: 1002, changes: [.init(xcode, 10 * gb, place: "~/x")])])
        #expect(d.answer(today: 1003) == .day(1002, xcode, 10 * gb))
    }

    @Test func aCleanUpLandsOnTheDayTheSpaceCameBack() {
        var d = DiskDiary()
        d.note(reading(noon(1000), used: 100 * gb, ["x": (xcode, 50 * gb)]), arrivals: [])
        // Cleaned in the evening of the first day, read again on the next.
        d.note(reading(noon(1001), used: 70 * gb, ["x": (xcode, 20 * gb)]), arrivals: [], levels: DiskHistory([.init(day: 1000, free: 930 * gb)]))
        #expect(d.pages == [.init(day: 1000, changes: [.init(xcode, -30 * gb)])])
    }

    @Test func sameDayIsWorkedOutAnewAndTheNextDaySettlesIt() {
        var d = DiskDiary()
        d.note(reading(noon(1000), used: 100 * gb, ["x": (xcode, 50 * gb)]), arrivals: [])
        for grown in [2, 5] as [Int64] {
            d.note(reading(noon(1001, hour: 10 + Int(grown)), used: (100 + grown) * gb, ["x": (xcode, (50 + grown) * gb)]), arrivals: [.init(owner: xcode, day: 1001, bytes: grown * gb)])
        }
        #expect(d.pages.map(\.added) == [5 * gb])
        d.note(reading(noon(1002), used: 108 * gb, ["x": (xcode, 58 * gb)]), arrivals: [.init(owner: xcode, day: 1001, bytes: gb), .init(owner: xcode, day: 1002, bytes: 2 * gb)])
        #expect(d.pages.map(\.day) == [1001, 1002] && d.pages.map(\.added) == [6 * gb, 2 * gb])
    }

    /// Permission given or taken away is not growth.
    @Test func whatCouldBeReadOnlyOnceIsNotGrowth() {
        var d = DiskDiary()
        d.note(reading(noon(1000), used: 100 * gb, ["~/Library/Containers": (.place("~/Library"), 0), "x": (xcode, 10 * gb)], closed: ["~/Library/Containers"]), arrivals: [])
        d.note(reading(noon(1001), used: 103 * gb, ["~/Library/Containers/com.docker.docker": (docker, 40 * gb), "x": (xcode, 13 * gb)]), arrivals: [])
        #expect(d.pages == [.init(day: 1001, changes: [.init(xcode, 3 * gb)])])
        d.note(reading(noon(1002), used: 105 * gb, ["~/Library/Containers/com.docker.docker": (docker, 42 * gb), "x": (xcode, 13 * gb)]), arrivals: [])
        #expect(d.pages.last == .init(day: 1002, changes: [.init(docker, 2 * gb)]))
    }

    /// Readings of before know only how much is shared, not by whom.
    @Test func whatChangedHandsIsNotGrowth() {
        let game = DiskOwner.place("~/oyin")
        var d = DiskDiary()
        d.note(reading(noon(1000), used: 200 * gb, ["g": (game, 30 * gb), "w": (.worktrees, 50 * gb), ":shared": (.shared, 75 * gb)]), arrivals: [])
        // One worktree went: 25 GB are the game's own again. It brought 2 GB more, and macOS 6 GB.
        d.note(reading(noon(1001), used: 200 * gb, ["g": (game, 57 * gb), "w": (.worktrees, 42 * gb), ":shared": (.shared, 50 * gb)]), arrivals: [.init(owner: game, day: 1001, bytes: 12 * gb)])
        #expect(d.pages == [.init(day: 1001, changes: [.init(.system, 6 * gb), .init(game, 2 * gb), .init(.worktrees, -8 * gb)])])
        // And one was made.
        d.note(reading(noon(1002), used: 201 * gb, ["g": (game, 37 * gb), "w": (.worktrees, 43 * gb), ":shared": (.shared, 70 * gb)]), arrivals: [])
        #expect(d.pages.last == .init(day: 1002, changes: [.init(.worktrees, gb)]))
    }

    /// The temporary files are looked at since 0.21. On the first day they are nobody's growth, from then on they have a line of their own.
    @Test func aPlaceLookedAtForTheFirstTimeIsNotGrowth() {
        func look(_ day: Int, used: Int64, passing: Int64?) -> DiskReading {
            var r = reading(noon(day), used: used * gb, ["~": (.place("~"), 10 * gb)].merging(passing.map { ["/private/tmp": (.temporary, $0 * gb)] } ?? [:]) { $1 })
            r.places = passing == nil ? nil : ["~", "/private/tmp"]
            return r
        }
        var d = DiskDiary()
        d.note(look(1000, used: 100, passing: nil), arrivals: [])
        d.note(look(1001, used: 101, passing: 30), arrivals: [])
        #expect(d.pages == [.init(day: 1001, changes: [.init(.system, gb)])])
        d.note(look(1002, used: 91, passing: 18), arrivals: [])
        #expect(d.pages.last == .init(day: 1002, changes: [.init(.system, 2 * gb), .init(.temporary, -12 * gb)]))
        #expect(owners.top("/private/var/folders").owner == .temporary)
    }

    /// What the week says about its growers has to agree with what the disk lost in it.
    @Test func theWeekAddsUpToTheDisk() {
        let game = DiskOwner.place("~/oyin")
        var d = DiskDiary()
        // Traced: 60 GB came to the game in these days and are still here. What they took the place of nobody knows.
        d.note(reading(noon(1000), used: 100 * gb, ["g": (game, 60 * gb), "x": (xcode, 5 * gb), "t": (.temporary, 20 * gb)]), arrivals: [.init(owner: game, day: 998, bytes: 40 * gb), .init(owner: game, day: 1000, bytes: 20 * gb)])
        #expect(FillWatch.growers(d, today: 1000).map(\.net) == [60 * gb] && FillWatch.week(d, today: 1000).map(\.net) == [60 * gb])
        d.note(reading(noon(1001), used: 109 * gb, ["g": (game, 66 * gb), "x": (xcode, 8 * gb), "t": (.temporary, 20 * gb)]), arrivals: [])
        #expect(FillWatch.week(d, today: 1001).map(\.net) == [6 * gb, 3 * gb])
        // More came than the disk lost, so the last line says why.
        d.note(reading(noon(1002), used: 105 * gb, ["g": (game, 71 * gb), "x": (xcode, 11 * gb), "t": (.temporary, 8 * gb)]), arrivals: [])
        #expect(FillWatch.week(d, today: 1002).map(\.owner) == [game, xcode, .temporary] && FillWatch.week(d, today: 1002).map(\.net) == [11 * gb, 6 * gb, -12 * gb])
        #expect(FillWatch.growers(d, today: 1002).map(\.net) == [11 * gb, 6 * gb])
        #expect(DiskDiary.sums(d.measured(last: 7, today: 1002)).reduce(0) { $0 + $1.net } == 5 * gb)
        #expect(d.pages.map(\.isTraced) == [true, true, false, false])
    }

    @Test func changesAddUpToTheDisk() {
        var d = DiskDiary()
        d.note(reading(noon(1000), used: 100 * gb, ["x": (xcode, 50 * gb), "a": (.photos, 5 * gb)]), arrivals: [])
        d.note(reading(noon(1002), used: 109 * gb, ["x": (xcode, 57 * gb), "a": (.photos, 5 * gb + 3), "t": (.trash, 4 * gb)]),
               arrivals: [.init(owner: xcode, day: 1001, bytes: 5 * gb), .init(owner: .trash, day: 1002, bytes: 9 * gb)])
        #expect(d.pages.flatMap(\.changes).reduce(0) { $0 + $1.bytes } == 9 * gb)
        // Nobody wrote down the free space of the day between, which is no reason to find something unknown.
        #expect(!d.pages.flatMap(\.changes).contains { $0.owner == .unknown })
    }

    @Test func everyDayAddsUpToItsFreeSpace() {
        let game = DiskOwner.place("~/oyin")
        var d = DiskDiary()
        d.note(reading(noon(1000), used: 100 * gb, ["g": (game, 30 * gb), "d": (docker, 9 * gb), "s": (.swap, 5 * gb)]), arrivals: [])
        // The disk won 3 GB on the first evening, lost 8 the day after and 6 on the last one. Docker's one file grew by 3 GB, macOS gave back 4 and its memory 3.
        d.note(reading(noon(1002), used: 111 * gb, ["g": (game, 45 * gb), "d": (docker, 12 * gb), "s": (.swap, 2 * gb)]),
               arrivals: [(1000, 1), (1001, 10), (1002, 4)].map { Arrival(owner: game, day: $0, bytes: $1 * gb) },
               levels: DiskHistory([.init(day: 1000, free: 903 * gb), .init(day: 1001, free: 895 * gb)]))
        #expect(d.pages == [.init(day: 1000, changes: [.init(game, gb), .init(.system, -4 * gb)]),
                            .init(day: 1001, changes: [.init(game, 10 * gb), .init(.swap, -2 * gb)]),
                            .init(day: 1002, changes: [.init(game, 4 * gb), .init(docker, 3 * gb), .init(.swap, -gb)])])
    }

    /// 12 GB came in the evening and were gone by noon. macOS is not said to have done it, and nobody else either.
    @Test func whatCameAndWentUnseenIsNobodys() {
        func diary(evening free: Int64) -> DiskDiary {
            var d = DiskDiary()
            d.note(reading(noon(1000), used: 100 * gb, ["x": (xcode, 5 * gb)]), arrivals: [])
            d.note(reading(noon(1001), used: 102 * gb, ["x": (xcode, 7 * gb)]), arrivals: [.init(owner: xcode, day: 1001, bytes: 2 * gb)], levels: DiskHistory([.init(day: 1000, free: free)]))
            return d
        }
        let d = diary(evening: 888 * gb)
        #expect(d.pages == [.init(day: 1000, changes: [.init(.unknown, 12 * gb)]), .init(day: 1001, changes: [.init(xcode, 2 * gb), .init(.unknown, -12 * gb)])])
        #expect(d.answer(today: 1001) == .day(1001, xcode, 2 * gb))
        #expect(FillWatch.growers(d, today: 1001).map(\.owner) == [xcode])
        #expect(DiskOwner(word: DiskOwner.unknown.word) == .unknown)
        // Crumbs are not worth a line.
        #expect(diary(evening: 900 * gb - 10_000_000).pages == [.init(day: 1001, changes: [.init(xcode, 2 * gb)])])
    }

    @Test func forgetsAfterThreeMonthsAndSurvivesTheClock() throws {
        var d = DiskDiary()
        d.note(reading(noon(1000), used: 100 * gb, ["x": (xcode, 50 * gb)]), arrivals: [.init(owner: xcode, day: 990, bytes: gb)])
        d.note(reading(noon(1081), used: 100 * gb, ["x": (xcode, 50 * gb)]), arrivals: [])
        #expect(d.pages.isEmpty)
        d.note(reading(noon(900), used: 100 * gb, ["x": (xcode, 50 * gb)]), arrivals: [])
        #expect(d.started == 900)
        let s = try Sandbox(), file = DiskDiary.file(in: s.workspace, id: "x")
        #expect(DiskDiary.load(file).isEmpty)
        try d.save(file)
        #expect(DiskDiary.load(file) == d)
    }

    @Test func onlyOneReadsAtATime() async throws {
        let s = try Sandbox(), file = DiskDiary.file(in: s.workspace, id: "x")
        let inner = await DiskDiary.alone(file) { await DiskDiary.alone(file) { 1 } }
        #expect(inner == .some(nil))
        #expect(await DiskDiary.alone(file) { 1 } == 1)
    }

    // MARK: The answer

    private func diary(_ days: [(Int, [(DiskOwner, Int64)])]) -> DiskDiary {
        var d = DiskDiary()
        d.note(reading(noon(1000), used: 100 * gb, [:]), arrivals: days.flatMap { day, all in all.map { Arrival(owner: $0.0, day: day, bytes: $0.1) } })
        return d
    }

    @Test func answersInTheRightWay() {
        #expect(diary([]).answer(today: 1000) == .quiet)
        #expect(diary([(999, [(xcode, gb / 2)])]).answer(today: 1000) == .quiet)
        // This week matters more than a bigger day three weeks ago.
        #expect(diary([(980, [(docker, 30 * gb)]), (998, [(xcode, 4 * gb)])]).answer(today: 1000) == .day(998, xcode, 4 * gb))
        #expect(diary([(980, [(docker, 30 * gb)])]).answer(today: 1000) == .day(980, docker, 30 * gb))
        // Little by little adds up to more than any single day.
        #expect(diary((994...1000).map { ($0, [(docker, 2 * gb)]) } + [(997, [(xcode, 3 * gb)])]).answer(today: 1000) == .slowly(docker, 14 * gb, days: 7))
        // A name helps more than "macOS".
        #expect(diary([(998, [(.system, 6 * gb), (xcode, 5 * gb)])]).answer(today: 1000) == .day(998, xcode, 5 * gb))
    }

    /// A tower of 2 GB and "nothing big happened" over it cannot both be right.
    @Test func aDayOfManySmallThingsIsToldToo() {
        let many: [DiskOwner] = [xcode, docker, .system, .temporary]
        #expect(diary([(1000, many.map { ($0, 6 * gb / 10) })]).answer(today: 1000) == .together(24 * gb / 10, day: 1000, days: 7))
        // Little by little and by everybody.
        #expect(diary((994...1000).map { ($0, [(xcode, gb / 10), (docker, gb / 10)]) }).answer(today: 1000) == .together(14 * gb / 10, day: nil, days: 7))
        // One name says more than a sum.
        #expect(diary([(1000, many.map { ($0, 6 * gb / 10) } + [(.photos, 2 * gb)])]).answer(today: 1000) == .day(1000, .photos, 2 * gb))
    }

    @Test func whatWasCleanedExplainsNothing() {
        var d = diary([(998, [(xcode, 14 * gb), (docker, 3 * gb)])])
        d.note(reading(noon(1000, hour: 13), used: 100 * gb, ["x": (xcode, 20 * gb)]), arrivals: [.init(owner: xcode, day: 998, bytes: 14 * gb), .init(owner: docker, day: 998, bytes: 3 * gb)])
        d.note(reading(noon(1001), used: 86 * gb, ["x": (xcode, 6 * gb)]), arrivals: [])
        #expect(d.answer(today: 1001) == .day(998, docker, 3 * gb))
    }

    // MARK: The forecast

    private let pace = DiskHistory.Pace(bytes: 66 * gb, days: 11)

    @Test func oneBigInstallIsNotAPace() {
        func fill(_ days: [Int64]) -> DiskHistory {
            var free = 200 * gb, h = DiskHistory()
            for (i, d) in days.enumerated() { free -= d * gb; h.note(free, on: 100 + i) }
            return h
        }
        #expect(fill([0, 1, 1, 15, 1, 1, 1, 1, 1, 1, 1]).forecast(total: 1000 * gb) == .fills(inDays: 176, .init(bytes: 9 * gb, days: 9, isWhole: false)))
        #expect(fill([0, 1, 15, 1, 1, 15, 1, 1, 1, 7, 7]).forecast(total: 1000 * gb) == .fills(inDays: 30, .init(bytes: 50 * gb, days: 10)))
        #expect(fill([0, 0, 0, 14, 0, 0, 0]).forecast(total: 1000 * gb) == .steady)
    }

    @Test func lateReadingErasesNothing() {
        var d = diary([(990, [(docker, 9 * gb)])])
        d.note(reading(noon(1001, hour: 15), used: 120 * gb, ["x": (xcode, 20 * gb)]), arrivals: [.init(owner: xcode, day: 1001, bytes: 20 * gb)])
        let kept = d
        // It began an hour earlier and took longer.
        d.note(reading(noon(1001, hour: 14), used: 110 * gb, ["x": (xcode, 10 * gb)]), arrivals: [])
        #expect(d == kept && d.pages.map(\.day) == [990, 1001])
        // A clock set back by weeks begins anew instead of keeping days that have not come.
        d.note(reading(noon(970), used: 100 * gb, [:]), arrivals: [])
        #expect(d.started == 970 && d.pages.isEmpty)
    }

    // MARK: The ribbon

    @Test func ribbonKeepsOneScale() throws {
        let r = Ribbon(diary([(980, [(docker, 9 * gb)]), (998, [(xcode, 14 * gb), (docker, 4 * gb)])]), today: 1000)
        #expect(r.columns.map(\.day) == Array(971...1000))
        #expect(r.owners == [xcode, docker])
        let busy = try #require(r[998]), calm = try #require(r[980])
        // The busiest day reaches 90 % of the cloth, and half as much stands half as high.
        #expect(abs(busy.came.last!.to - 0.9) < 0.001 && abs(calm.came.last!.to - 0.45) < 0.001)
        #expect(busy.came.map(\.owner) == [xcode, docker] && busy.came[0].to == busy.came[1].from)
        #expect(r.peak?.day == 998)
        #expect(r.columns.filter { $0.added == 0 }.allSatisfy { $0.came.isEmpty && $0.went.isEmpty })
    }

    @Test func quietMonthStaysLow() throws {
        let r = Ribbon(diary([(990, [(xcode, 300_000_000)])]), today: 1000)
        #expect(abs(try #require(r[990]).came[0].to - 0.1) < 0.001)
        #expect(Ribbon(DiskDiary(), today: 1000).columns.count == 30)
    }

    @Test func manyPartsBecomeOneTip() throws {
        let many = (1...12).map { (DiskOwner.program("p\($0)"), Int64($0) * gb) }
        let day = try #require(Ribbon(diary([(998, many)]), today: 1000)[998])
        #expect(day.came.count == Ribbon.most && day.came.last?.owner == .small)
        #expect(day.came.reduce(0) { $0 + $1.bytes } == 78 * gb)
    }

    @Test func threadsAreOnlyForTheNearFuture() {
        func ahead(_ f: DiskHistory.Forecast) -> Int? { Ribbon(DiskDiary(), forecast: f, today: 1000).ahead }
        #expect(ahead(.fills(inDays: 9, pace)) == 9)
        #expect(ahead(.fills(inDays: 0, pace)) == 1)
        #expect(ahead(.fills(inDays: 15, pace)) == nil && ahead(.steady) == nil && ahead(.grows(pace, isFast: true)) == nil)
    }

    // MARK: Speaking up in time

    @Test func tellsOnceAWeek() {
        let now = Date.now
        func tells(_ days: Int, _ told: (ago: Double, days: Int)? = nil) -> Bool {
            FillWatch.shouldTell(.fills(inDays: days, pace), told: told.map { .init(date: now.addingTimeInterval(-$0.ago * 86_400), days: $0.days) }, now: now)
        }
        #expect(tells(14) && !tells(15) && !FillWatch.shouldTell(.steady, told: nil, now: now) && !FillWatch.shouldTell(.grows(pace, isFast: true), told: nil, now: now))
        #expect(!tells(9, (2, 11)) && tells(6, (7, 12)))
        #expect(tells(3, (1, 5)) && !tells(2, (1, 3)))
        #expect(tells(9, (-1, 9)))
    }

    @Test func growersAreThoseWhoCanBeAsked() {
        let d = diary([(985, [(docker, 40 * gb)]), (998, [(.system, 9 * gb), (xcode, 5 * gb), (.place("~/Movies"), 6 * gb), (docker, gb / 10)])])
        #expect(FillWatch.growers(d, today: 1000).map(\.owner) == [.place("~/Movies"), xcode])
    }

    @Test func pageIsDueOnceADay() {
        let now = Date.now
        func due(_ hours: Double?, battery: Bool = false, low: Bool = false) -> Bool { DiaryRule.isDue(hours.map { now.addingTimeInterval(-$0 * 3600) }, onBattery: battery, lowPower: low, now: now) }
        #expect(due(21) && !due(19) && !due(48, battery: true) && due(73, battery: true))
        // Never begun, or saving power: the disk is left alone.
        #expect(!due(nil) && !due(100, low: true))
    }

    @Test func forecastSpeaksWhenNothingElseHurts() {
        var s = Diagnosis.Signs()
        s.disk = DiskSpace(total: 1000 * gb, free: 60 * gb)
        s.forecast = .fills(inDays: 9, pace)
        #expect(Diagnosis.of(s).cause == .filling(days: 9, pace) && Diagnosis.of(s).step == .history)
        for f in [DiskHistory.Forecast.fills(inDays: 40, pace), .grows(pace, isFast: true)] { s.forecast = f; #expect(Diagnosis.of(s).cause == .fine) }
        s.forecast = .fills(inDays: 1, pace); s.disk?.free = 2 * gb
        #expect(Diagnosis.of(s).cause == .disk)
    }

    @Test func twoWritersLoseNothing() async throws {
        let s = try Sandbox()
        let keeper = DiaryKeeper(s.workspace.home.appending(path: "diary/disk.json"))
        #expect(keeper.load().isEmpty)
        _ = try await keeper.keep(reading(noon(1000), used: 100 * gb, ["x": (xcode, 20 * gb), "d": (docker, 9 * gb)]), arrivals: [], levels: DiskHistory())
        let kept = try await keeper.keep(reading(noon(1001), used: 114 * gb, ["x": (xcode, 34 * gb), "d": (docker, 9 * gb)]), arrivals: [Arrival(owner: xcode, day: 1001, bytes: 14 * gb)], levels: DiskHistory())
        #expect(kept.answer(today: 1001) == .day(1001, xcode, 14 * gb) && keeper.load() == kept)
        // While one is reading, another does not start.
        let second: Bool? = try await keeper.readAlone { try await keeper.readAlone { true } ?? false }
        #expect(second == false)
    }
}
