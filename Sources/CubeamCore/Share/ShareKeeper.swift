import Foundation

/// What has been told already, what happened since, and the packet that is on its way. One small file on this Mac, and the only door to the other side.
/// The app, the menu bar's helpers and the daily look all write through it. Whether the person has agreed is asked by whoever calls.
public struct ShareKeeper: Sendable {
    public let file: URL, terms: Int
    /// `terms`: the ones the person agrees to now.
    public init(_ file: URL, terms: Int) { self.file = file; self.terms = terms }
    public static func file(in w: Workspace, id: String) -> URL { w.library.appending(path: "Application Support/\(id)/share/state.json") }

    struct State: Codable, Equatable {
        /// The month that `told` belongs to.
        var month = ""
        var told: Set<String> = []
        /// Freed, failed and stuck since the last packet, and the terms they were noted under.
        var happened: [ShareFact] = []
        var terms = 0
        /// What was noted under other terms is not carried over to new ones.
        mutating func turn(to new: Int) { if terms != new { terms = new; happened = [] } }
        /// Sent again exactly as it was, under the terms it was made with, until the other side says it has it.
        var packet: SharePacket?
        var sentAt: Date?
        var triedAt: Date?
    }

    // MARK: What happens meanwhile

    /// What a clean-up came to, by the lists the things are from, wherever it was started. Names of files are not even looked at.
    public func note(freed: [CleanItem] = [], failed: [RemovalFailure] = [], apps: PublicApps = .known, mayGo: () -> Bool = { true }) {
        var new = freed.map { ShareFact(.freed, $0.list, sum: $0.size) }
        new += failed.map { ShareFact(.failed, $0.item.list, $0.code, sum: $0.item.size) }
        for f in failed { if let app = f.item.appID.flatMap(apps.app) { new.append(ShareFact(.stuck, app.id, f.code)) } }
        note(new, mayGo: mayGo)
    }
    /// `mayGo` is asked once nobody else can write: a no that came meanwhile has emptied the file, or will as soon as this is done.
    public func note(_ new: [ShareFact], mayGo: () -> Bool = { true }) {
        guard !new.isEmpty else { return }
        change { s in
            guard mayGo() else { return }
            s.turn(to: terms)
            for f in new {
                if let n = s.happened.firstIndex(where: { $0.kind == f.kind && $0.a == f.a && $0.b == f.b }) {
                    s.happened[n].count += f.count
                    s.happened[n].sum += f.sum
                } else if s.happened.count < 500 { s.happened.append(f) }
            }
        }
    }
    /// The person has said no. What had not gone yet never goes. What was told this month is remembered, so that a later yes does not count this Mac twice.
    public func forget() { change { $0.happened = []; $0.packet = nil } }

    // MARK: Sending

    static let day: TimeInterval = 20 * 3600, pause: TimeInterval = 3600
    public func isDue(now: Date = .now) -> Bool {
        let s = load()
        func isPast(_ d: Date?, _ t: TimeInterval) -> Bool { d.map { now.timeIntervalSince($0) >= t || $0 > now } ?? true }
        // Twenty hours, so that a daily job is never some seconds too early, and never twice on one date.
        return isPast(s.sentAt, Self.day) && s.sentAt.map({ Calendar.current.isDate($0, inSameDayAs: now) }) != true && isPast(s.triedAt, Self.pause)
    }

    public enum End: Sendable, Equatable { case sent(Int), nothing, busy, offline, refused }
    /// One go, if one is due. `gather` hears what has been told this month already. `mayGo` is asked again just before anything leaves this Mac.
    @discardableResult public func send(to address: URL, now: Date = .now, mayGo: @Sendable () -> Bool, gather: @Sendable (@escaping @Sendable (String) -> Bool) async -> [ShareFact]) async -> End {
        await DiskDiary.alone(file.deletingLastPathComponent().appending(path: "sending")) {
            guard isDue(now: now), mayGo() else { return .nothing }
            let month = SharePacket.month(now), old = load()
            var packet = old.packet
            // Months later nobody can say any more where it belongs.
            if let p = packet, p.month != month, p.month != SharePacket.month(now.addingTimeInterval(-3 * 86_400)) { packet = nil }
            if packet == nil {
                let told = old.month == month ? old.told : [], facts = await gather { told.contains($0) }
                change { s in
                    guard mayGo() else { return }
                    s.turn(to: terms)
                    if s.month != month { (s.month, s.told) = (month, []) }
                    // What happened comes first: the rest is still there tomorrow, should it not all fit.
                    let new = s.happened.map { var f = $0; f.sum = ShareFact.about(f.sum); return f } + facts.filter { $0.once.map(s.told.contains) != true }
                    s.happened = []
                    s.packet = new.isEmpty ? nil : SharePacket(terms: terms, month: month, facts: Array(new.prefix(Self.most)))
                    if new.isEmpty { s.sentAt = now }
                    packet = s.packet
                }
            }
            guard let packet else { return .nothing }
            change { $0.triedAt = now }
            guard mayGo(), load().packet == packet else { return .nothing }
            let end = await Self.post(packet, to: address)
            change { s in
                // A no that came meanwhile has taken the packet away. What has arrived is still remembered as told.
                switch end {
                case .sent:
                    if s.month == packet.month { s.told.formUnion(packet.facts.compactMap(\.once)) }
                    s.sentAt = now
                    s.packet = nil
                // It will not be taken tomorrow either.
                case .refused: s.sentAt = now; s.packet = nil
                default: break
                }
            }
            return end
        } ?? .busy
    }
    /// The other side takes no more at one time.
    static let most = 1000

    static func post(_ packet: SharePacket, to address: URL) async -> End {
        var request = URLRequest(url: address.appending(path: "hisob"), timeoutInterval: 30)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // Otherwise macOS adds its own version and the person's languages here.
        request.setValue("Cubeam", forHTTPHeaderField: "User-Agent")
        request.setValue("*", forHTTPHeaderField: "Accept-Language")
        request.httpBody = try? JSONEncoder().encode(packet)
        let session = AIClient.session()
        defer { session.finishTasksAndInvalidate() }
        guard let (_, response) = try? await session.data(for: request), let code = (response as? HTTPURLResponse)?.statusCode else { return .offline }
        return switch code { case 200: .sent(packet.facts.count); case 400, 413: .refused; default: .offline }
    }

    // MARK: The file

    func load() -> State { (try? Data(contentsOf: file)).flatMap { try? JSONDecoder().decode(State.self, from: $0) } ?? State() }
    /// One after another, whichever process it is. It names apps of this Mac, so nobody else on it may read it.
    private func change(_ body: (inout State) -> Void) {
        let fm = FileManager.default
        try? fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let fd = Darwin.open(file.path + ".lock", O_RDWR | O_CREAT | O_CLOEXEC, 0o600)
        guard fd >= 0 else { return }
        defer { flock(fd, LOCK_UN); close(fd) }
        while flock(fd, LOCK_EX) != 0 { guard errno == EINTR else { return } }
        var s = load()
        let was = s
        body(&s)
        guard s != was, let data = try? JSONEncoder().encode(s), (try? data.write(to: file, options: .atomic)) != nil else { return }
        try? fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: file.path)
    }
}

extension CleanItem {
    /// The list a thing of this kind is found by.
    var list: String {
        switch kind {
        case .junk: "junk"
        case .largeFile: "large"
        case .copy: "copies"
        case .application, .trace: "apps"
        case .worktree, .buildCache, .agent, .pieces: "agents"
        case .developer, .simulator, .tool, .launcher: "developer"
        case .project, .thawed: "freezer"
        }
    }
}

extension ShareKeeper {
    /// Everything that has not arrived yet: the packet on its way, and what happened since. For whoever wants to see it before it goes.
    public var waiting: [ShareFact] { let s = load(); return (s.packet?.facts ?? []) + s.happened }
}
