import Foundation

/// Everything read off the disk about who made what, before anybody draws a conclusion from it.
/// Reading and judging are apart so that a judgement can be repeated on the same facts, here or for another Mac.
public struct OriginFacts: Codable, Sendable {
    public var home = "", system = "", at = Date.now
    public var programs: [Program] = []
    public var units: [Unit] = []
    /// Names of the parts of macOS itself, and the tools the person runs in the terminal with the places they really lie in.
    public var ofSystem: Set<String> = [], tools: [String: String] = [:]
    /// Names in the terminal that lead to a program that is gone, with the place they led to.
    public var lostTools: [String: String] = [:]
    /// Inner names of apps that macOS knows of outside the folders for apps, with their places.
    public var elsewhere: [String: String] = [:]
    /// Apps some folder names as its own that are not at their place any more, but somewhere else.
    public var moved: Set<String> = []
    /// Places the person's own settings for the terminal speak of, from the home folder on.
    public var shell: [String] = []
    /// Databases and disks of virtual machines, by the unit they lie in: a person's own data, whoever wrote it.
    public var treasure: [String: [String: String]] = [:]
    /// Programs that were here at an earlier reading and are not in the folders for apps any more, as they were while they were here.
    public var departed: [Departed]?

    public struct Departed: Codable, Sendable {
        public var program: Program
        /// The first reading that did not find it.
        public var since: Date
    }
    /// What an app was made of, and which places its code spoke of, can be read only while it is here: so it is kept for the day it goes. It never leaves this Mac.
    public mutating func remember(_ old: OriginFacts?) {
        guard let old, old.home == home else { return }
        let here = Set(programs.map(\.id)); var seen: Set<String> = [], st = stat(), all = old.departed ?? []
        // The folder it lay in changed when it went, or later.
        for p in old.programs { if let path = p.path { all.append(Departed(program: p, since: min(at, stat((path as NSString).deletingLastPathComponent, &st) == 0 ? Date(timeIntervalSince1970: Double(st.st_mtimespec.tv_sec)) : at))) } }
        departed = Array(all.filter { !here.contains($0.program.id) && seen.insert($0.program.id).inserted }.suffix(400))
    }

    /// Something that writes files: an app that is here, or one that is only known by its traces.
    public struct Program: Codable, Sendable {
        /// The inner name in small letters.
        public var id: String
        public var name: String
        /// nil when it is not on this Mac any more.
        public var path: String?
        public var team: String?
        /// Its own inner name and those of all its parts.
        public var ids: Set<String> = []
        /// Containers it shares, as its signature says.
        public var groups: Set<String> = []
        /// Places it names itself, from the home folder on: by the rules of the kit it is built with, or in its signature.
        public var declared: Set<String> = []
        public var names: Set<String> = []
        /// Places its code speaks of, among those that are there.
        public var spoken: Set<String> = []
        /// Names of units that stand in its code as a word of their own.
        public var words: Set<String> = []
        /// Names of the processes it runs as.
        public var runs: Set<String> = []
        public var used: [Date] = []
        public var added: Date?
        public var isSandboxed = false
        /// Packages that put it here.
        public var packages: Set<String> = []
        /// What it is for, as its maker says.
        public var kind: String?
    }

    /// One file or folder that belongs to somebody as a whole, unless its parts say otherwise.
    public struct Unit: Codable, Sendable {
        public var path: String
        public var isFolder = false
        public var born: Date?, changed: Date?
        /// How many files were looked at, and the marks macOS left on them.
        public var looked = 0
        public var marks: [String: Int] = [:]
        public var agents: [String: Int] = [:]
        /// Days on which something in it was changed, counted from 1970.
        public var days: Set<Int> = []
        /// Minutes, counted from 1970, in which something in it came to be or was changed: when its owner was at work.
        public var births: Set<Int> = [], changes: Set<Int> = []
        /// Apps its small files name by a place where nothing is any more.
        public var gone: Set<String> = []
        /// Apps from whose inside it ran, as its own logs and compiled code say, with the hours in which they said so.
        public var runsFrom: [String: [Date]] = [:]
        /// Who signed the programs that lie in it: "team" and "team/inner name".
        public var signers: Set<String> = []
        /// Apps named by their place, and inner names, inside its small files.
        public var speaksOf: Set<String> = []
        /// Places in the home folder its small files lead to, from the home folder on.
        public var pointsAt: Set<String> = []
        /// Programs that have something in it open now.
        public var openBy: Set<String> = []
        /// Packages that put it here, and who may command the helper that it is.
        public var packages: Set<String> = [], masters: Set<String> = []
        /// What a link or a launch entry leads to.
        public var leadsTo: Set<String> = []
        /// The app that opened this profile of Firefox last, as the profile itself says.
        public var lastBy: String?
        /// Those of them that are not there any more.
        public var lost: Set<String> = []
        public var parts: [Unit] = []

        public var name: String { (path as NSString).lastPathComponent }
    }
}
