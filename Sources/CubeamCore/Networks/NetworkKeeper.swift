import Darwin
import Foundation
import Synchronization

/// The one who writes the book of networks. The recorder hands it the counters it reads every second anyway, so counting networks wakes nobody up.
/// Kept on this Mac only and never thrown away.
public final class NetworkKeeper: @unchecked Sendable {
    public let file: URL
    /// Writing to a busy disk may take its time, and the recorder must not wait.
    private let writing = DispatchQueue(label: "uz.cubeam.networks.file", qos: .utility)
    private let tally = Mutex<NetworkTally?>(nil)
    // Below is touched by the recording thread only.
    private lazy var watch = NetworkWatch()
    private var lock: Int32 = -1, triedAt = -Double.infinity, savedAt = 0.0, savedTurns = 0
    private var sealed: (raw: [NetworkLink], links: [NetworkLink]) = ([], [])

    public init(_ file: URL) { self.file = file }
    deinit { if lock >= 0 { close(lock) } }

    /// Next to the app's own files.
    public static func file(in w: Workspace, id: String) -> URL { w.library.appending(path: "Application Support/\(id)/networks") }

    /// As it is at this moment. Empty until counting has begun.
    public var book: NetworkBook { tally.withLock { $0?.book } ?? NetworkBook() }
    public func rename(_ id: KnownNetwork.ID, to name: String?) {
        tally.withLock { $0?.book.rename(id, to: name) }
        save()
    }

    /// The cards with a network behind them.
    var cards: Set<UInt32> { lock >= 0 ? Set(watch.links.map(\.card)) : [] }

    func note(_ counts: [UInt32: NetworkTally.Count], now: Double, awake: Double) {
        guard begin(awake) else { return }
        let raw = watch.links
        tally.withLock { t in
            guard t != nil else { return }
            if raw != sealed.raw {
                let salt = t!.book.salt
                sealed = (raw, raw.map { NetworkLink(card: $0.card, marks: $0.marks.sealed(with: salt), isMetered: $0.isMetered) })
            }
            t!.note(counts, sealed.links, now: now, awake: awake, at: .now)
        }
        let turns = tally.withLock { $0?.turns ?? 0 }
        if awake - savedAt > 300 || turns != savedTurns {
            savedAt = awake; savedTurns = turns
            save()
        }
    }

    /// Who sent and received since the last time.
    func note(_ users: [(user: NetworkBook.User, bytes: Int64)]) {
        guard lock >= 0, !users.isEmpty else { return }
        tally.withLock { $0?.book.add(users, on: DiskHistory.day()) }
    }

    /// Two menu bars side by side, as in the moment of an update, would count everything twice. Whoever has the lock counts, the other one asks again later.
    private func begin(_ awake: Double) -> Bool {
        if lock >= 0 { return true }
        guard awake - triedAt > 10 else { return false }
        triedAt = awake
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let fd = open(file.path + ".lock", O_RDWR | O_CREAT | O_CLOEXEC, 0o600)
        guard fd >= 0 else { return false }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0, var t = Self.load(file) else { close(fd); return false }
        t.wakeUp(boot: Self.boot, awake: awake)
        lock = fd; savedAt = awake
        tally.withLock { $0 = t }
        return true
    }

    /// Returns when it is on the disk: the menu bar is about to quit or the Mac to sleep.
    public func saveNow() { writing.sync { write() } }
    private func save() { writing.async { [self] in write() } }
    private func write() {
        guard let t = tally.withLock({ $0 }) else { return }
        do { try Self.save(t, file) } catch { NSLog("Cubeam networks: \(error)") }
    }

    // MARK: On the disk

    /// The book for whoever only reads it.
    public static func read(_ file: URL) -> NetworkBook {
        var book = load(file, keepsBad: true)?.book ?? NetworkBook()
        book.isOn = false
        return book
    }

    /// nil when the file is there and the disk does not give it: then nothing may be written over it.
    static func load(_ file: URL, keepsBad: Bool = false) -> NetworkTally? {
        let packed: Data
        do { packed = try Data(contentsOf: file) } catch {
            return (error as? CocoaError)?.code == .fileReadNoSuchFile ? NetworkTally() : nil
        }
        if let data = try? (packed as NSData).decompressed(using: .lzfse) as Data, let t = try? PropertyListDecoder().decode(NetworkTally.self, from: data) { return t }
        // Years of figures are not thrown away because one version could not read them.
        if !keepsBad {
            let aside = file.deletingLastPathComponent().appending(path: "\(file.lastPathComponent).\(Int(Date.now.timeIntervalSince1970))")
            guard (try? FileManager.default.moveItem(at: file, to: aside)) != nil else { return nil }
        }
        return NetworkTally()
    }
    static func save(_ t: NetworkTally, _ file: URL) throws {
        let coder = PropertyListEncoder()
        coder.outputFormat = .binary
        try (coder.encode(t) as NSData).compressed(using: .lzfse).write(to: file, options: .atomic)
        // Where a Mac has been is nobody else's business.
        chmod(file.path, 0o600)
    }

    /// Another one each time the Mac is started.
    private static let boot: String = {
        var size = 0
        sysctlbyname("kern.bootsessionuuid", nil, &size, nil, 0)
        var raw = [CChar](repeating: 0, count: max(1, size))
        sysctlbyname("kern.bootsessionuuid", &raw, &size, nil, 0)
        return ProcessTable.string(raw)
    }()
}
