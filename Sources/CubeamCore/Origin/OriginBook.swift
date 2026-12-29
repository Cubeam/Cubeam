import Foundation

/// Whose one folder is, for the person who came upon it and asks. The judge decides; this only looks up what was decided and what told it.
public struct OriginAnswer: Sendable, Equatable {
    public enum Whose: Sendable, Equatable {
        /// Of an app that is here, or of one that is gone.
        case app(String), gone(String)
        /// Several may need it, so it stays whoever goes.
        case shared([String])
        /// A program of the terminal.
        case tool(String)
        case macOS
        /// The person's own work lies in it.
        case person
        /// Nothing proves whose it is. The one it is likely of, when there is one.
        case unknown(String?)
    }
    public let whose: Whose
    /// The inner name of the one owner, in small letters.
    public let id: String?
    /// What told it, the strongest first.
    public let proof: [OriginTrace.Reason]
    /// Where it lies. More than one when it was asked for by a name that several folders of one owner bear.
    public let paths: [String]
}

/// Every place the judge has decided about, to be asked by a path or by a name. Nothing is read from the disk for an answer.
public struct OriginBook: Sendable {
    public enum Reply: Sendable, Equatable {
        case one(OriginAnswer)
        /// Folders of this name belong to different programs.
        case several([String])
    }
    private struct Entry: Sendable {
        let path: String, verdict: OriginRuling.Verdict, up: Int?
        var claims: [(id: String, name: String, isHere: Bool, proof: [OriginTrace.Reason])] = []
    }
    private var entries: [Entry] = [], byPath: [String: Int] = [:], byName: [String: [Int]] = [:]

    public init(_ judge: OriginJudge) {
        _ = judge.everything()
        let programs = Dictionary(judge.facts.programs.map { ($0.id.lowercased(), $0.name) }, uniquingKeysWith: { a, _ in a })
        for u in judge.units where byPath[u.path] == nil {
            guard let r = u.ruling else { continue }
            var e = Entry(path: u.path, verdict: r.verdict, up: u.up.flatMap { byPath[$0.path] })
            // Beside the first one those who have nearly as much to say for themselves.
            let best = r.claims.first?.score ?? 0
            for c in r.claims.prefix(6) where c.score > 0 && best - c.score < 14 && !e.claims.contains(where: { $0.id == c.who.id }) {
                let told = c.said.filter { $0.key != .up && $0.value.bits >= 2 && $0.value.why != .markAgainst }.sorted { ($1.value.bits, $0.key.rawValue) < ($0.value.bits, $1.key.rawValue) }
                e.claims.append((c.who.id, programs[c.who.id] ?? AppNames.spelled(c.who.id, c.who.shown, in: [u.path]), c.who.isHere, told.map(\.value.why)))
            }
            byPath[u.path] = entries.count
            byName[Self.plain(u.name), default: []].append(entries.count)
            entries.append(e)
        }
    }
    /// For a Mac that has not been read.
    public init() {}

    /// "com.fakemaker.paint.plist" is asked for as "com.fakemaker.paint".
    private static func plain(_ name: String) -> String {
        var n = name.lowercased()
        for e in [".plist", ".savedstate", ".binarycookies"] where n.hasSuffix(e) { n = String(n.dropLast(e.count)) }
        return n
    }

    /// The folder at this place, or the nearest one around it that has an owner of its own.
    public func at(_ path: String) -> OriginAnswer? {
        var p = path
        while p.count > 1 {
            if let n = byPath[p] { return answer([n], paths: [path]) }
            p = (p as NSString).deletingLastPathComponent
        }
        return nil
    }
    /// Whatever bears this name. What several programs have of the same name is not told apart by guessing.
    public func named(_ name: String, _ isThere: (String) -> Bool = { _ in true }) -> Reply? {
        // In a sentence the name may carry an ending: "Fakepaintni".
        let forms = [Self.plain(name)] + SmartQuery.forms(SmartQuery.fold(name))
        guard let all = forms.lazy.compactMap({ byName[$0] }).first?.filter({ isThere(entries[$0].path) }), !all.isEmpty else { return nil }
        // What lies in another one of them is told of with it.
        let top = all.filter { entries[$0].up == nil }, own = top.isEmpty ? all : top
        let answers = own.map { ($0, answer([$0], paths: [entries[$0].path])) }
        // Beside a folder that is proven to be somebody's the ones nobody can say anything about are not what is meant.
        let proven = answers.filter { switch $0.1.whose { case .unknown, .person: false; default: true } }, meant = proven.isEmpty ? answers : proven
        guard let first = meant.first?.1 else { return nil }
        guard meant.allSatisfy({ $0.1.whose == first.whose && $0.1.id == first.id }) else { 
            // The ones people come upon first, then the shallowest.
            func rank(_ p: String) -> (Int, Int, String) { (p.contains("/Library/Application Support/") && !p.hasPrefix("/Library") ? 0 : 1, p.count, p) }
            return .several(meant.map { entries[$0.0].path }.sorted { rank($0) < rank($1) })
        }
        return .one(answer(meant.map(\.0), paths: meant.map { entries[$0.0].path }))
    }

    /// Folders of several programs lie side by side in it, as in the library's own.
    public func isShelf(_ path: String) -> Bool { byPath[path] == nil && entries.count { $0.up == nil && $0.path.hasPrefix(path + "/") } > 1 }

    private func answer(_ own: [Int], paths: [String]) -> OriginAnswer {
        let e = entries[own[0]], first = e.claims.first, maybe = e.claims.first(where: \.isHere)?.name
        // In a folder inside a program's folder it is the outer one that bears the name.
        var proof = own.flatMap { entries[$0].claims.first?.proof ?? [] }, up = e.up
        while proof.isEmpty, let n = up { proof = entries[n].claims.first { $0.id == first?.id }?.proof ?? []; up = entries[n].up }
        var seen: Set<OriginTrace.Reason> = []
        proof = proof.filter { seen.insert($0).inserted }
        func said(_ w: OriginAnswer.Whose, _ id: String? = nil) -> OriginAnswer { OriginAnswer(whose: w, id: id, proof: id == nil ? [] : proof, paths: paths) }
        switch e.verdict {
        case .app: return first.map { said(.app($0.name), $0.id) } ?? said(.unknown(nil))
        case .leftover: return first.map { said(.gone($0.name), $0.id) } ?? said(.unknown(nil))
        case .macOS: return said(.macOS)
        case .person: return said(.person)
        case .tool: return said(.tool(Self.plain((e.path as NSString).lastPathComponent).trimmingCharacters(in: ["."])))
        // A name read out of a folder's own name is no hint.
        case .kept, .unknown: return said(.unknown(maybe))
        case .shared:
            var names: [String] = []
            for c in e.claims where !names.contains(c.name) { names.append(c.name) }
            return names.count > 1 ? said(.shared(names)) : said(.unknown(maybe))
        case .mixed:
            // Its parts have owners of their own.
            let parts = entries.indices.filter { entries[$0].path.hasPrefix(e.path + "/") && entries[$0].verdict != .mixed }, its = parts.filter { [.app, .leftover].contains(entries[$0].verdict) }
            var names: [String] = []
            for n in its { if let name = entries[n].claims.first?.name, !names.contains(name) { names.append(name) } }
            if names.count > 1 { return said(.shared(names)) }
            guard let n = its.first, let one = entries[n].claims.first else { return said(parts.contains { entries[$0].verdict == .person } ? .person : .unknown(maybe)) }
            if proof.isEmpty { proof = one.proof }
            return said(entries[n].verdict == .app ? .app(one.name) : .gone(one.name), one.id)
        }
    }
}
