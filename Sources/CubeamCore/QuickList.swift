import Foundation

/// What the panel knows of the lists it shows: which section, for which reason, and how much. The things themselves stay in a file of the main program,
/// and the panel hands back only the ticks.
public struct QuickList: Codable, Sendable, Equatable {
    /// The sections of the main window, by their names there and in the order the panel reads them.
    public enum Place: String, Codable, Sendable, CaseIterable {
        case junk, agents, developer, large, apps
        public static func of(_ i: CleanItem) -> Place? {
            switch i.kind {
            case .junk: .junk
            case .worktree, .buildCache, .agent, .pieces: .agents
            case .simulator, .developer, .tool: .developer
            case .largeFile, .copy: .large
            case .application, .trace: .apps
            case .project, .thawed, .launcher: nil
            }
        }
    }
    /// One reason of one section. A tick in the panel is for all of it.
    public struct Part: Codable, Sendable, Equatable, Identifiable {
        public let place: Place, reason: Reason
        /// All of it, and how much of that is ticked.
        public fileprivate(set) var size: Int64 = 0, on: Int64 = 0
        /// Of these the part that goes at once, past the Trash.
        public fileprivate(set) var erased: Int64 = 0, erasedOn: Int64 = 0
        public var id: String { QuickList.key(place, reason) }
    }
    /// What the panel leaves alone, because somebody has to look at it first. One line for each section.
    public struct Rest: Codable, Sendable, Equatable, Identifiable {
        public let place: Place, size: Int64
        /// Where all of it goes by one reason.
        public let reason: Reason?
        /// Where it is a single thing.
        public let name: String?
        public var id: String { place.rawValue }
    }
    public private(set) var parts: [Part] = []
    public private(set) var rest: [Rest] = []

    static func key(_ place: Place, _ reason: Reason) -> String { place.rawValue + "/" + reason.rawValue }
    /// Under which tick a thing goes. nil where the panel does not take it.
    public static func key(_ i: CleanItem) -> String? {
        guard QuickClean.fits(i), let place = Place.of(i) else { return nil }
        return key(place, Reason.of(i) ?? .scratch)
    }

    /// `all`: everything the sections have found. `off`: the safe ones the person has unticked.
    public init(_ all: [CleanItem], off: Set<String> = []) {
        var found: [String: Part] = [:]
        for i in CleanItem.once(all.filter(QuickClean.fits)) {
            guard let place = Place.of(i) else { continue }
            let reason = Reason.of(i) ?? .scratch, key = Self.key(place, reason), isOn = !off.contains(i.id), goes = i.comesBack ? i.size : 0
            var p = found[key] ?? Part(place: place, reason: reason)
            p.size += i.size; p.erased += goes
            if isOn { p.on += i.size; p.erasedOn += goes }
            found[key] = p
        }
        parts = found.values.sorted { a, b in (Self.order(a.place), b.size, a.id) < (Self.order(b.place), a.size, b.id) }
        // Every app would go only by hand, and that is no rubbish.
        rest = Place.allCases.filter { $0 != .apps }.compactMap { place in
            let own = CleanItem.once(all.filter { Place.of($0) == place && $0.verdict != .blocked && !QuickClean.fits($0) }), size = own.reduce(0) { $0 + $1.size }
            guard size > 0 else { return nil }
            let reasons = Set(own.map { Reason.of($0) })
            return Rest(place: place, size: size, reason: reasons.count == 1 ? reasons.first ?? nil : nil, name: own.count == 1 ? own[0].name : nil)
        }
    }
    /// The same list after a clean-up: the panel's own things anew, and beside them what it has left alone.
    public init(_ all: [CleanItem], off: Set<String>, restOf old: QuickList?) {
        self.init(all, off: off)
        rest = old?.rest ?? []
    }
    private static func order(_ p: Place) -> Int { Place.allCases.firstIndex(of: p) ?? 0 }

    // MARK: What the panel says

    public var places: [Place] { Place.allCases.filter { p in parts.contains { $0.place == p } } }
    public func parts(of place: Place) -> [Part] { parts.filter { $0.place == place } }
    /// What was found. Ticks do not change it.
    public var size: Int64 { parts.reduce(0) { $0 + $1.size } }
    public var chosen: Int64 { parts.reduce(0) { $0 + $1.on } }
    public var erased: Int64 { parts.reduce(0) { $0 + $1.erasedOn } }
    public var trashed: Int64 { chosen - erased }

    /// All of it, some of it or none.
    public enum Tick: Sendable { case on, some, off }
    public static func tick(_ all: [Part]) -> Tick {
        let on = all.reduce(0) { $0 + $1.on }
        return on == 0 ? .off : on == all.reduce(0) { $0 + $1.size } ? .on : .some
    }
    /// Ticks or unticks one reason, or the whole section. Says under which keys.
    @discardableResult public mutating func set(_ place: Place, _ reason: Reason? = nil, to isOn: Bool) -> [String] {
        let own = parts.indices.filter { parts[$0].place == place && (reason == nil || parts[$0].reason == reason) }
        for i in own {
            parts[i].on = isOn ? parts[i].size : 0
            parts[i].erasedOn = isOn ? parts[i].erased : 0
        }
        return own.map { parts[$0].id }
    }
}

/// How far the reading is, as the main program tells the panel line by line.
public struct QuickLook: Codable, Sendable, Equatable {
    /// The sections in the order they are read, and what those behind it hold.
    public var places: [QuickList.Place], done: [QuickList.Place] = []
    public var sizes: [String: Int64] = [:]
    /// Surely needless so far.
    public var found: Int64 = 0
    /// The folder it is in.
    public var path = ""
    public var isOver = false
    public init(_ places: [QuickList.Place]) { self.places = places }

    public var now: QuickList.Place? { places.first { !done.contains($0) } }
    /// A section that has been read. The safe ones say what can go, the large files what there is, and the apps nothing.
    public mutating func end(_ place: QuickList.Place, _ items: [CleanItem]) {
        done.append(place)
        let safe = QuickList(items).size
        found += safe
        let size = place == .apps ? 0 : place == .large ? CleanItem.once(items).reduce(0) { $0 + $1.size } : safe
        if size > 0 { sizes[place.rawValue] = size }
    }
}
