import Foundation

/// Which apps anybody can get, and how a folder of one may be named without telling anything about the person.
/// Everything here errs on the side of silence: what does not fit is counted and never named. `share/rules.js` looks at it all once more on the other side.
public struct PublicApps: Sendable {
    public static let known = PublicApps([AtlasText.all, PublicText.rest])

    /// `places`: from the home folder on, in small letters.
    public struct App: Sendable, Equatable { public let id: String, name: String; let ids: [String], names: [String], places: [String] }
    private let byID: [String: App]
    /// Folders of makers, in which their apps keep things: "library/application support/google".
    private let makers: Set<String>

    init(_ lists: [String]) {
        var byID: [String: App] = [:], makers: Set<String> = []
        for line in lists.joined(separator: "\n").split(separator: "\n") {
            let c = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard c.count > 2 else { continue }
            let ids = c[0].split(separator: ",").map(String.init), names = c[1].split(separator: "|").map(String.init), places = c[2].split(separator: "|").map { $0.lowercased() }
            guard let name = names.first else { continue }
            for id in ids where byID[id] == nil { byID[id] = App(id: id, name: name, ids: ids, names: names, places: places) }
            for p in places {
                let parts = p.split(separator: "/")
                if parts.count == 4, parts[0] == "library", parts[1] == "application support" || parts[1] == "caches" { makers.insert(parts.dropLast().joined(separator: "/")) }
            }
        }
        self.byID = byID; self.makers = makers
    }

    /// Only by the exact inner name. A part of one, or a name that looks alike, is no proof.
    public func app(_ id: String) -> App? { byID[id.lowercased()] }
    /// What people call them, in small letters. Those that are ordinary words are left out: a file of that name says nothing about an app.
    var names: Set<String> { Set(byID.values.lazy.flatMap(\.names).map { $0.lowercased() }.filter { $0.count >= 3 && !Self.wordSet.contains($0) }) }

    static let shelves: Set<String> = Set(["Application Support", "Caches", "HTTPStorages", "WebKit", "Containers", "Group Containers", "Application Scripts", "Preferences", "Saved Application State",
                                           "Logs", "Cookies", "LaunchAgents"].map { "~/library/" + $0.lowercased() }
        + ["~/.config", "~/.cache", "~/.local/share", "~/.local/state", "/library/application support", "/library/caches", "/library/logs", "/library/preferences", "/library/launchagents", "/library/launchdaemons",
           "/library/privilegedhelpertools", "/private/var/folders/*/c"])

    /// Words an app adds to its own name for its folders. Nothing else may stand beside the name.
    static let words = "agent agents app apps backup backups beta bin browser build builds cache caches canary cli client code common component components config configs container containers content cookies core crash crashes crashpad crashreporter daemon data database databases db debug default desktop dev diagnostics download downloads electron engine extension extensions files framework frameworks gpu group helper helpers host icons ide images index insiders install installer internal jobs kit language launcher library local log logs mac macos main media metrics model models module modules native nightly node os osx package packages plugin plugins preferences prefs preview process prod production profile profiles release renderer reporter resource resources runtime runtimes sandbox server service services session sessions settings setup shared shipit state storage store support sync telemetry temp test theme themes tmp tool tools ui update updater updates user users utility version versions web webview widget worker xpc"
    private static let wordSet = Set(words.split(separator: " ").map(String.init))
    private static let endings = [".plist", ".savedState", ".binarycookies"]

    /// "~/Library/Application Support/Google/AndroidStudio*" for the folder of this year. nil when anything in the name is not surely the app's own.
    public func template(_ path: String, home: String, of app: App) -> String? {
        var p = path.hasPrefix(home + "/") ? "~" + path.dropFirst(home.count) : path
        // The folder of the system for caches has the person's own number in it.
        let parts = p.split(separator: "/")
        if p.hasPrefix("/private/var/folders/") {
            guard parts.count == 7, parts[5] == "C" else { return nil }
            p = "/private/var/folders/*/C/" + parts[6]
        }
        guard p.utf8.count <= 200, !p.contains("//"), let cut = p.lastIndex(of: "/") else { return nil }
        let shelf = String(p[..<cut]), last = String(p[p.index(after: cut)...])
        if shelf.hasPrefix("~") {
            let place = p.dropFirst(2).lowercased()
            for a in app.places {
                if a == place { return p }
                if a.hasSuffix("*"), !a.dropLast().contains("*"), place.hasPrefix(a.dropLast()), !place.dropFirst(a.count - 1).contains("/") { return p.prefix(a.count + 1) + "*" }
            }
        }
        let low = shelf.lowercased()
        guard Self.shelves.contains(low) || low.hasPrefix("~/") && makers.contains(String(low.dropFirst(2))) || shelf == "~" && last.hasPrefix(".") else { return nil }
        return Self.word(last, of: app).map { shelf + "/" + $0 }
    }

    /// The name of a folder, when it is made of the app's own name and of common words only. Numbers become a star.
    static func word(_ last: String, of app: App) -> String? {
        let dot = last.hasPrefix(".") ? "." : ""
        var bare = String(last.dropFirst(dot.count)), front = ""
        let end = endings.first(where: bare.hasSuffix) ?? ""
        bare = String(bare.dropLast(end.count))
        // A group folder begins with the maker's number, which every app of theirs shows.
        if let m = bare.prefixMatch(of: /[A-Z0-9]{10}\./) { front = "*."; bare = String(bare[m.range.upperBound...]) }
        if bare.lowercased().hasPrefix("group.") { front += bare.prefix(6); bare = String(bare.dropFirst(6)) }
        guard !bare.isEmpty else { return nil }
        for own in app.ids + app.names + app.ids.compactMap({ $0.split(separator: ".").last.map(String.init) }) {
            if let rest = Self.rest(of: bare, after: own), let tail = Self.common(rest) { return dot + front + bare.dropLast(rest.count) + tail + end }
        }
        return nil
    }
    private static func isPlain(_ c: Character) -> Bool { c.isLetter || c.isNumber }
    /// What is left of a name once the app's own is taken from its beginning: "Android Studio" is taken from "AndroidStudio2026.1".
    private static func rest(of name: String, after own: String) -> Substring? {
        let own = own.lowercased().filter(isPlain)
        guard own.count >= 3, !wordSet.contains(own) else { return nil }
        var left = own[...], at = name.startIndex
        while let next = left.first {
            guard at < name.endIndex else { return nil }
            let c = name[at]
            if isPlain(c) {
                guard c.lowercased() == String(next) else { return nil }
                left.removeFirst()
            } else if !" -_.".contains(c) { return nil }
            at = name.index(after: at)
        }
        return name[at...]
    }
    private static func common(_ rest: Substring) -> String? {
        // Letter by letter: one expression for all of it needs minutes for some thirty letters and a bracket.
        guard rest.allSatisfy({ $0.isASCII && (isPlain($0) || " ._-".contains($0)) }), rest.last.map(isPlain) != false else { return nil }
        guard rest.matches(of: /[A-Za-z]+/).allSatisfy({ wordSet.contains($0.output.lowercased()) }) else { return nil }
        return String(rest.replacing(/[0-9]+(?:[._-][0-9]+)*/, with: "*"))
    }

    /// "1.108.2". A version with words in it is somebody's own build.
    static func version(_ s: String) -> String? { s.wholeMatch(of: /[0-9]{1,8}(?:\.[0-9]{1,8}){0,3}/) == nil ? nil : s }
}
