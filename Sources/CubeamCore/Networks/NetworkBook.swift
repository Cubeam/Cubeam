import CryptoKit
import Foundation

/// What tells one network from another without asking the person for anything.
/// macOS gives the name of a Wi-Fi only to those who may know where the Mac is, and that is not worth asking for.
struct NetworkMarks: Codable, Sendable, Hashable {
    var isCable = false
    /// The hardware address of the box this Mac reaches the internet through.
    var router: String?
    /// The number macOS gives to a Wi-Fi it knows. It goes with the name of the Wi-Fi.
    var profile: String?
    /// The serial number of whatever is on the USB cable.
    var serial: String?
    /// What that calls itself: "iPhone".
    var device: String?
    /// The internet of an iPhone or an iPad, over the air or a cable.
    var isApple = false

    /// These marks say where a Mac has been, so they are kept in a form that can only be compared.
    func sealed(with salt: String) -> NetworkMarks {
        func seal(_ s: String?) -> String? { s.map { SHA256.hash(data: Data((salt + $0).utf8)).prefix(8).map { String(format: "%02x", $0) }.joined() } }
        var out = self
        out.router = seal(router); out.profile = seal(profile); out.serial = seal(serial)
        return out
    }
}

/// How much passed through each network and how long the Mac was on it, day by day and for good.
///
/// Every different set of marks is written down apart, as a trace, and which traces are one network is worked out anew each time.
/// So when a better rule is found, nothing counted before is lost.
public struct NetworkBook: Codable, Sendable, Equatable {
    public struct Use: Codable, Sendable, Equatable {
        /// Bytes.
        public var down: Int64 = 0, up: Int64 = 0
        /// While the Mac was awake and this was its way to the internet.
        public var seconds = 0.0
        public var bytes: Int64 { down + up }
        public init(down: Int64 = 0, up: Int64 = 0, seconds: Double = 0) { self.down = down; self.up = up; self.seconds = seconds }
        static func += (a: inout Use, b: Use) { a.down += b.down; a.up += b.up; a.seconds += b.seconds }
    }
    struct Trace: Codable, Sendable, Equatable {
        var id: Int
        var marks: NetworkMarks
        /// macOS calls it a connection that somebody pays for by the gigabyte: the internet of a phone.
        var isHotspot = false
        /// Joins are numbered; this is the last one here.
        var joined = 0
        /// The Mac came back here after it had been on another router with the same Wi-Fi name, so this router keeps its address.
        var isSteady = false
        /// Given by the person.
        var name: String?
        var isPhone: Bool { marks.isApple || isHotspot }
    }
    /// Somebody who sent or received something.
    public struct User: Codable, Sendable, Hashable {
        /// The app's bundle, for its picture; empty when it is not an app.
        public var name: String, bundle: String
        public var tool: String?
        /// Belongs to macOS. All of those count as one.
        public var isSystem: Bool
        public init(name: String, bundle: String = "", tool: String? = nil, isSystem: Bool = false) { self.name = name; self.bundle = bundle; self.tool = tool; self.isSystem = isSystem }
        public static let macOS = User(name: "macOS", isSystem: true)
    }
    struct Day: Codable, Sendable, Equatable {
        var day: Int
        var uses: [Int: Use]
        /// Bytes by trace and by the number of the user. Counted since the version after 0.18.
        var users: [Int: [Int: Int64]]?
    }
    /// From joining a network until leaving it.
    struct Stay: Codable, Sendable, Equatable {
        var trace: Int
        var began: Date
        var use = Use()
        var users: [Int: Int64]?
    }

    private(set) var salt = UUID().uuidString
    private(set) var traces: [Trace] = []
    /// Oldest first.
    private(set) var days: [Day] = []
    /// Everybody who was ever seen, by number.
    private var users: [User]?
    var stay: Stay?
    /// The Mac is on that network at this moment.
    var isOn = false
    public init() {}
}

// MARK: Asking

/// A network the Mac has been on.
public struct KnownNetwork: Sendable, Equatable, Identifiable {
    /// `hotspot` is a phone that is not known to be an iPhone.
    public enum Kind: Sendable, Equatable { case cable, wifi, iPhone, hotspot }
    public var id: Int
    public var kind: Kind
    /// Given by the person; nil until then. macOS does not tell Cubeam the real one.
    public var name: String?
    /// What a phone on the cable calls itself.
    public var device: String?
}

extension NetworkBook {
    /// Whoever is one and the same network, in the order they were met.
    private var families: [[Trace]] {
        var out: [[Trace]] = []
        for t in traces {
            var hits = out.indices.filter { out[$0].contains { Self.isSurelySame($0, t) } }
            if hits.isEmpty, let i = out.lastIndex(where: { $0.allSatisfy { !Self.isAnother($0, t) } && $0.contains { Self.isLikelySame($0, t) } }) { hits = [i] }
            guard let first = hits.first else { out.append([t]); continue }
            for i in hits.dropFirst().reversed() { out[first] += out.remove(at: i) }
            out[first].append(t)
        }
        return out
    }
    private static func isSurelySame(_ a: Trace, _ b: Trace) -> Bool {
        let phones = a.isPhone && b.isPhone
        // Wi-Fi and cable of one router are two ways to the internet, and the person wants to see them apart. A phone is one phone either way.
        guard phones || (a.isPhone == b.isPhone && a.marks.isCable == b.marks.isCable) else { return false }
        func same(_ mark: KeyPath<NetworkMarks, String?>) -> Bool { a.marks[keyPath: mark] != nil && a.marks[keyPath: mark] == b.marks[keyPath: mark] }
        // One Wi-Fi may have many routers, as in an office. Two phones may both be called "iPhone".
        return same(\.router) || (phones ? same(\.serial) : same(\.profile))
    }
    /// Nobody has seen yet whether a phone keeps its address from one time to the next. Until it does, phones of one name count as one.
    private static func isLikelySame(_ a: Trace, _ b: Trace) -> Bool { a.isPhone && b.isPhone && a.marks.profile != nil && a.marks.profile == b.marks.profile }
    private static func isAnother(_ a: Trace, _ b: Trace) -> Bool {
        a.marks.router != nil && b.marks.router != nil && a.marks.router != b.marks.router && (a.isSteady || b.isSteady)
    }

    private static func network(_ family: [Trace]) -> KnownNetwork {
        let kind: KnownNetwork.Kind = family.contains { $0.marks.isApple } ? .iPhone : family.contains(where: \.isHotspot) ? .hotspot : family[0].marks.isCable ? .cable : .wifi
        return KnownNetwork(id: family.map(\.id).min() ?? 0, kind: kind, name: family.compactMap(\.name).last,
                       device: kind == .iPhone || kind == .hotspot ? family.compactMap(\.marks.device).last : nil)
    }
    private func members(_ id: KnownNetwork.ID?) -> Set<Int>? { id.map { id in Set(families.first { $0.contains { $0.id == id } }?.map(\.id) ?? []) } }

    /// Every network the Mac has been on, in the order they were met.
    public var networks: [KnownNetwork] { families.map(Self.network) }

    /// The first day anything was written down. Before it nothing is known, which is not the same as nothing used.
    public var began: Int? { days.first?.day }

    /// The network the Mac is on, since when, and how much has passed since. Sleep and short breaks do not end a stay.
    public var now: (network: KnownNetwork, began: Date, use: Use)? {
        guard isOn, let stay, let family = families.first(where: { $0.contains { $0.id == stay.trace } }) else { return nil }
        return (Self.network(family), stay.began, stay.use)
    }

    /// Of one network, or of all together. Days as `DiskHistory.day` counts them.
    public func use(of id: KnownNetwork.ID? = nil, in range: ClosedRange<Int>) -> Use {
        var out = Use()
        for d in daily(of: id, in: range) { out += d.use }
        return out
    }
    /// Only the days that had something, oldest first.
    public func daily(of id: KnownNetwork.ID? = nil, in range: ClosedRange<Int>) -> [(day: Int, use: Use)] {
        let mine = members(id)
        return days.filter { range.contains($0.day) }.compactMap { d in
            var sum = Use(), has = false
            for (trace, use) in d.uses where mine?.contains(trace) ?? true { sum += use; has = true }
            return has ? (d.day, sum) : nil
        }
    }
    /// Who used one network most in these days, or all of them, the largest first.
    public func users(of id: KnownNetwork.ID? = nil, in range: ClosedRange<Int>) -> [(user: User, bytes: Int64)] {
        let mine = members(id)
        var sums: [Int: Int64] = [:]
        for d in days where range.contains(d.day) { for (trace, all) in d.users ?? [:] where mine?.contains(trace) ?? true { sums.merge(all, uniquingKeysWith: +) } }
        return named(sums)
    }
    /// The same since the Mac joined the network it is on.
    public var usersNow: [(user: User, bytes: Int64)] { isOn ? named(stay?.users ?? [:]) : [] }
    private func named(_ sums: [Int: Int64]) -> [(user: User, bytes: Int64)] {
        guard let users else { return [] }
        return sums.compactMap { i, n in users.indices.contains(i) ? (users[i], n) : nil }.sorted { ($0.bytes, $1.user.name) > ($1.bytes, $0.user.name) }
    }
    /// Who had how much in these days, the largest first.
    public func shares(in range: ClosedRange<Int>) -> [(network: KnownNetwork, use: Use)] {
        var sums: [Int: Use] = [:]
        for d in days where range.contains(d.day) { for (trace, use) in d.uses { sums[trace, default: Use()] += use } }
        return families.compactMap { family in
            let own = family.compactMap { sums[$0.id] }
            guard !own.isEmpty else { return nil }
            return (Self.network(family), own.reduce(into: Use()) { $0 += $1 })
        }.sorted { ($0.use.bytes, $1.network.id) > ($1.use.bytes, $0.network.id) }
    }
    /// The days of the month or the year around a date, or that day alone.
    public static func days(of part: Calendar.Component, around date: Date = .now, _ calendar: Calendar = .current) -> ClosedRange<Int> {
        guard let span = calendar.dateInterval(of: part, for: date) else { return DiskHistory.day(date, calendar)...DiskHistory.day(date, calendar) }
        return DiskHistory.day(span.start, calendar)...DiskHistory.day(span.end.addingTimeInterval(-1), calendar)
    }
}

// MARK: Writing

extension NetworkBook {
    /// An empty name takes it back.
    public mutating func rename(_ id: KnownNetwork.ID, to name: String?) {
        let mine = members(id) ?? [], word = name?.trimmingCharacters(in: .whitespacesAndNewlines)
        for i in traces.indices where mine.contains(traces[i].id) { traces[i].name = word?.isEmpty == false ? word : nil }
    }

    /// The Mac has joined the network with these marks.
    mutating func join(_ marks: NetworkMarks) -> Int {
        let next = (traces.map(\.joined).max() ?? 0) + 1
        guard let i = traces.firstIndex(where: { $0.marks == marks }) else {
            let id = (traces.map(\.id).max() ?? 0) + 1
            traces.append(Trace(id: id, marks: marks, joined: next))
            return id
        }
        if marks.router != nil, marks.profile != nil, traces.contains(where: { $0.marks.profile == marks.profile && $0.marks.router != nil && $0.marks.router != marks.router && $0.joined > traces[i].joined }) {
            traces[i].isSteady = true
        }
        traces[i].joined = next
        return traces[i].id
    }
    mutating func markHotspot(_ trace: Int) {
        if let i = traces.firstIndex(where: { $0.id == trace }), !traces[i].isHotspot { traces[i].isHotspot = true }
    }
    func isOneNetwork(_ a: Int, _ b: Int) -> Bool { a == b || members(a)?.contains(b) == true }

    mutating func add(_ use: Use, to trace: Int, on day: Int) {
        guard use != Use() else { return }
        // The last day is nearly always the one.
        let i = days.lastIndex { $0.day <= day }
        if let i, days[i].day == day { days[i].uses[trace, default: Use()] += use; return }
        days.insert(Day(day: day, uses: [trace: use]), at: i.map { $0 + 1 } ?? 0)
    }

    /// Who it was, on the network the Mac is on.
    mutating func add(_ all: [(user: User, bytes: Int64)], on day: Int) {
        guard isOn, let trace = stay?.trace, let d = days.lastIndex(where: { $0.day == day }) else { return }
        for (user, bytes) in all where bytes > 0 {
            let i = users?.firstIndex(of: user) ?? { users = (users ?? []) + [user]; return users!.count - 1 }()
            days[d].users = days[d].users ?? [:]
            days[d].users![trace, default: [:]][i, default: 0] += bytes
            stay!.users = stay!.users ?? [:]
            stay!.users![i, default: 0] += bytes
        }
    }
}
