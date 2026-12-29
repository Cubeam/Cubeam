import CryptoKit
import Foundation

/// When macOS starts it.
public enum Rhythm: Sendable, Equatable {
    /// Every so many seconds.
    case every(Int)
    case daily, weekly, monthly
    /// At several times that have no short name.
    case planned
    /// Runs all the time, and is started again when it ends.
    case always
    /// Once, when the person signs in.
    case login
    /// When a file changes, say.
    case onDemand

    init(_ d: [String: Any]) {
        if d["KeepAlive"] as? Bool ?? (d["KeepAlive"] is [String: Any]) { self = .always; return }
        if let s = (d["StartInterval"] as? NSNumber)?.intValue, s > 0 { self = .every(s); return }
        if let c = d["StartCalendarInterval"], let all = c as? [[String: Any]] ?? (c as? [String: Any]).map({ [$0] }), !all.isEmpty { self = Self.of(all); return }
        self = d["RunAtLoad"] as? Bool == true ? .login : .onDemand
    }
    /// What is not named in the calendar of launchd is any: only a minute means that minute of every hour.
    private static func of(_ all: [[String: Any]]) -> Rhythm {
        let keys = Set(all.flatMap(\.keys)), n = all.count
        func values(_ key: String) -> [Int] { all.compactMap { ($0[key] as? NSNumber)?.intValue }.sorted() }
        /// As far from one another as they would be if they went on for ever.
        func isEven(_ v: [Int], _ whole: Int) -> Bool { v.count == n && whole % n == 0 && zip(v, v.dropFirst()).allSatisfy { $1 - $0 == whole / n } }
        if keys.isEmpty { return .every(60) }
        if keys == ["Minute"] { return isEven(values("Minute"), 60) ? .every(3600 / n) : .planned }
        if n > 1 { return keys.isSubset(of: ["Hour", "Minute"]) && Set(values("Minute")).count <= 1 && isEven(values("Hour"), 24) ? .every(86_400 / n) : .planned }
        return keys.contains("Month") ? .planned : keys.contains("Day") ? .monthly : keys.contains("Weekday") ? .weekly : keys.contains("Hour") ? .daily : .planned
    }
}

/// The launch file that was looked at, so that no other goes in its place.
public struct LaunchProof: Sendable, Equatable, Codable {
    public var label: String
    /// Of what is written in it.
    public var print: String
    /// macOS had it loaded when it was taken away, and takes it in again when it comes back.
    public var wasLoaded = false
    public init(label: String, print: String) { self.label = label; self.print = print }
}

/// One file in ~/Library/LaunchAgents: by it macOS starts something without being asked.
public struct LaunchFile: Sendable, Equatable, Identifiable {
    public var id: String { path }
    public let path: String
    public let label: String
    public let rhythm: Rhythm
    /// The folder it works in, as it is written there.
    public let folder: String?
    /// Where it writes what went wrong.
    public let log: String?
    public let added: Date?
    public let proof: LaunchProof
    let words: LaunchWords
    /// Switched off in the file itself.
    let isOff: Bool
    /// It names the app it belongs to.
    let hasApp: Bool

    static func folder(in w: Workspace) -> URL { w.library.appending(path: "LaunchAgents") }

    static func all(in w: Workspace) -> [LaunchFile] {
        ((try? FileManager.default.contentsOfDirectory(at: folder(in: w), includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.pathExtension == "plist" }.sorted { $0.lastPathComponent < $1.lastPathComponent }.compactMap(LaunchFile.init)
    }

    /// nil for what starts nothing: some programs leave an empty file to keep another from being made.
    init?(_ url: URL) {
        var st = stat()
        guard lstat(url.path, &st) == 0, st.st_mode & S_IFMT == S_IFREG, st.st_size < 1_000_000, let data = try? Data(contentsOf: url),
              let d = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any], let label = d["Label"] as? String, !label.isEmpty else { return nil }
        let given = d["ProgramArguments"] as? [String] ?? []
        guard let first = d["Program"] as? String ?? given.first else { return nil }
        path = url.path
        self.label = label
        words = LaunchWords([first] + given.dropFirst())
        rhythm = Rhythm(d)
        folder = d["WorkingDirectory"] as? String
        log = ["StandardErrorPath", "StandardOutPath"].lazy.compactMap { d[$0] as? String }.first { $0.hasPrefix("/") && !$0.hasPrefix("/dev/") }
        added = Date(timeIntervalSince1970: TimeInterval(st.st_birthtimespec.tv_sec))
        proof = LaunchProof(label: label, print: Self.print(of: data))
        isOff = d["Disabled"] as? Bool ?? false
        hasApp = d["AssociatedBundleIdentifiers"] != nil || d["BundleProgram"] != nil
    }
    static func print(of data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }

    /// "pull.sh", or the end of the label when the command has no name.
    var name: String { words.name ?? label.split(separator: ".").last.map(String.init) ?? label }
    var isOfHomebrew: Bool { label.hasPrefix("homebrew.mxcl.") }
    /// The script, when it can be told where it is.
    var thing: String? {
        guard let t = words.thing else { return nil }
        if t.hasPrefix("/") { return t }
        // launchd stands in that folder when it starts it. A bare program is looked for in other places.
        return words.isInterpreted ? folder.flatMap { $0.hasPrefix("/") ? $0 + "/" + t : nil } : nil
    }

    /// Set up by an app, by macOS or by Cubeam itself: it goes together with that one and is nobody's script.
    var isForeign: Bool {
        if hasApp || label.lowercased().hasPrefix("com.apple.") || OwnID.isOwn(label) { return true }
        guard let t = words.thing else { return false }
        // `open -a Something` opens an app at login.
        if LaunchWords.base(t) == "open" { return true }
        return t.contains(".app/") || t.contains("/Contents/") || ["/Applications/", "/Library/", "/System/"].contains(where: t.hasPrefix)
    }
}
