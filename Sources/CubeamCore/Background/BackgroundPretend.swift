#if DEBUG
import Foundation

extension Background {
    /// A Mac that does not exist, for pictures that may be shown to others. Its files are written into a folder of their own and read from there like real ones; macOS hears of none.
    public static func pretend(in root: URL, isLost: Bool = false) -> Background {
        let fm = FileManager.default
        try? fm.removeItem(at: root)
        // Its home folder comes first: the real path of one that is not there yet cannot be told.
        try? fm.createDirectory(at: root.appending(path: "home"), withIntermediateDirectories: true)
        let w = Workspace.sandbox(root), now = Date.now, home = w.home.path
        func file(_ path: String) { let u = URL(filePath: home + "/" + path); try? fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true); try? Data().write(to: u) }
        func launch(_ label: String, _ words: [String], in folder: String?, days: Double, _ more: [String: Any] = ["KeepAlive": true]) {
            var d: [String: Any] = ["Label": label, "ProgramArguments": words]
            if let folder { d["WorkingDirectory"] = folder.hasPrefix("/") ? folder : home + "/" + folder }
            let u = LaunchFile.folder(in: w).appending(path: label + ".plist")
            try? fm.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? PropertyListSerialization.data(fromPropertyList: d.merging(more) { $1 }, format: .xml, options: 0).write(to: u)
            try? fm.setAttributes([.creationDate: now.addingTimeInterval(-days * 86_400)], ofItemAtPath: u.path)
        }
        launch("uz.namuna.pull", ["/bin/bash", home + "/Zaxira/pull.sh"], in: "Zaxira", days: 91, ["StartInterval": 3600]); file("Zaxira/pull.sh")
        launch("homebrew.mxcl.mysql", ["/opt/homebrew/opt/mysql/bin/mysqld_safe"], in: "/opt/homebrew/var/mysql", days: 344)
        var jobs = ["homebrew.mxcl.mysql": Launchd.Job(pid: 900, status: 0), "uz.namuna.pull": .init(pid: nil, status: 0)], failures = FailureWatch(), missed: [String: Date] = [:]
        if isLost {
            for (label, words, folder, days) in [("uz.namuna.backup", ["/bin/bash", home + "/skriptlar/backup.sh"], "skriptlar", 116.0), ("uz.namuna.watch", ["/usr/bin/python3", home + "/tajriba/bot/watch.py"], "tajriba/bot", 38)] {
                launch(label, words, in: folder, days: days)
                try? fm.createDirectory(atPath: home + "/" + folder, withIntermediateDirectories: true)
                missed[LaunchFile.folder(in: w).appending(path: label + ".plist").path] = now.addingTimeInterval(-5 * 86_400)
            }
            launch("uz.namuna.nusxa", ["/bin/bash", "/Volumes/Samsung T7/nusxa.sh"], in: nil, days: 27, ["StartInterval": 86_400])
        } else {
            file("Projects/dokon/.git/HEAD"); file("Projects/dokon/artisan"); file("Projects/kutubxona sinovi/api/artisan"); file("Projects/kutubxona sinovi/web/vite")
            for (i, name) in ["horizon", "outbox:relay", "reverb:start", "schedule:work"].enumerated() {
                launch("uz.namuna.dokon.\(name)", ["/opt/homebrew/bin/php", "artisan", name], in: "Projects/dokon", days: 77)
                jobs["uz.namuna.dokon.\(name)"] = .init(pid: pid_t(901 + i), status: 0)
            }
            launch("uz.namuna.dokon.front", ["/opt/homebrew/bin/node", home + "/Projects/dokon/node_modules/.bin/ng", "serve"], in: "Projects/dokon", days: 77); jobs["uz.namuna.dokon.front"] = .init(pid: 910, status: 0)
            launch("uz.namuna.dokon.docker", ["/opt/homebrew/bin/colima", "start"], in: "Projects/dokon", days: 77, ["RunAtLoad": true])
            for (name, words, folder) in [("horizon", ["/opt/homebrew/bin/php", "artisan", "horizon"], "api"), ("schedule", ["/opt/homebrew/bin/php", "artisan", "schedule:work"], "api"), ("web", ["/opt/homebrew/bin/node", "vite"], "web")] {
                launch("uz.namuna.sinov.\(name)", words, in: "Projects/kutubxona sinovi/" + folder, days: 74)
            }
            let support = home + "/Library/Application Support/kutubxona-sinovi"
            launch("uz.namuna.sinov.sync", ["/bin/bash", support + "/preview.sh", "sync"], in: support, days: 74, ["StartInterval": 60, "StandardErrorPath": support + "/sync.log"])
            file("Library/Application Support/kutubxona-sinovi/preview.sh"); file("Library/Application Support/kutubxona-sinovi/sync.log")
            jobs["uz.namuna.sinov.sync"] = .init(pid: nil, status: 1)
        }
        for ago in [1200.0, 600, 0] { failures.look(jobs, at: now.addingTimeInterval(-ago)) }
        var out = launchers(LaunchFile.all(in: w), jobs: jobs, off: [], failures: failures, missed: missed, finder: LostFinder(home: home), isOfVendor: { _ in false }, now: now)
        if !isLost {
            func open(_ pid: pid_t, _ name: String, _ place: String, _ folder: String, days: Double, _ mb: Int64, ports: [Int] = [], isDatabase: Bool = false) -> LeftOpen {
                try? fm.createDirectory(atPath: home + "/" + folder, withIntermediateDirectories: true)
                return LeftOpen(id: name + place, processes: [.init(pid: pid, start: 1)], name: name, ports: ports, place: place, folder: home + "/" + folder, since: now.addingTimeInterval(-days * 86_400 - 9000), memory: mb * 1_000_000, isDatabase: isDatabase, isOfClaude: true)
            }
            out.open = [open(921, "MySQL", "kitoblar", "kitoblar/tekshiruv/mysql/data", days: 3, 280, isDatabase: true), open(922, "PHP", "kitoblar", "kitoblar/tekshiruv/api/public", days: 3, 160, ports: [3400]),
                        open(923, "MySQL", "savdo-mysql", ".local/share/savdo-mysql/data", days: 6, 449, isDatabase: true)]
        }
        return out
    }
}
#endif
