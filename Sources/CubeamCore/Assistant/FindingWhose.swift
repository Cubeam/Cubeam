import Foundation

/// "Whose folder is this, may I delete it?" The judge that decides about the leftovers of apps answers it: by what it proved, and by nothing else.
extension Finding {
    /// It could not say much, so whoever knows more may be asked.
    var isOpen: Bool { switch kind { case .notFound: true; case .may(.yours, _, _): look.isEmpty; default: false } }
    /// Nothing by that name, or only something that may be meant.
    public var isLost: Bool { switch kind { case .notFound, .unclear: true; default: false } }
    /// What an answer still rests on without having been read.
    public enum Missing: Sendable, Equatable {
        /// Whose every folder is.
        case owners
        /// What this one program may lose.
        case app(String)
        case lists(Set<MacFacts.Topic>)
        /// What lies in the Trash now.
        case bin
    }
    /// The quickest first: whose a folder is takes seconds, all the lists take minutes, and mostly nobody has to wait for them.
    public func missing(for wish: Wish, _ s: Source) -> Missing? {
        if case .trash = kind { return s.knowsBin ? nil : .bin }
        let name: String
        switch wish {
        case .whose(let n) where !n.isEmpty: name = n
        case .may where isOpen: return s.origins == nil ? .owners : nil
        case .may: if case .whose(let a, _, _, _) = kind { return a.id.flatMap { s.knows($0) ? nil : .app($0) } }; return nil
        default: return nil
        }
        if s.origins == nil { return .owners }
        func lists(_ all: Set<MacFacts.Topic>) -> Missing? { all.isSubset(of: s.read) ? nil : .lists(all.subtracting(s.read)) }
        switch kind {
        case .whose(let a, _, _, _):
            if let id = a.id { return s.knows(id) ? nil : .app(id) }
            // Nobody is proven to own it, but a list may know it as something that is made anew.
            switch a.whose { case .tool, .unknown: return lists(a.paths.contains { $0.isAt(s.home.path + "/Library") } ? [.junk, .developer] : [.junk, .developer, .agents]); default: return nil }
        case .shelf: return lists([.junk, .developer])
        case .notFound: return Self.place(name, s.home).map { $0.contains(".app") ? lists([.apps]) : nil } ?? lists([.junk, .agents, .developer, .large, .apps])
        default: return nil
        }
    }

    /// nil when neither a place nor a name leads anywhere here.
    static func whose(_ name: String, _ s: Source, _ now: Date) -> Finding? {
        guard !name.isEmpty else { return nil }
        guard let place = place(name, s.home) else {
            // "Library ichidagi Foo": the last words are the name.
            let words = name.split(separator: " ").map(String.init)
            for n in words.indices {
                let said = words[n...].joined(separator: " ")
                // What went since it was read is not told of.
                switch s.origins?.named(said, s.isThere) {
                case .one(let a): return told(a, a.paths.count == 1 ? (a.paths[0] as NSString).lastPathComponent : said, s)
                // "Slack cache" is no question about every folder called Cache.
                case .several(let paths) where n == 0: return Finding(.which(name: said, paths.map { short($0, s.home) }))
                default: continue
                }
            }
            return nil
        }
        let called = (place as NSString).lastPathComponent
        if place.isAt(s.home.path + "/.Trash") { return may("trash", s, now) }
        if let app = s.apps.first(where: { !$0.isGone && place.isAt($0.app.url.path) }) { return may(app.app.name, s, now) }
        // An app itself, and the list of them has not been read.
        if place.contains(".app"), !s.read.contains(.apps), place.hasPrefix("/Applications/") || place.isAt(s.home.path + "/Applications") { return Finding(.notFound(called)) }
        guard s.isThere(place) else { return Finding(.notFound(called)) }
        let its = s.items.filter { $0.url.path == place }
        if s.origins?.isShelf(place) == true, its.isEmpty, !roots(s.home).contains(place) {
            var f = Finding(.shelf(name: called, size: 0))
            f.safe = within([place], s)
            f.kind = .shelf(name: called, size: sum(f.safe))
            return f
        }
        if its.isEmpty, isOfMac(place, s.home) { return Finding(.whose(.init(whose: .macOS, id: nil, proof: [], paths: [place]), name: called, .none, size: 0)) }
        if let a = s.origins?.at(place) { return told(a, called, s) }
        if let first = its.first { return weigh(its, first, first.fullName) }
        // In the home folder, outside the library and what programs hide there, lies what the person put there.
        if place.hasPrefix(s.home.path + "/"), !place.hasPrefix(s.home.path + "/."), !place.isAt(s.home.path + "/Library") {
            return Finding(.whose(.init(whose: .person, id: nil, proof: [], paths: [place]), name: called, .none, size: 0))
        }
        return Finding(.whose(.init(whose: .unknown(nil), id: nil, proof: [], paths: [place]), name: called, .none, size: 0))
    }

    private static func told(_ a: OriginAnswer, _ name: String, _ s: Source) -> Finding {
        func said(_ share: Share, _ safe: [CleanItem] = [], _ look: [CleanItem] = [], _ called: String? = nil) -> Finding {
            var f = Finding(.whose(a, name: called ?? name, share, size: sum(safe + look)))
            (f.safe, f.look) = (safe, look)
            return f
        }
        switch a.whose {
        case .macOS:
            // Of Apple's own things some are made anew, and those have a list of their own.
            let own = s.items.filter { a.paths.contains($0.url.path) && $0.verdict != .blocked }
            return own.first.map { weigh(own, $0, name) } ?? said(.none)
        case .shared: return said(.none)
        case .app, .gone:
            // Only what is proven to come back, and of an app that stays only what it does not miss.
            let rows = s.apps.filter { $0.bundleID.lowercased() == a.id }.flatMap { [$0.app] + $0.leftovers }
            let mine = rows.filter { $0.goesOnlyWith == nil && !$0.needsOwnTick && !$0.asksPassword }.compactMap { $0.lying(in: a.paths) }, ready = mine.filter { $0.verdict != .blocked }
            let isOpen = s.running.contains { $0.lowercased() == a.id }
            if mine.isEmpty { return said(.none) }
            if ready.isEmpty || isOpen { return said(.closed) }
            // Sometimes only the folder around it goes, and then the row bears the name of that one.
            let around = ready.flatMap(\.places).filter { p in a.paths.contains { $0 != p && $0.isAt(p) } }
            return said(a.paths.allSatisfy { p in ready.contains { $0.takes(p) } } ? .whole(nil) : .some, [], ready, around.count == 1 ? (around[0] as NSString).lastPathComponent : name)
        case .tool, .person, .unknown:
            // Nothing is proven here, so only what a list of its own knows to be made anew.
            let own = s.items.filter { a.paths.contains($0.url.path) && $0.verdict != .blocked }
            if own.contains(where: s.isOpen) { return said(.closed) }
            if let lead = own.first, let r = Reason.of(lead) { return own.allSatisfy { $0.verdict == .safe } ? said(.whole(r), own) : said(.whole(r), [], own) }
            let inside = within(a.paths, s)
            return inside.isEmpty ? said(.none) : said(.some, inside)
        }
    }
    /// What may go without a thought and lies in these folders.
    private static func within(_ places: [String], _ s: Source) -> [CleanItem] {
        s.items.filter { i in i.verdict == .safe && i.size > 0 && !s.isOpen(i) && !i.places.isEmpty && i.places.allSatisfy { p in places.contains { p.isAt($0) } } }
    }

    // MARK: Places

    /// The place a name means, when it is written as one: from the root, from the home folder, or from the library on.
    static func place(_ name: String, _ home: URL) -> String? {
        var p = name.replacingOccurrences(of: "\\ ", with: " ")
        if p.hasPrefix("file://"), let url = URL(string: p) { p = url.path }
        if p == "~" || p.hasPrefix("~/") { p = home.path + p.dropFirst() } else if p.hasPrefix("Library/") { p = home.path + "/" + p }
        guard p.hasPrefix("/"), p.count > 1 else { return nil }
        for link in ["/var/", "/tmp/", "/etc/"] where p.hasPrefix(link) { p = "/private" + p }
        p = (p as NSString).standardizingPath
        return p.hasPrefix("/var/") || p.hasPrefix("/tmp/") || p.hasPrefix("/etc/") ? "/private" + p : p
    }
    /// As people write it, with the home folder as "~".
    public static func short(_ path: String, _ home: URL) -> String { path.hasPrefix(home.path + "/") ? "~" + path.dropFirst(home.path.count) : path }

    private static func roots(_ home: URL) -> [String] { ["/", "/Users", "/Applications", "/Library", "/private", "/private/var", "/Volumes", "/opt", "/usr/local", home.path, home.path + "/Library"] }
    private static func isOfMac(_ p: String, _ home: URL) -> Bool {
        if roots(home).contains(p) { return true }
        if ["/System", "/usr", "/bin", "/sbin", "/private/etc", "/private/var/db", "/private/var/vm", "/cores", "/dev"].contains(where: p.isAt), !p.isAt("/usr/local") { return true }
        // What Apple signs with its name, wherever in the library.
        if p.isAt(home.path + "/Library") || p.isAt("/Library"), p.split(separator: "/").contains(where: { $0.hasPrefix("com.apple.") || $0.hasPrefix("group.com.apple.") }) { return true }
        func first(_ folder: String) -> String? { p.hasPrefix(folder + "/") ? String(p.dropFirst(folder.count + 1).prefix { $0 != "/" }) : nil }
        return first(home.path + "/Library").map { p == home.path + "/Library/" + $0 && OriginPlaces.ofSystem.contains($0) || OriginPlaces.isOfMac($0) } ?? false
            || first("/Library").map { p == "/Library/" + $0 && OriginPlaces.ofSharedSystem.contains($0) || OriginPlaces.isOfMac($0) } ?? false
    }
}
