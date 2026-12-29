import Foundation
import IOKit

/// Puts together what is told about this Mac. It only reads.
public struct ShareGather: Sendable {
    let workspace: Workspace, version: String, looks: URL, apps: PublicApps
    /// Without it nothing is walked that could make macOS ask a question.
    let fullAccess: Bool
    /// `version`: of Cubeam. `looks`: where the last lists lie.
    public init(_ w: Workspace, version: String, looks: URL, fullAccess: Bool, apps: PublicApps = .known) { workspace = w; self.version = version; self.looks = looks; self.fullAccess = fullAccess; self.apps = apps }

    static let sections = ["junk", "large", "copies", "apps", "agents", "developer"]

    /// `isTold`: what has been told this month is left out, and not measured either.
    public func facts(memory: OriginFacts?, isTold: @Sendable (String) -> Bool = { _ in false }) -> [ShareFact] {
        var all = mac() + installed() + found()
        all.removeAll { $0.once.map(isTold) == true }
        if let memory, fullAccess { all += folders(memory, isTold: isTold) }
        return all
    }

    // MARK: The Mac

    private func mac() -> [ShareFact] {
        let v = ProcessInfo.processInfo.operatingSystemVersion
        var all = [ShareFact(.mac), ShareFact(.macos, "\(v.majorVersion).\(v.minorVersion)"), ShareFact(.memory, "\(Int((Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824).rounded()))")]
        if let own = PublicApps.version(version) { all.append(ShareFact(.cubeam, own)) }
        if let m = Feedback.productName, m.wholeMatch(of: /(?:MacBook|Mac|iMac)[A-Za-z0-9 ,.()\-]{0,60}/) != nil { all.append(ShareFact(.model, m)) }
        if let c = Feedback.text("machdep.cpu.brand_string"), c.wholeMatch(of: /Apple M[0-9]{1,2}(?: (?:Pro|Max|Ultra))?/) != nil { all.append(ShareFact(.chip, c)) }
        if let d = DiskSpace.current(at: workspace.home), d.total > 0 {
            all.append(ShareFact(.disk, "\(Self.diskSize(d.total))", sum: ShareFact.about(d.free)))
            all.append(ShareFact(.full, "\(min(9, Int(d.used * 10 / d.total)))"))
        }
        return all
    }
    /// As it is sold: 256, 512, 1000 GB. The size to the byte differs from Mac to Mac.
    static func diskSize(_ bytes: Int64) -> Int {
        let gb = Double(bytes) / 1e9
        return [128, 256, 512, 1000, 2000, 4000, 8000].min { abs(Double($0) - gb) < abs(Double($1) - gb) }!
    }

    // MARK: Apps

    /// Every app once, however many copies there are. Cubeam itself and what belongs to macOS are not told of.
    private func here() -> (known: [(app: PublicApps.App, url: URL)], others: Int) {
        var known: [String: (app: PublicApps.App, url: URL)] = [:], others: Set<String> = []
        for (url, id) in AppScanner.bundles(in: workspace) where !id.hasPrefix("com.apple.") && !OwnID.isOwn(id) {
            let low = id.lowercased()
            if let app = apps.app(low) { if known[low] == nil { known[low] = (app, url) } } else { others.insert(low) }
        }
        return (known.values.sorted { $0.app.id < $1.app.id }, others.count)
    }
    private func installed() -> [ShareFact] {
        let here = here()
        var all = [ShareFact(.others, "apps", sum: Int64(here.others))]
        for (app, url) in here.known {
            all.append(ShareFact(.app, app.id))
            let info = NSDictionary(contentsOf: url.appending(path: "Contents/Info.plist"))
            if let v = (info?["CFBundleShortVersionString"] as? String).flatMap(PublicApps.version) { all.append(ShareFact(.version, app.id, v)) }
        }
        return all
    }

    /// The folders of public apps, as far as Cubeam has proven whose they are. All the rest is one figure.
    private func folders(_ memory: OriginFacts, isTold: @Sendable (String) -> Bool) -> [ShareFact] {
        let judge = OriginJudge(memory), rulings = judge.rulings(), home = workspace.home.path
        let known = Dictionary(here().known.map { ($0.app.id, $0.app) }, uniquingKeysWith: { a, _ in a })
        var named: [ShareFact: [String]] = [:], order: [ShareFact] = [], silent: Set<String> = []
        for e in OriginLeaving.errands(judge, rulings) {
            let app = known[e.trace.bundleID]
            for p in e.places {
                guard let app, p.isIts, let t = apps.template(p.path, home: home, of: app), Self.opens(p.path) else { silent.insert(p.path); continue }
                let fact = ShareFact(.folder, app.id, t)
                if named[fact] == nil { order.append(fact) }
                named[fact, default: []].append(p.path)
            }
        }
        // A folder that nobody was proved to own is in no errand.
        for r in rulings where [.unknown, .kept].contains(r.verdict) { silent.insert(r.path) }
        var all: [ShareFact] = order.filter { !isTold($0.once!) }.map { f in
            var f = f
            f.sum = ShareFact.about(named[f]!.reduce(0) { $0 + size($1) })
            return f
        }
        let rest = [ShareFact(.others, "folders", sum: Int64(silent.count))].filter { !isTold($0.once!) }
        all += rest
        return all
    }
    /// macOS keeps some folders shut even so. "Empty" would be untrue of them.
    private static func opens(_ path: String) -> Bool {
        let d = open(path, O_RDONLY | O_NONBLOCK | O_NOFOLLOW)
        if d >= 0 { close(d) }
        return d >= 0 || ![EPERM, EACCES].contains(errno)
    }
    private func size(_ path: String) -> Int64 { (try? TreeWalker.measure(URL(filePath: path)).size) ?? 0 }

    // MARK: What Cubeam found

    private func found() -> [ShareFact] {
        Self.sections.compactMap { s in LastLook.load(s, version: version, in: looks).map { l in ShareFact(.found, s, sum: ShareFact.about(l.items.reduce(0) { $0 + $1.size })) } }
    }
}
