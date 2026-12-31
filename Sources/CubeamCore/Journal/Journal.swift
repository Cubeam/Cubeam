import Darwin
import Foundation
import Synchronization

/// What Cubeam has done on this Mac and what went wrong, a line for each, kept for 90 days. It lies only here: nothing sends it but the person's own press (`JournalText`).
/// Presses and opened pages are not written down: a list of clicks would be a list of the person. What a list that was read has found is told in numbers.
///
/// The main app, its menu bar and the works in the background all write, each on its own. So a line is one single `write` at the end of the file of its day.
public struct Journal: Sendable, Equatable {
    public static let days = 90
    /// Something that fails without end must not fill the disk.
    static let mostADay: Int64 = 8_000_000, most: Int64 = 16_000_000

    let folder: URL, part: Deed.Part, version: String

    public init(in w: Workspace, id: String, part: Deed.Part, version: String) {
        folder = w.library.appending(path: "Application Support/\(id)/journal")
        (self.part, self.version) = (part, version)
    }

    /// The journal of this program. None in the tests and in a bare debug binary, which carries the name of the real app.
    public static var here: Journal? {
        get { own.withLock { $0 } }
        set { own.withLock { $0 = newValue } }
    }
    private static let own = Mutex<Journal?>(nil)

    // MARK: Writing

    /// A journal that cannot be written holds nobody up.
    public func write(_ deed: Deed) {
        var deed = deed
        deed.part = part
        // A report of macOS tells of the version that ran then.
        if deed.version.isEmpty { deed.version = version }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        guard let line = try? encoder.encode(deed) else { return }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let fd = open(folder.appending(path: Self.file(of: .now)).path, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard fd >= 0 else { return }
        defer { close(fd) }
        var st = stat()
        guard fstat(fd, &st) == 0, st.st_size < Self.mostADay else { return }
        // Each begins with a new line: after one that was cut off by a full disk the next can still be read.
        _ = (Data("\n".utf8) + line).withUnsafeBytes { Darwin.write(fd, $0.baseAddress, $0.count) }
    }

    /// Something of Cubeam's own has failed. The same thing is written once in an hour: some of it is tried every few seconds.
    public static func problem(_ area: Deed.Area, _ error: any Error, _ details: [String] = []) {
        NSLog("Cubeam \(area.rawValue): \(error)")
        here?.problem(area, error, details)
    }
    /// For what has no error, only words for the person. `code` is the same in every language.
    public static func problem(_ area: Deed.Area, code: String, words: String) { here?.problem(area, .init(code: code, words: words, numbers: [])) }

    func problem(_ area: Deed.Area, _ error: any Error, _ details: [String] = [], now: Date = .now) {
        if !Self.isStop(error) { problem(area, Deed.Trouble(error), details, now: now) }
    }
    private func problem(_ area: Deed.Area, _ trouble: Deed.Trouble, _ details: [String] = [], now: Date = .now) {
        var d = Deed(.problem, at: now)
        (d.area, d.trouble, d.details) = (area, trouble, details.isEmpty ? nil : details)
        let key = [folder.path, area.rawValue, trouble.code].joined(separator: " ")
        let isNew = Self.told.withLock { t in
            if let last = t[key], now.timeIntervalSince(last) < 3600 { return false }
            t[key] = now
            return true
        }
        if isNew { write(d) }
    }
    private static let told = Mutex<[String: Date]>([:])

    /// The person has stopped it, which is no fault.
    static func isStop(_ error: any Error) -> Bool { error is CancellationError || error as? FreezeError == .stopped }

    // MARK: Reading

    /// The oldest first. A line that cannot be read, of a later version perhaps, is left out.
    public func deeds(since: Date = .distantPast) -> [Deed] {
        let decoder = JSONDecoder(), first = Self.file(of: since)
        decoder.dateDecodingStrategy = .iso8601
        let all = files().filter { since == .distantPast || $0.name >= first }.flatMap { f in
            ((try? Data(contentsOf: folder.appending(path: f.name))) ?? Data()).split(separator: 10).compactMap { try? decoder.decode(Deed.self, from: Data($0)) }
        }.filter { $0.at >= since }
        // Those of the same second stay as they were written. A crash is written down later than it was.
        return all.enumerated().sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element)
    }

    // MARK: Forgetting

    /// Forgets what is older than 90 days, and the oldest days of a journal that has grown too large.
    public func tidy(now: Date = .now) {
        let first = Self.file(of: now.addingTimeInterval(-Double(Self.days) * 86_400)), today = Self.file(of: now)
        var left = files(), size = left.reduce(0) { $0 + $1.size }
        while let f = left.first, f.name < first || size > Self.most, f.name < today {
            unlink(folder.appending(path: f.name).path)
            size -= f.size
            left.removeFirst()
        }
    }

    /// By the clock of Greenwich, so that a journey does not make a day twice.
    static func file(of date: Date) -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .gmt
        let p = c.dateComponents([.year, .month, .day], from: max(date, Date(timeIntervalSince1970: 0)))
        return String(format: "%04d-%02d-%02d.jsonl", p.year!, p.month!, p.day!)
    }
    /// The oldest first. Whatever else lies there is not the journal's.
    func files() -> [(name: String, size: Int64)] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted().compactMap { name in
            var st = stat()
            guard name.wholeMatch(of: /\d{4}-\d{2}-\d{2}\.jsonl/) != nil, lstat(folder.appending(path: name).path, &st) == 0, st.st_mode & S_IFMT == S_IFREG else { return nil }
            return (name, st.st_size)
        }
    }
}

// MARK: What is done to programs

extension Journal {
    /// A program was asked to end, or made to. `why`: it did not.
    public static func ended(_ name: String, app: String? = nil, kind: String? = nil, byForce: Bool = false, _ why: SafetyError? = nil) {
        guard let here else { return }
        var d = Deed(byForce ? .forced : .closed, name, kind: kind)
        (d.app, d.trouble) = (app, why.map { .init($0) })
        here.write(d)
    }
    /// This version is here for the first time.
    public static func came(_ version: String, after old: String?) {
        guard let here else { return }
        var d = Deed(.updated, version)
        d.details = old.map { ["from \($0)"] }
        here.write(d)
    }
}

// MARK: What is done to files

extension Journal {
    /// What has gone to the Trash, or past it when its own program has erased it. What of it had to stay gets a line of its own.
    func went(_ r: Removed, in w: Workspace) {
        var d = Deed(r.moves.isEmpty ? .erased : .trashed, r.item, places: r.moves.isEmpty ? r.item.places : r.moves.map(\.from.path), in: w, why: r.why)
        if r.stillRuns { d.details = (d.details ?? []) + ["service still runs"] }
        if r.innerRuns { d.details = (d.details ?? []) + ["service inside still runs"] }
        write(d)
        guard let left = r.refused else { return }
        stayed(.trashed, left.item, left.trouble ?? Deed.Trouble(code: left.code, words: left.reason, numbers: []), in: w)
    }
    func failed(_ act: Deed.Act, _ item: CleanItem, _ error: any Error, heard: [String] = [], in w: Workspace) {
        if !Self.isStop(error) { stayed(act, item, Deed.Trouble(error, heard: heard), in: w) }
    }
    private func stayed(_ act: Deed.Act, _ item: CleanItem, _ trouble: Deed.Trouble, in w: Workspace) {
        var d = Deed(act, item, places: item.places, in: w)
        d.trouble = trouble
        write(d)
    }

    /// For a deed that is not done to a row of a list. It is written down when it is over, with the trouble if there was one.
    static func note<T>(in w: Workspace, _ deed: Deed, _ work: () async throws -> T) async throws -> T {
        guard let journal = w.journal else { return try await work() }
        let heard = Undertone()
        do {
            let out = try await Undertone.$now.withValue(heard) { try await work() }
            journal.end(deed)
            return out
        } catch {
            journal.end(deed, error, heard: heard.numbers)
            throw error
        }
    }
    func end(_ deed: Deed, _ error: (any Error)? = nil, heard: [String] = []) {
        var deed = deed
        deed.at = .now
        if let error {
            if Self.isStop(error) { return }
            deed.trouble = .init(error, heard: heard)
        }
        write(deed)
    }
}
