import Foundation
import Synchronization

/// One line of the journal: what Cubeam has done on this Mac, or could not do.
/// Its words are the same in every language, so that a journal says the same whoever reads it. Only `Trouble.words` is what the person saw at that moment.
public struct Deed: Codable, Sendable, Equatable {
    public enum Act: String, Codable, Sendable, CaseIterable {
        case trashed, erased, returned, frozen, thawed
        /// A program that was asked to end, and one that was made to.
        case closed, forced
        case updated, crashed
        /// The window did not answer for some seconds, and macOS has found the program too busy.
        case hung, slow
        /// Technical: a list was read, a clean-up is over, an app has left something behind, and the program has begun, ended, or gone without an end.
        case scanned, cleaned, left, started, ended, lost
        /// Something of Cubeam's own that went wrong while nobody had asked for a deed.
        case problem
    }
    /// Whose hand it was: the main window, the panel of the menu bar, or nobody's.
    public enum Part: String, Codable, Sendable, CaseIterable { case window, panel, background }
    /// Which work of Cubeam's own a problem belongs to.
    public enum Area: String, Codable, Sendable, CaseIterable { case login, watch, updater, history, networks, drawing, reading, panel, worktrees }

    public struct Trouble: Codable, Sendable, Equatable {
        /// "noPermission", "FreezeError.tooDeep".
        public let code: String
        /// What was told to the person, in their language. It may hold a name, so it never leaves this Mac.
        public let words: String
        /// What macOS itself has said, the outermost first: "NSCocoaErrorDomain 513".
        public let numbers: [String]
        init(code: String, words: String, numbers: [String]) { self.code = code; self.words = words; self.numbers = numbers }

        /// `heard`: numbers that were turned into words on the way here (`Undertone`).
        public init(_ error: any Error, heard: [String] = []) {
            let own = Self.own(error), said = Self.numbers(error)
            self.init(code: Self.code(own), words: SafetyError.words(error), numbers: heard + said.filter { !heard.contains($0) })
        }
        private static func own(_ e: any Error) -> any Error { SafetyError.isForeign(e) ? SafetyError.of(e) : e }
        private static func code(_ e: any Error) -> String {
            guard Mirror(reflecting: e).displayStyle == .enum else { let n = e as NSError; return "\(n.domain) \(n.code)" }
            // What a case carries may be a path. Its name is not.
            let name = String(describing: e).prefix { $0.isLetter || $0.isNumber }
            return e is SafetyError ? String(name) : "\(type(of: e)).\(name)"
        }
        /// Of an error of macOS and of those it was made from. One of Cubeam's own has a name instead.
        static func numbers(_ error: any Error) -> [String] {
            if case .macOSFailed(let n)? = error as? SafetyError { return ["macOS \(n)"] }
            guard Mirror(reflecting: error).displayStyle != .enum else { return [] }
            var out: [String] = [], next: NSError? = error as NSError
            while let e = next, out.count < 4 {
                out.append("\(e.domain) \(e.code)")
                next = e.userInfo[NSUnderlyingErrorKey] as? NSError
            }
            return out
        }
    }

    public var at: Date
    public let act: Act
    /// Both are filled in by the journal that writes it.
    public internal(set) var part = Part.window, version = ""
    /// The thing, the app, or the version that has come.
    public var name = ""
    /// What sort of thing it was, by the name of `CleanItem.Kind`. "server" for what was stopped in the panel.
    public var kind: String?
    /// The inner name of the app it was, or belonged to.
    public var app: String?
    public var size: Int64?
    /// Where it was, from the home folder on. The first few of many.
    public var places: [String]?
    /// How many places there were in all, when not all of them are named. Of a technical line: how many things it was about.
    public var count: Int?
    public var why: String?
    /// The person has ticked it themselves.
    public var isByHand: Bool?
    public var area: Area?
    /// Technical words that hold nothing of the person: the version before, the way a worktree went, where a crash was.
    public var details: [String]?
    /// There when it did not work.
    public var trouble: Trouble?

    public init(_ act: Act, _ name: String = "", kind: String? = nil, size: Int64? = nil, at: Date = .now) {
        self.at = at; self.act = act; self.name = name; self.kind = kind; self.size = size
    }

    #if DEBUG
    /// For a made-up journal.
    public func told(by part: Part, _ version: String) -> Deed {
        var d = self
        (d.part, d.version) = (part, version)
        return d
    }
    #endif

    public var reason: Reason? { why.flatMap(Reason.init) }
    /// Something the person may want to know about, or we.
    public var isTrouble: Bool { trouble != nil || [.crashed, .problem, .hung].contains(act) }
    /// Says nothing about a thing of the person, only how the work went.
    public var isTechnical: Bool { [.slow, .scanned, .cleaned, .left, .started, .ended, .lost].contains(act) }
}

extension Deed {
    static let mostPlaces = 20

    /// A deed done to something from a list.
    init(_ act: Act, _ item: CleanItem, places: [String], in w: Workspace, why: Removed.Why? = nil) {
        self.init(act, item.fullName, kind: item.kind.word, size: item.size, places: places, in: w)
        switch item.kind {
        case .application(let id): app = id
        // Its row is called after what lies there, and stands under the app it is from.
        case .trace(let t): (app, name, details) = (t.bundleID, item.group.text, [String(String(describing: t.sort).prefix { $0.isLetter })])
        case .tool(let job): details = [String(String(describing: job).prefix { $0.isLetter })]
        default: break
        }
        if let why { self.why = why.reason?.rawValue; isByHand = why.isByHand ? true : nil }
    }
    init(_ act: Act, _ name: String, kind: String, size: Int64, places: [String], in w: Workspace) {
        self.init(act, name, kind: kind, size: size > 0 ? size : nil)
        let home = w.home.path
        self.places = places.isEmpty ? nil : places.prefix(Self.mostPlaces).map { $0 == home || $0.hasPrefix(home + "/") ? "~" + $0.dropFirst(home.count) : $0 }
        if places.count > Self.mostPlaces { count = places.count }
    }
}

extension CleanItem.Kind {
    /// The same in every language and version.
    var word: String {
        switch self {
        case .junk: "junk"
        case .largeFile: "largeFile"
        case .application: "application"
        case .trace: "trace"
        case .worktree: "worktree"
        case .buildCache: "buildCache"
        case .developer: "developer"
        case .simulator: "simulator"
        case .agent: "agent"
        case .pieces: "pieces"
        case .copy: "copy"
        case .tool: "tool"
        case .project: "project"
        case .thawed: "thawed"
        case .launcher: "launcher"
        }
    }
}

/// Hears the numbers of macOS that become words on the way to the person: "macOS did not allow it" is said of several, and which one it was tells what is wrong.
final class Undertone: Sendable {
    @TaskLocal static var now: Undertone?
    private let all = Mutex<[String]>([])
    var numbers: [String] { all.withLock { $0 } }
    func hear(_ error: any Error) {
        let said = Deed.Trouble.numbers(error)
        all.withLock { a in for n in said where !a.contains(n) && a.count < 6 { a.append(n) } }
    }
}
