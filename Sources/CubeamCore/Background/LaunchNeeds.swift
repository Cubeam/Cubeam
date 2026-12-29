import Foundation

/// What macOS starts by itself from the person's own launch files. A folder one of them names is needed, whatever git says about the work in it:
/// taken away, it would leave a launch file that starts nothing.
struct LaunchNeeds {
    private let agents: [(name: String, texts: [String])]
    private let home: String

    init(_ workspace: Workspace) {
        home = workspace.home.path
        let folder = workspace.library.appending(path: "LaunchAgents")
        agents = ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "plist" }
            .sorted { $0.path < $1.path }.compactMap { url in
                guard let data = try? Data(contentsOf: url), let list = try? PropertyListSerialization.propertyList(from: data, format: nil) else { return nil }
                return (url.deletingPathExtension().lastPathComponent, Self.texts(in: list))
            }
    }

    /// The launch file that names this folder or something in it.
    func agent(needing folder: URL) -> String? {
        guard !agents.isEmpty else { return nil }
        var ways = Set([SafetyGuard.canonical(folder).path, folder.path])
        // A shell command may write the home folder its own way.
        for way in ways where way.hasPrefix(home + "/") { for short in ["~", "$HOME", "${HOME}"] { ways.insert(short + way.dropFirst(home.count)) } }
        return agents.first { a in a.texts.contains { t in ways.contains { Self.names($0, in: t) } } }?.name
    }

    /// `/a/shop` is named in `/a/shop/run.sh` and in `cd /a/shop && ./run.sh`, and not in `/a/shop-old`.
    static func names(_ path: String, in text: String) -> Bool {
        var from = text.startIndex
        while let r = text.range(of: path, range: from..<text.endIndex) {
            if r.upperBound == text.endIndex || "/ \t\n\"',;&|):".contains(text[r.upperBound]) { return true }
            from = r.upperBound
        }
        return false
    }

    private static func texts(in x: Any) -> [String] {
        if let s = x as? String { return [s] }
        if let a = x as? [Any] { return a.flatMap(texts) }
        if let d = x as? [String: Any] { return d.flatMap { [$0.key] + texts(in: $0.value) } }
        return []
    }
}
