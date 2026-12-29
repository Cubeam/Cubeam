import Foundation

/// What a command starts, and what its owner would call it: "pull.sh", "preview.sh sync", "artisan horizon", "MySQL".
/// Its words can hold passwords, so only a plain word that comes right after the name is ever shown.
struct LaunchWords: Equatable {
    /// The program itself, with its path as it was written.
    let program: String
    /// The script an interpreter opens, or the program when it is none. nil when the work is written in the command itself.
    let thing: String?
    /// What to call it. nil when only the command itself knows.
    let name: String?

    var base: String { Self.base(thing ?? program) }
    var isDatabase: Bool { Self.database(base) != nil }
    /// macOS or an interpreter opens it, so the program says nothing of whose it is.
    var isInterpreted: Bool { thing != program }

    init(_ words: [String]) {
        program = words.first ?? ""
        var i = 0, isInline = false, module = false, last = 0
        steps: while i < words.count, let kind = Kind(Self.base(words[i])) {
            last = i
            i += 1
            while i < words.count, words[i].hasPrefix("-") || kind == .wrapper && words[i].contains("=") {
                let w = words[i]
                if w == "--" { i += 1; break }
                if kind.isCode(w) { isInline = true; break steps }
                // A server of PHP's own: what follows is an address and a folder.
                if kind == .php, w == "-S" { i = words.count; break }
                if kind == .python, w == "-m" { i += 1; module = true; break steps }
                i += kind.takesValue(w) ? 2 : 1
            }
            if kind == .node, i + 1 < words.count, words[i] == "run", ["bun", "deno"].contains(Self.base(words[last])) { i += 1; while i < words.count, words[i].hasPrefix("-") { i += 1 } }
            // `bash script.sh`: the next word is the script, and what it is called says nothing of an interpreter.
            if kind != .wrapper { break }
        }
        if isInline || words.isEmpty { (thing, name) = (nil, nil); return }
        // An interpreter without a script is the thing itself.
        let isAlone = i >= words.count, at = isAlone ? last : i, word = words[at], own = Self.base(word)
        thing = module ? nil : word
        if let base = Self.database(own) { name = base; return }
        if isAlone { let t = Tool.of(name: own, path: word, words: []); name = t == .other || t == .shell ? own : t.title; return }
        var said = word.contains("/node_modules/") ? Self.plain(own) : own, next = at + 1
        if ["npm", "pnpm", "yarn", "npx", "composer", "make", "uv", "poetry"].contains(own), next < words.count, words[next] == "run" { said += " run"; next += 1 }
        if next < words.count, Self.isHarmless(words[next]) { said += " " + words[next] }
        name = said.isEmpty ? nil : said
    }

    /// A word that is surely no secret: a few letters, as commands have them.
    static func isHarmless(_ w: String) -> Bool {
        w.count <= 20 && w.first?.isLetter == true && w.allSatisfy { $0.isASCII && ($0.isLetter || ":-_".contains($0)) }
    }
    static func base(_ path: String) -> String { path.isEmpty ? "" : (path as NSString).lastPathComponent }
    /// "ng.js" inside a package is what its owner types as "ng".
    private static func plain(_ s: String) -> String { ["js", "mjs", "cjs"].contains((s as NSString).pathExtension) ? (s as NSString).deletingPathExtension : s }

    static func database(_ base: String) -> String? {
        switch base {
        case "mysqld", "mysqld_safe", "mysqld-safe": "MySQL"
        case "mariadbd", "mariadbd-safe": "MariaDB"
        case "postgres": "PostgreSQL"
        case "redis-server": "Redis"
        case "valkey-server": "Valkey"
        case "mongod": "MongoDB"
        default: nil
        }
    }

    private enum Kind {
        case shell, python, node, php, ruby, perl, script, wrapper
        init?(_ base: String) {
            // "python3.12", "php84"
            let plain = String(base.lowercased().prefix { !$0.isNumber }), rest = base.dropFirst(plain.count)
            guard rest.allSatisfy({ $0.isNumber || $0 == "." }) else { return nil }
            switch plain {
            case "bash", "zsh", "sh", "dash", "fish", "ksh": self = .shell
            case "python": self = .python
            case "node", "bun", "deno": self = .node
            case "php": self = .php
            case "ruby": self = .ruby
            case "perl": self = .perl
            case "osascript": self = .script
            case "env", "nohup", "nice", "caffeinate", "arch", "exec", "time": self = .wrapper
            default: return nil
            }
        }
        /// The work itself follows, written out.
        func isCode(_ w: String) -> Bool {
            switch self {
            case .shell: !w.hasPrefix("--") && w.contains("c")
            case .python: w == "-c"
            case .node: ["-e", "--eval", "-p", "--print"].contains(w)
            case .php: w == "-r"
            case .ruby, .perl, .script: w == "-e"
            case .wrapper: false
            }
        }
        func takesValue(_ w: String) -> Bool {
            switch self {
            case .shell: w.hasSuffix("o") || w.hasSuffix("O") || w == "--rcfile" || w == "--init-file"
            case .python: ["-W", "-X"].contains(w)
            case .node: ["-r", "--require", "--import", "--loader", "--experimental-loader", "-C", "--conditions"].contains(w)
            case .php: ["-d", "-c", "-t", "-z"].contains(w)
            case .ruby: ["-I", "-r", "-C"].contains(w)
            case .perl: w == "-I"
            case .script: w == "-l"
            case .wrapper: ["-n", "-t", "-w", "-u"].contains(w)
            }
        }
    }
}
