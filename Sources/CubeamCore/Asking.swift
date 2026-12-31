import Foundation

/// The way to the Trash for what only an administrator may move. macOS asks for the password in its own window, once for all of them.
/// The password goes to macOS and nowhere else. Cubeam learns only what has moved.
/// Two other ways were tried on 2026-12-28 and are no good: `NSWorkspace.recycle` never asks and just says no,
/// and Finder by a script erases what lies in /Library at once instead of moving it to the Trash.
public struct Asking: Sendable {
    /// What moved, by where it was, why the rest did not, and of the launch files that moved those whose service goes on running.
    public typealias Answer = (moved: [URL: URL], error: (any Error)?, running: Set<String>)
    let move: @Sendable ([URL]) async -> Answer
    init(_ move: @escaping @Sendable ([URL]) async -> Answer) { self.move = move }

    /// Runs as the administrator, so it does little: moves each of what it is given into a folder of Cubeam, if that is still the same file on the same disk and the name there is free.
    /// Nothing is erased or written over. The folders in it (not the files) become the person's, or the Trash could not be emptied without the password once more:
    /// from the inside out and from within, so that nobody can slip another folder in between.
    /// Into the Trash Cubeam takes them itself: macOS lets an app erase there only what the app has put there (tried on 2026-12-28).
    /// A service whose launch file has moved is stopped too, or it would run on out of the Trash until the Mac is started anew (seen with two VPNs on 2026-12-31).
    /// Its name is read before the move, and only out of a file nobody but the administrator can write. It is let go of and never switched off by name, so put back it starts again with the Mac.
    /// Said in the end: the launch files of those that have not ended after 25 seconds. macOS itself gives a service 20.
    static let carrier = #"""
    hall="$1" mark="$2" uid="$3" jobs="" tab="$(printf '\t')"; shift 3
    cd -P "$hall" && [ "$(/usr/bin/stat -f %d:%i .)" = "$mark" ] || exit 1
    while [ $# -ge 3 ]; do
        job="" label=""
        case "$1" in
            /Library/LaunchDaemons/*/* | /Library/LaunchAgents/*/*) ;;
            /Library/LaunchDaemons/*.plist) job="system" ;;
            /Library/LaunchAgents/*.plist) job="gui/$uid" ;;
        esac
        [ -z "$job" ] || [ -z "$(/usr/bin/find "$1" -maxdepth 0 -type f -user 0 ! -perm +022 2>/dev/null)" ] || label="$(/usr/bin/plutil -extract Label raw -o - "$1" 2>/dev/null)" || label=""
        case "$label" in */* | com.apple.* | *[[:cntrl:]]*) label="" ;; esac
        if [ "$(/usr/bin/stat -f %d:%i "$1")" = "$2" ] && [ "${2%%:*}" = "${mark%%:*}" ] && [ ! -e "./$3" ] && [ ! -L "./$3" ] && /bin/mv -nh "$1" "./$3" && [ "$(/usr/bin/stat -f %d:%i "./$3")" = "$2" ]; then
            [ -z "$label" ] || jobs="$jobs$job/$label$tab$1
    "
            ( cd -P "./$3" 2>/dev/null && [ "$(/usr/bin/stat -f %d:%i .)" = "$2" ] && /usr/bin/find -x -d . -type d -exec /usr/sbin/chown -h "$uid" {} + )
        fi
        shift 3
    done
    each() { printf '%s' "$jobs" | while IFS="$tab" read -r job from; do "$1"; done; }
    stop() { /bin/launchctl bootout "$job" >/dev/null 2>&1 & }
    look() { ! /bin/launchctl print "$job" >/dev/null 2>&1 || printf '%s\n' "$from"; }
    each stop
    n=0
    while still="$(each look)"; [ -n "$still" ] && [ $n -lt 50 ]; do /bin/sleep 0.5; n=$((n + 1)); done
    [ -z "$still" ] || printf '%s\n' "$still"
    exit 0
    """#
    /// All comes as arguments, so nothing in a name can become a part of a command.
    private static let script = """
    on run argv
        set told to "/bin/sh -c"
        repeat with a in rest of argv
            set told to told & " " & quoted form of (contents of a)
        end repeat
        do shell script told with prompt (item 1 of argv) with administrator privileges
    end run
    """

    private static let trash = FileManager.default.homeDirectoryForCurrentUser.appending(path: ".Trash")
    /// Where they stand for a moment between their place and the Trash. Not in Application Support: macOS guards that for the app, and the command does not count as the app.
    private static func passage(of id: String) -> URL { FileManager.default.temporaryDirectory.appending(path: "\(id).moving") }
    private static let own = Bundle.main.bundleIdentifier ?? OwnID.app, hall = passage(of: own)
    static let administrator = administrator { tr("Himoyalangan fayllarni Savatga köçiriş uçun parol kerak.") }
    static func administrator(through hall: URL = hall, _ prompt: @escaping @Sendable () -> String) -> Asking {
        Asking { urls in await carry(urls, through: hall, to: trash) { run("/usr/bin/osascript", ["-e", script, prompt(), carrier, "cubeam"] + $0) } }
    }
    /// What Cubeam was cut short over the last time goes on into the Trash, also when that was before its identifier changed. Gives back where in the Trash lies what went now.
    @discardableResult public static func finishMoving() -> [URL] {
        Set(OwnTraces.ids(of: own) + [own]).sorted().flatMap { sweep(passage(of: $0), to: trash) }
    }
    @discardableResult static func sweep(_ hall: URL, to trash: URL) -> [URL] {
        let alone = names(in: hall).compactMap { bring(hall.appending(path: $0), to: trash) }
        return rmdir(hall.path) == 0 ? alone : alone + [whole(hall, to: trash)].compactMap { $0 }
    }
    private static func names(in folder: URL) -> [String] { ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).sorted() }
    /// macOS does not always let the administrator give the folders of an app away (seen on 2026-12-28 with three apps, one of them from the App Store),
    /// and a folder that is somebody else's cannot be moved out of the one it lies in. That one is the person's, so it goes itself, with all that is in it.
    /// Left here, macOS would clear it away some day without a word.
    private static func whole(_ hall: URL, to trash: URL) -> URL? {
        let inside = names(in: hall)
        return inside.isEmpty ? nil : bring(hall, title(inside), to: trash)
    }
    private static func title(_ inside: [String]) -> String { String(inside.map { ($0 as NSString).deletingPathExtension }.prefix(3).joined(separator: ", ").prefix(80)) }
    /// Such a folder, told by all it has: its name is made of what is in it, nobody but the person may open it, and in it is a folder that is closed to them.
    static func isWhole(_ url: URL, closedTo person: uid_t = getuid()) -> Bool {
        var st = stat()
        guard lstat(url.path, &st) == 0, st.st_mode & S_IFMT == S_IFDIR, st.st_mode & 0o777 == 0o700, st.st_uid == getuid() else { return false }
        // Finder leaves its notes in a folder that somebody has looked into.
        let inside = names(in: url).filter { $0 != ".DS_Store" }, name = url.lastPathComponent, title = title(inside)
        guard !inside.isEmpty, name == title || name.hasPrefix(title + " ") && Int(name.dropFirst(title.count + 1)) != nil else { return false }
        return inside.contains { Removed.Move.isClosed(url.appending(path: $0), to: person) }
    }

    /// What lies in the Trash because of Cubeam and stands on no list: what `finishMoving` has brought just now, and folders of `whole` from before that was written down.
    /// Nobody knows any more where it was, so it can be told of and not put back. A folder known only by its looks is never erased here: closed as it is, that is Finder's work.
    public static func unlisted(_ new: [URL] = [], in w: Workspace, known: [Removed]) -> [Removed] {
        let trash = w.trashOverride ?? trash
        let found = unlisted(new, in: trash, known: known) { isWhole($0) }
        // Whatever cut the move short kept it out of the journal too.
        for r in found where r.moves.contains(where: { m in new.contains { $0.path == m.to.path } }) { w.journal?.went(r, in: w) }
        return found
    }
    static func unlisted(_ new: [URL], in trash: URL, known: [Removed], isWhole: (URL) -> Bool) -> [Removed] {
        let old = names(in: trash).map { trash.appending(path: $0) }.filter { u in !new.contains { $0.path == u.path } && isWhole(u) }
        return (new + old).filter { !isListed($0, in: known) }.map { url in
            let name = url.lastPathComponent
            let item = CleanItem(url: url, kind: .junk, name: isWhole(url) ? name : (name as NSString).deletingPathExtension, group: "", size: (try? TreeWalker.measure(url).size) ?? 0, verdict: .review)
            return Removed(item: item, moves: [.init(from: url, to: url)], why: .init(reason: nil, isByHand: false))
        }
    }
    /// It, or something in it.
    public static func isListed(_ url: URL, in known: [Removed]) -> Bool {
        known.contains { $0.moves.contains { $0.to.path == url.path || $0.to.path.hasPrefix(url.path + "/") } }
    }
    private static func bring(_ url: URL, _ name: String? = nil, to trash: URL) -> URL? {
        var none: Set<String> = []
        let to = free(name ?? url.lastPathComponent, in: trash, &none)
        return renamex_np(url.path, to.path, UInt32(RENAME_EXCL)) == 0 ? to : nil
    }

    /// `run` gets what the carrier needs and gives the number of the error.
    static func carry(_ urls: [URL], through hall: URL, to trash: URL, _ run: @escaping @Sendable ([String]) -> Told) async -> Answer {
        sweep(hall, to: trash)
        try? FileManager.default.createDirectory(at: hall, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        defer { rmdir(hall.path) }
        guard let at = place(hall) else { return ([:], nil, []) }
        var told = [hall.path, at, "\(getuid())"], going: [(from: URL, mark: FileMark, to: URL)] = [], taken: Set<String> = []
        for url in urls {
            guard let mark = FileMark(url), let at = place(url) else { continue }
            let to = free(url.lastPathComponent, in: hall, &taken)
            told += [url.path, at, to.lastPathComponent]; going.append((url, mark, to))
        }
        guard !going.isEmpty else { return ([:], nil, []) }
        let all = told
        let said = await withCheckedContinuation { done in
            // The window may stand open for minutes.
            DispatchQueue.global(qos: .userInitiated).async { done.resume(returning: run(all)) }
        }
        var moved: [URL: URL] = [:]
        // Only the very same file counts. Something else of that name in the Trash is not ours to erase later.
        let came = going.filter { Remover.isGone($0.from) && FileMark($0.to) == $0.mark }
        for g in came { moved[g.from] = bring(g.to, g.from.lastPathComponent, to: trash) }
        let rest = came.filter { moved[$0.from] == nil }
        if !rest.isEmpty, let box = whole(hall, to: trash) { for g in rest { moved[g.from] = box.appending(path: g.to.lastPathComponent) } }
        return (moved, said.code.map { NSError(domain: NSOSStatusErrorDomain, code: $0) }, Set(said.lines).intersection(moved.keys.map(\.path)))
    }
    /// The disk and the number on it, as `stat` writes them.
    private static func place(_ url: URL) -> String? { var st = stat(); return lstat(url.path, &st) == 0 ? "\(st.st_dev):\(st.st_ino)" : nil }
    /// "Zoom.app", or "Zoom 2.app" when the Trash has one already.
    private static func free(_ name: String, in folder: URL, _ taken: inout Set<String>) -> URL {
        let ns = name as NSString, dot = ns.pathExtension.isEmpty ? "" : "." + ns.pathExtension
        var to = name, n = 2
        // Where macOS does not let anybody look, every name may seem to be taken.
        while n < 1000, taken.contains(to.lowercased()) || !Remover.isGone(folder.appending(path: to)) { to = "\(ns.deletingPathExtension) \(n)\(dot)"; n += 1 }
        taken.insert(to.lowercased())
        return folder.appending(path: to)
    }
    /// The number of the error, nil when all went well, and what the tool has said.
    /// Nothing of what another program may have set for the session reaches the command: a `PATH` or a function of the shell in it would run as the administrator.
    static func surroundings(_ all: [String: String]) -> [String: String] {
        all.filter { ["HOME", "USER", "TMPDIR", "__CF_USER_TEXT_ENCODING"].contains($0.key) }.merging(["PATH": "/usr/bin:/bin:/usr/sbin:/sbin"]) { $1 }
    }
    typealias Told = (code: Int?, lines: [String])
    static func run(_ tool: String, _ arguments: [String]) -> Told {
        let p = Process(), out = Pipe(), err = Pipe()
        p.environment = surroundings(ProcessInfo.processInfo.environment)
        p.executableURL = URL(filePath: tool); p.arguments = arguments
        p.standardOutput = out; p.standardError = err; p.standardInput = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return (Int(errAEEventFailed), []) }
        let wrong = String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        // AppleScript ends its lines in its own way.
        let lines = String(decoding: out.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self).split(whereSeparator: \.isNewline).map(String.init)
        p.waitUntilExit()
        return (p.terminationStatus == 0 ? nil : code(in: wrong) ?? Int(errAEEventFailed), lines)
    }
    /// "… User canceled. (-128)": the words are in the language of the Mac, the number is not.
    static func code(in text: String) -> Int? { text.matches(of: /\((-\d+)\)/).last.flatMap { Int($0.1) } }

    /// Of a pretend Mac: as if the password had been given.
    static func pretend(in trash: URL) -> Asking {
        Asking { urls in
            var moved: [URL: URL] = [:], failure: (any Error)?
            for url in urls {
                let to = trash.appending(path: "\(UUID().uuidString)-\(url.lastPathComponent)"), closed = [url.deletingLastPathComponent().path, url.path]
                let modes = closed.map { p in var st = stat(); return lstat(p, &st) == 0 ? st.st_mode & 0o7777 : 0o755 }
                try? FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
                for (p, m) in zip(closed, modes) { chmod(p, m | 0o200) }
                do { try FileManager.default.moveItem(at: url, to: to); moved[url] = to; chmod(to.path, modes[1]) } catch { failure = error; chmod(closed[1], modes[1]) }
                chmod(closed[0], modes[0])
            }
            return (moved, failure, [])
        }
    }

    /// Why nothing moved, in words of the app.
    static func why(_ error: (any Error)?) -> SafetyError {
        guard let e = error as NSError? else { return .noPermission }
        return switch (e.domain, e.code) {
        // The window was closed without a password.
        case (NSCocoaErrorDomain, NSUserCancelledError), (NSOSStatusErrorDomain, -128), (NSOSStatusErrorDomain, -60006): .noPassword
        default: .of(e)
        }
    }
}
