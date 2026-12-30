import Foundation
import UniformTypeIdentifiers

/// The journal as it is sent, when the person sends it with their words: plain lines, the same that they can read beforehand.
/// It tells what was done and what went wrong. Names of files, folders, projects, people and unknown apps do not go: each becomes a number, the same number wherever it stands in this one text.
public struct JournalText: Sendable, Equatable {
    /// Only the last days, for older ones say little about what is wrong now.
    public static let days = 30
    /// So much the server takes, in bytes.
    public static let most = 100_000

    public let text: String
    /// How many deeds are in it.
    public let count: Int

    /// `state`: what Mac this is and what Cubeam may do on it now (`Journal.state`). It is the first line, for the fault may lie there.
    public init(_ deeds: [Deed], version: String = "", state: [String] = [], now: Date = .now) {
        let since = now.addingTimeInterval(-Double(Self.days) * 86_400), all = deeds.filter { $0.at >= since }
        var veil = Veil(), lines: [String?] = all.map { Self.line($0, &veil) }
        let head = state.isEmpty ? [] : ["\(Self.time(now)) now \(PublicApps.version(version) ?? "?") [\(state.compactMap(Self.plain).joined(separator: ", "))]"]
        // The newest say most, and a technical line less than one about a thing or a fault. Numbers stay as they were given.
        var size = head.reduce(0) { $0 + $1.utf8.count + 1 } + lines.reduce(0) { $0 + ($1?.utf8.count ?? 0) + 1 }
        for i in all.indices.filter({ all[$0].isTechnical }) + all.indices.filter({ !all[$0].isTechnical }) where size > Self.most {
            size -= (lines[i]?.utf8.count ?? 0) + 1
            lines[i] = nil
        }
        let left = lines.compactMap(\.self)
        text = left.isEmpty ? "" : (head + left).joined(separator: "\n")
        count = left.count
    }

    static func line(_ d: Deed, _ veil: inout Veil) -> String {
        var out = [time(d.at), d.act.rawValue]
        if d.trouble != nil, d.act != .problem { out[1] += "-failed" }
        out.append(d.part.rawValue)
        out.append(PublicApps.version(d.version) ?? "?")
        if let a = d.area { out.append(a.rawValue) }
        if let k = d.kind { out.append(k) }
        if !d.name.isEmpty { out.append("\"\(name(d, &veil))\"") }
        if let id = d.app { out.append("app=\(PublicApps.known.app(id) == nil ? veil.hide(id) : id)") }
        if d.isTechnical, let n = d.count { out.append("x\(n)") }
        if let s = d.size { out.append(size(s)) }
        if let w = d.reason { out.append("why=\(w.rawValue)") }
        if d.isByHand == true { out.append("byHand") }
        if let t = d.trouble {
            out.append("error=\(plain(t.code) ?? "?")")
            let said = t.numbers.compactMap(plain)
            if !said.isEmpty { out.append("(\(said.joined(separator: " < ")))") }
        }
        if let more = d.details?.compactMap(plain), !more.isEmpty { out.append("[\(more.joined(separator: ", "))]") }
        if let p = d.places, !p.isEmpty { out.append("at " + p.map { veil.path($0) }.joined(separator: " | ") + (d.isTechnical ? "" : d.count.map { " of \($0)" } ?? "")) }
        return out.joined(separator: " ")
    }
    /// Only an app that anybody can get is named, and only where the row was about an app: a project may be called like one of them, and so may a person.
    private static func name(_ d: Deed, _ veil: inout Veil) -> String {
        switch d.act {
        case .crashed, .slow: return plain(d.name) ?? "?"
        case .updated: return PublicApps.version(d.name) ?? "?"
        case .closed, .forced: if d.kind != nil { break }
            return Veil.known(d.name) ?? veil.hide(d.name)
        default: break
        }
        if let id = d.app { return PublicApps.known.app(id)?.names.contains(d.name) == true ? d.name : veil.hide(d.name) }
        return ["junk", "developer"].contains(d.kind) ? Veil.known(d.name) ?? veil.hideFile(d.name) : veil.hideFile(d.name)
    }
    private static func time(_ d: Date) -> String { d.formatted(.iso8601) }
    private static func size(_ b: Int64) -> String { b >= 1_000_000_000 ? "\(b / 100_000_000 * 100)MB" : b >= 1_000_000 ? "\(b / 1_000_000)MB" : "\(max(1, b / 1000))KB" }
    /// A word of a program: Latin letters, numbers and a few signs. Anything else could be a name.
    static func plain(_ s: String) -> String? { !s.isEmpty && s.utf8.count <= 120 && s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || " .,:_-+<=>'".contains($0)) } ? s : nil }
}

/// Takes the names out of a text. What stays is known beforehand: folders of macOS and of tools, and apps that anybody can get. Everything else is hidden, and hidden rather too much.
struct Veil {
    private var numbers: [String: Int] = [:]

    /// Hidden, but the same thing can be followed from one line to the next.
    mutating func hide(_ s: String) -> String {
        let key = s.lowercased(), n = numbers[key] ?? numbers.count + 1
        numbers[key] = n
        return "‹\(n)›"
    }
    /// The name of a file keeps its ending when that is a common one: a film that does not go is another matter than an archive.
    mutating func hideFile(_ s: String) -> String {
        let ns = s as NSString, end = ns.pathExtension.lowercased()
        guard !end.isEmpty, end.utf8.count <= 12, end.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }), let type = UTType(filenameExtension: end), !type.isDynamic else { return hide(s) }
        return hide(ns.deletingPathExtension) + "." + end
    }

    mutating func path(_ path: String) -> String {
        let parts = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        // Documents and the desktop are the person's own, and there a folder called after an app is a name like any other.
        let isPrograms = parts.count > 1 && (parts[0] == "~" ? parts[1] == "Library" || parts[1] == "Applications" || parts[1].hasPrefix(".") : parts[0].isEmpty && ["Applications", "Library", "private"].contains(parts[1]))
        return parts.enumerated().map { i, p in
            if p.isEmpty || i == 0 && p == "~" || Self.folders.contains(p) { return p }
            guard isPrograms else { return hideFile(p) }
            if Self.words.contains(p.lowercased()) { return p }
            // Deep inside an app may lie the profile of somebody who is called like another one.
            return (i <= 4 || p.contains(".") ? Self.known(p) : nil) ?? hideFile(p)
        }.joined(separator: "/")
    }

    /// The name or the inner name of an app anybody can get, alone or with words every app uses beside it. nil for all others.
    static func known(_ s: String) -> String? {
        var bare = s
        for end in [".app", ".plist", ".savedState", ".binarycookies"] where s.hasSuffix(end) { bare = String(s.dropLast(end.count)) }
        if PublicApps.known.app(bare) != nil || apps.contains(bare.lowercased()) { return s }
        // "com.google.Chrome.helper": the longest beginning that is an app.
        var id = bare.split(separator: ".").map(String.init)
        while id.count > 2 {
            id.removeLast()
            if let app = PublicApps.known.app(id.joined(separator: ".")) { return PublicApps.word(s, of: app) }
        }
        return nil
    }
    private static let apps = PublicApps.known.names
    private static let words = Set(PublicApps.words.split(separator: " ").map(String.init))
    /// Made by macOS or by a tool under the same name on every Mac.
    private static let folders: Set<String> = [
        "Library", "Applications", "Desktop", "Documents", "Downloads", "Movies", "Music", "Pictures", "Public", ".Trash", "Volumes", "Users", "private", "tmp", "var", "folders",
        "Application Support", "Application Scripts", "Caches", "Containers", "Group Containers", "HTTPStorages", "WebKit", "Preferences", "ByHost", "Saved Application State", "Logs", "Cookies", "LaunchAgents", "LaunchDaemons",
        "PrivilegedHelperTools", "Mobile Documents", "CloudStorage", "DiagnosticReports", "CrashReporter", "MobileSync", "Extensions", "Internet Plug-Ins", "QuickLook", "Services", "Receipts", "Audio", "Plug-Ins", "Fonts",
        "Data", "Cache", "Code Cache", "GPUCache", "CachedData", "CachedExtensionVSIXs", "Service Worker", "CacheStorage", "ShipIt", "Default", "blob_storage", "Crashpad",
        "Developer", "Xcode", "DerivedData", "Archives", "iOS DeviceSupport", "watchOS DeviceSupport", "CoreSimulator", "Devices", "Toolchains", "UserData", "Previews",
        ".npm", "_cacache", "_npx", ".yarn", ".pnpm-store", "pnpm", "node_modules", ".cargo", "registry", ".rustup", ".gradle", ".m2", "repository", ".cocoapods", "CocoaPods", "repos", ".swiftpm", "org.swift.swiftpm", ".build", ".android", "avd",
        ".cache", ".config", ".local", "share", "pip", "uv", "Homebrew", "go-build", "go", "pkg", "mod", "ms-playwright", "huggingface", ".docker", "Docker", ".ollama", ".lmstudio", ".vscode", ".git", "worktrees",
        ".claude", "projects", "todos", "shell-snapshots", "file-history", ".codex", ".cursor", ".gemini", ".windsurf", ".copilot", "dist", "target", "build", ".next", ".turbo", "Pods",
    ]
}
