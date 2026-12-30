import Foundation

/// One thing told about a Mac whose owner has agreed. The other side adds the figures up and keeps nothing but the sums,
/// so nobody can tell there which of them came from one Mac.
public struct ShareFact: Sendable, Hashable, Codable {
    public enum Kind: String, Sendable, CaseIterable {
        /// The Mac: one for each, its model, chip, memory, system, how big its disk is and to which tenth it is full.
        case mac, model, chip, memory, macos, disk, full
        /// The version of Cubeam.
        case cubeam
        /// A public app, its version, a folder of it. And of all the others only how many there are.
        case app, version, folder, others
        /// What Cubeam found, freed and could not do, and which public app it could not take away.
        case found, freed, failed, stuck
    }
    public let kind: Kind, a: String, b: String
    public var count: Int, sum: Int64
    public init(_ kind: Kind, _ a: String = "", _ b: String = "", count: Int = 1, sum: Int64 = 0) { self.kind = kind; self.a = a; self.b = b; self.count = count; self.sum = sum }

    /// A Mac tells this once a month, so that the sums say on how many Macs it is so. nil: it happened, and every time counts.
    public var once: String? {
        switch kind {
        case .freed, .failed, .stuck: nil
        case .app, .version, .others, .found: kind.rawValue + "|" + a
        case .folder: "folder|" + a + "|" + b
        default: kind.rawValue
        }
    }

    // As short as it can be: ["folder","com.docker.docker","~/.docker",1,5200].
    public init(from d: any Decoder) throws {
        var c = try d.unkeyedContainer()
        guard let kind = Kind(rawValue: try c.decode(String.self)) else { throw DecodingError.dataCorruptedError(in: c, debugDescription: "kind") }
        self.init(kind, try c.decode(String.self), try c.decode(String.self), count: try c.decode(Int.self), sum: try c.decode(Int64.self))
    }
    public func encode(to e: any Encoder) throws {
        var c = e.unkeyedContainer()
        try c.encode(kind.rawValue); try c.encode(a); try c.encode(b); try c.encode(count); try c.encode(sum)
    }

    /// Three figures say enough, and all of them could be somebody's mark.
    static func about(_ n: Int64) -> Int64 {
        var n = max(0, n), scale: Int64 = 1
        while n >= 1000 { n = (n + 5) / 10; scale *= 10 }
        return n * scale
    }
}

/// What goes at one time.
struct SharePacket: Codable, Equatable {
    var v = 1
    /// Made up for this packet alone, so that one that arrives twice counts once. The other side forgets it in five weeks.
    var id = SharePacket.mark()
    /// The terms it was gathered under. It keeps them for good, whatever is promised or allowed later.
    let terms: Int
    /// "2026-12". Nothing tells the day.
    let month: String
    let facts: [ShareFact]

    static func mark() -> String { (0..<16).map { _ in String(format: "%02x", UInt8.random(in: 0...255)) }.joined() }
    static func month(_ d: Date) -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .gmt
        let p = c.dateComponents([.year, .month], from: d)
        return String(format: "%04d-%02d", p.year!, p.month!)
    }
}

extension SafetyError {
    /// The same in every language.
    var code: String {
        switch self {
        case .outsideAllowedArea: "outside"
        case .protectedPlace: "protected"
        case .missing: "missing"
        case .notAWorktree: "notWorktree"
        case .changedSinceScan: "changed"
        case .appIsRunning: "running"
        case .notClosed: "notClosed"
        case .noPermission: "permission"
        case .noPassword: "password"
        case .toolFailed: "tool"
        case .inUse: "inUse"
        case .placeTaken: "taken"
        case .lockedPlace: "locked"
        // The table of the server knows no words for these.
        case .noRoom, .readOnly, .noTrash, .macOSFailed, .fileLocked, .halfErased: "other"
        }
    }
}
