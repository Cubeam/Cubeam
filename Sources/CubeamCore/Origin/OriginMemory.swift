import CoreServices
import Foundation

/// The facts as they were read last, kept on this Mac, so that next time only what changed since is read.
public struct OriginMemory: Codable, Sendable {
    public var facts = OriginFacts()
    /// What is read of each thing. After one of an older form all is read anew, and only what it knows of apps that are gone is taken along.
    var form: Int? = Self.form
    static let form = 2
    /// The last change on the disk that is in the facts. macOS counts and keeps them by itself, also while Cubeam is closed.
    public var event: UInt64 = 0, disk = ""
    /// Whether the data of other apps could be looked into. When that changes, everything is read anew.
    var fullAccess = true
    /// What each app looked like, to see whether it was updated.
    public var stamps: [String: String] = [:]
    /// What the packages brought, as long as nothing was installed since.
    var packages = Packages()
    /// Who was seen having things open in a place: now, at an earlier reading, or when they were born.
    public var seenOpen: OriginBirths.Seen = [:]
    /// Names that came up since the code of the apps was last searched for names.
    public var waiting: Set<String> = []
    /// When everything was read from the beginning.
    public var whole = Date.distantPast
    /// What the last reading had to do.
    public var work = Work()
    public struct Work: Codable, Sendable { public var changes = 0, units = 0, apps = 0, names = 0; public var isWhole = true }
    public init() {}
}

/// Asks macOS which folders changed since a moment it numbered. Nothing has to run in between.
enum FileEvents {
    static var now: UInt64 { FSEventsGetCurrentEventId() }
    /// Changes when macOS starts to count anew: then the old number means nothing.
    static func disk(of path: String) -> String {
        var st = stat()
        guard stat(path, &st) == 0, let id = FSEventsCopyUUIDForDevice(st.st_dev) else { return "" }
        return CFUUIDCreateString(nil, id) as String
    }

    private final class Heard: @unchecked Sendable { var folders: Set<String> = [], isBroken = false; let done = DispatchSemaphore(value: 0) }

    /// nil when macOS cannot tell, and everything has to be read again.
    static func folders(under roots: [String], since id: UInt64, wait seconds: Double = 30) -> Set<String>? {
        let heard = Heard()
        var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(heard).toOpaque(), retain: nil, release: nil, copyDescription: nil)
        let hear: FSEventStreamCallback = { _, info, count, paths, flags, _ in
            let heard = Unmanaged<Heard>.fromOpaque(info!).takeUnretainedValue(), list = paths.assumingMemoryBound(to: UnsafePointer<CChar>.self)
            for i in 0..<count {
                let f = Int(flags[i])
                if f & kFSEventStreamEventFlagHistoryDone != 0 { heard.done.signal(); continue }
                if f & (kFSEventStreamEventFlagUserDropped | kFSEventStreamEventFlagKernelDropped | kFSEventStreamEventFlagEventIdsWrapped) != 0 { heard.isBroken = true }
                var path = String(cString: list[i]); while path.count > 1, path.hasSuffix("/") { path.removeLast() }
                heard.folders.insert(path)
            }
        }
        guard let stream = FSEventStreamCreate(nil, hear, &context, roots as CFArray, id, 0, FSEventStreamCreateFlags(kFSEventStreamCreateFlagNoDefer)) else { return nil }
        FSEventStreamSetDispatchQueue(stream, DispatchQueue(label: "origin.events", qos: .utility))
        guard FSEventStreamStart(stream) else { FSEventStreamInvalidate(stream); FSEventStreamRelease(stream); return nil }
        let isDone = heard.done.wait(timeout: .now() + seconds) == .success
        FSEventStreamStop(stream); FSEventStreamInvalidate(stream); FSEventStreamRelease(stream)
        return isDone && !heard.isBroken ? heard.folders : nil
    }
}

/// Folders in which something changed, and all folders above them.
struct Touched: Sendable {
    private let above: Set<String>, sorted: [String]
    init(_ folders: Set<String>) {
        var all: Set<String> = []; all.reserveCapacity(folders.count * 2)
        for f in folders {
            var s = f[...]
            while s.utf8.count > 1, all.insert(String(s)).inserted, let cut = s.utf8.lastIndex(of: 47) { s = s[..<cut] }
        }
        above = all; sorted = folders.sorted()
    }
    /// Nothing in it changed, and it is the same thing: a file by itself has no folder of its own that would tell.
    func spares(_ u: OriginFacts.Unit) -> Bool {
        var st = stat()
        return !above.contains(u.path) && lstat(u.path, &st) == 0 && u.changed == Date(timeIntervalSince1970: Double(st.st_mtimespec.tv_sec)) && u.born == Date(timeIntervalSince1970: Double(st.st_birthtimespec.tv_sec))
    }
    func folders(in path: String) -> [String] {
        var low = 0, high = sorted.count
        while low < high { let mid = (low + high) / 2; if sorted[mid] < path { low = mid + 1 } else { high = mid } }
        var out: [String] = []
        while low < sorted.count, sorted[low].hasPrefix(path), out.count < 400 { if sorted[low] == path || sorted[low].hasPrefix(path + "/") { out.append(sorted[low]) }; low += 1 }
        return out
    }
}

/// A person's own data inside a program's folder: databases, disks of virtual machines, and what they made by hand. Only names and birthdays are looked at.
enum Treasure {
    private static let names = ["ibdata1": "MySQL", "mysql.ibd": "MySQL", "PG_VERSION": "PostgreSQL", "WiredTiger": "MongoDB", "dump.rdb": "Redis", "appendonly.aof": "Redis", "diffdisk": "disk", "datadisk": "disk", "Docker.raw": "disk"]
    private static let endings: Set<String> = ["vmdk", "vdi", "qcow2", "vhd", "vhdx", "hdd", "pvm", "utm", "vmwarevm", "sparsebundle", "sparseimage", "photoslibrary", "keychain-db", "kdbx", "raw"]

    static func isDatabase(_ names: Set<String>) -> Bool { !names.isDisjoint(with: self.names.keys) }
    static func isDisk(_ name: String, _ st: stat) -> Bool { endings.contains((name as NSString).pathExtension.lowercased()) && st.st_size > 64 << 20 }

    static func find(in root: String, levels: Int = 7, isTop: Bool = true) -> [String: String] {
        var found: [String: String] = [:], queue = [(path: root, level: 0)], next = 0, seen = 0
        while next < queue.count, seen < 30_000, found.count < 100 {
            let (path, level) = queue[next]; next += 1
            guard let folder = opendir(path) else { continue }
            defer { closedir(folder) }
            var inside: [(name: String, isFolder: Bool)] = [], isTaken = false
            while let e = readdir(folder) {
                let name = withUnsafePointer(to: &e.pointee.d_name) { $0.withMemoryRebound(to: CChar.self, capacity: Int(e.pointee.d_namlen) + 1) { String(cString: $0) } }
                if name != ".", name != ".." { inside.append((name, e.pointee.d_type == DT_DIR)) }
            }
            seen += inside.count
            func note(_ x: String, _ kind: String) { found[x == root ? "." : String(x.dropFirst(root.count + 1))] = kind }
            for (name, isFolder) in inside {
                if let kind = names[name] { note(path, kind); isTaken = true }
                else if let dot = name.lastIndex(of: "."), endings.contains(name[name.index(after: dot)...].lowercased()) {
                    var st = stat()
                    if isFolder || lstat(path + "/" + name, &st) == 0 && st.st_size > 64 << 20 { note(path + "/" + name, "disk") }
                }
            }
            if !isTaken, HandMade.isIn(path, inside, isTop: isTop && path == root) { note(path, "work"); isTaken = true }
            // What lies deeper in it stays along with it.
            if !isTaken, level < levels { for (name, isFolder) in inside where isFolder && !HandMade.passedOver.contains(name) && !name.hasSuffix(".app") && !name.hasSuffix(".framework") { queue.append((path + "/" + name, level + 1)) } }
        }
        return found
    }
}

/// What the person made with a program and the program keeps in its own folder: the projects of a film editor, say.
/// Whose folder it is says nothing about that. Told by the names, which a person typed, and by the days: what comes with a program comes in one go.
enum HandMade {
    /// Written by programs only, or thousands of files that came with one.
    static let passedOver: Set<String> = ["node_modules", ".git", "Cache", "Code Cache", "GPUCache", "CachedData", "Caches", "blob_storage", "IndexedDB", "Service Worker", "Frameworks", "Contents", "Crashpad"]
    /// Folders in which programs keep what people make.
    private static let homes: Set<String> = ["projects", "documents", "notes", "recordings", "saves", "savegames", "saved games", "worlds", "drafts", "exports", "scenes", "snippets", "macros", "playlists", "compositions", "sketches", "designs", "boards", "notebooks", "characters", "screenshots", "songs", "scores"]
    /// Names a program gives by itself.
    private static let givenNames: Set<String> = ["untitled", "безымянный", "без названия", "default", "guest", "new project", "nomsiz", "sample", "example", "examples", "demo", "test", "tmp", "temp", "readme"]
    private static let technical: Set<String> = ["log", "tmp", "lock", "old", "bak", "plist", "cache", "idx", "db-wal", "db-shm", "ldb", "dylib", "gz", "dmp", "ips", "part", "download"]

    /// `isTop`: a maker's folder, in which each of its programs has one of its own.
    static func isIn(_ folder: String, _ inside: [(name: String, isFolder: Bool)], isTop: Bool = false) -> Bool {
        let isHome = homes.contains((folder as NSString).lastPathComponent.lowercased())
        var kinds: [String: [(name: String, born: Double)]] = [:], st = stat()
        for (name, isFolder) in inside {
            let stem = stem(name), ending = (name as NSString).pathExtension.lowercased()
            if isFolder ? isTop : ending.isEmpty || technical.contains(ending) { continue }
            if givenNames.contains(stem.lowercased()) || isMachines(name, stem) || !isHome && !isTyped(stem) { continue }
            guard lstat(folder + "/" + name, &st) == 0 else { continue }
            kinds[isFolder ? "/" : ending, default: []].append((name, Double(st.st_birthtimespec.tv_sec)))
        }
        guard !kinds.isEmpty, lstat(folder, &st) == 0 else { return false }
        let made = Double(st.st_birthtimespec.tv_sec)
        // A text, its picture and its table are one work, whatever their endings.
        let files = kinds.filter { $0.key != "/" }.values.joined()
        if files.count(where: { isTyped(stem($0.name)) }) >= 2, Set(files.map { Int($0.born / 86_400) }).count >= 2 { return true }
        // What came together with its folder came with the program.
        if isHome, kinds.values.joined().contains(where: { $0.born - made > 120 }) { return true }
        return kinds.contains { kind, all in
            // Programs too make folders with names of two words, so of those more is asked.
            let least = kind == "/" ? 3 : 2
            guard all.count >= least, Set(all.map { Int($0.born / 86_400) }).count >= least else { return false }
            return kind != "/" || areAlike(all.map { folder + "/" + $0.name })
        }
    }
    /// Folders of one kind have something of the same name in them. Those of a database of the program look alike too.
    private static func areAlike(_ folders: [String]) -> Bool {
        var count: [String: Int] = [:]
        for f in folders {
            guard let all = try? FileManager.default.contentsOfDirectory(atPath: f), !(all.contains("CURRENT") && all.contains("LOCK")) else { continue }
            for n in all where n != ".DS_Store" { count[n, default: 0] += 1 }
        }
        return (count.values.max() ?? 0) >= max(3, (folders.count + 1) / 2)
    }
    private static func stem(_ name: String) -> String {
        var p = name.split(separator: ".", omittingEmptySubsequences: false)
        while p.count > 1, (1...8).contains(p.last!.count), p.last!.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }) { p.removeLast() }
        return p.joined(separator: ".").trimmingCharacters(in: .whitespaces)
    }
    static func isMachines(_ name: String) -> Bool { isMachines(name, stem(name)) }
    private static func isMachines(_ name: String, _ stem: String) -> Bool {
        if name.hasPrefix(".") || ["com.", "org.", "io.", "net."].contains(where: name.hasPrefix) || stem.count > 90 { return true }
        // A whole sentence is a person's, even with the long number of a contract in it.
        if stem.split(separator: " ").count(where: { $0.count > 2 && $0.allSatisfy { $0.isLetter || "'\u{2BB}\u{2BC}\u{2019}`-".contains($0) } }) >= 3 { return false }
        var letters = 0, hasWord = false, digits = 0, hex = 0
        for c in stem {
            letters = c.isLetter ? letters + 1 : 0; if letters >= 2 { hasWord = true }
            digits = c.isASCII && c.isNumber ? digits + 1 : 0; hex = c.isHexDigit && c.isASCII ? hex + 1 : 0
            if digits >= 6 || hex >= 8 { return true }
        }
        return !hasWord
    }
    /// Two words with a space between, or letters no programmer names a file with.
    /// Somebody typed this name.
    static func isNamed(_ name: String) -> Bool { let s = stem(name); return !isMachines(name, s) && isTyped(s) }
    private static func isTyped(_ stem: String) -> Bool {
        if stem.contains(where: { !$0.isASCII }) { return true }
        var before: Character = " ", isSpace = false
        for c in stem { if isSpace, c != " ", before.isLetter || before.isNumber { return true }; if c == " " { isSpace = true } else { isSpace = false; before = c } }
        return false
    }
}
