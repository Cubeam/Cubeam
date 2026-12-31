import Darwin
import Foundation

/// An app that was seen going into the Trash, and which one it is, whatever its name there.
public struct ThrownApp: Codable, Sendable, Equatable, Hashable, Identifiable {
    /// Its inner name in small letters.
    public let id: String
    /// As it was called in the folder for apps.
    public let name: String
    /// Where it was, and where it lies in the Trash.
    public let from: String, to: String
    public let mark: FileMark
    public let at: Date
    public init(id: String, name: String, from: String, to: String, mark: FileMark, at: Date) { self.id = id; self.name = name; self.from = from; self.to = to; self.mark = mark; self.at = at }
}

/// Holds every app in the folders for apps by the hand, so that it knows where one goes. macOS says when something moves: nothing is looked at in between, and no permission is needed.
/// A name proves nothing here. An app that was swapped for its new version is reported by macOS as deleted while it still lies somewhere, so after each word all of them are looked at again.
public final class AppWatch: @unchecked Sendable {
    public struct News: Sendable, Equatable {
        public var thrown: [ThrownApp] = []
        /// Out of the Trash again, wherever to.
        public var returned: [ThrownApp] = []
        /// Gone from the Trash for good.
        public var erased: [ThrownApp] = []
        /// In a folder for apps now and not before: installed, updated or put back.
        public var came: [Found] = []
        var isEmpty: Bool { thrown.isEmpty && returned.isEmpty && erased.isEmpty && came.isEmpty }
    }
    public struct Found: Sendable, Equatable {
        public let id: String, path: String, mark: FileMark
        public init(id: String, path: String, mark: FileMark) { self.id = id; self.path = path; self.mark = mark }
    }
    private struct Held { let source: any DispatchSourceFileSystemObject, fd: Int32, id: String; var from: String, thrown: ThrownApp? = nil }

    private let queue = DispatchQueue(label: "app.watch", qos: .utility), folders: [String], trash: String, told: @Sendable (News) -> Void
    private var apps: [FileMark: Held] = [:], places: [String: (source: any DispatchSourceFileSystemObject, mark: FileMark)] = [:], isDue = false, isOver = false
    /// Apps that are being copied here at this moment and have no inner name yet. The folder says nothing when they are complete, so they are looked at a few times more.
    private var unnamed = 0, tries = 0

    /// `told` is called on a queue of its own.
    public init(_ w: Workspace, told: @escaping @Sendable (News) -> Void) {
        folders = w.applicationFolders.map(\.path)
        trash = Self.trash(of: w)
        self.told = told
        queue.sync { _ = look() }
    }
    /// Spelled as macOS spells the place of an open file.
    static func trash(of w: Workspace) -> String { Workspace.real(w.trashOverride ?? w.home.appending(path: ".Trash")).path + "/" }
    public func stop() {
        queue.sync {
            isOver = true
            apps.values.forEach { $0.source.cancel() }; places.values.forEach { $0.source.cancel() }
            apps = [:]; places = [:]
        }
    }
    deinit { apps.values.forEach { $0.source.cancel() }; places.values.forEach { $0.source.cancel() } }

    /// Those in the folders for apps now, by their inner name.
    public var here: [Found] { queue.sync { apps.compactMap { mark, held in folders.contains { held.from.hasPrefix($0 + "/") } && held.thrown == nil ? Found(id: held.id, path: held.from, mark: mark) : nil } } }

    /// Words of macOS come in heaps and in any order, so all that belong together are waited for.
    private func heard() {
        guard !isDue, !isOver else { return }
        isDue = true
        queue.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self, !isOver else { return }
            isDue = false
            tries = 0
            tell()
        }
    }
    private func tell() {
        let news = look()
        if !news.isEmpty { told(news) }
        guard unnamed > 0, tries < 6 else { return }
        tries += 1
        queue.asyncAfter(deadline: .now() + 3 * pow(2, Double(tries))) { [weak self] in if let self, !isOver, !isDue { tell() } }
    }

    private func look() -> News {
        var news = News()
        for (mark, held) in apps {
            let place = Self.place(held.fd, mark)
            if let place, place.hasPrefix(trash) {
                guard held.thrown == nil else { continue }
                let t = ThrownApp(id: held.id, name: ((held.from as NSString).lastPathComponent as NSString).deletingPathExtension, from: held.from, to: place, mark: mark, at: .now)
                apps[mark]?.thrown = t
                news.thrown.append(t)
            } else if let place {
                if let t = held.thrown { news.returned.append(t); apps[mark]?.thrown = nil }
                apps[mark]?.from = place
            } else {
                if let t = held.thrown { news.erased.append(t) }
                held.source.cancel()
                apps[mark] = nil
            }
        }
        // Those thrown away together are told in the order of their names, not in one of chance.
        news.thrown.sort { $0.name < $1.name }
        watchPlaces()
        for app in found() where apps[app.mark] == nil {
            guard let (source, fd) = watch(app.path, [.rename, .delete]) else { continue }
            apps[app.mark] = Held(source: source, fd: fd, id: app.id, from: app.path)
            news.came.append(app)
        }
        return news
    }

    /// Where the thing itself is now. nil when it is gone for good.
    private static func place(_ fd: Int32, _ mark: FileMark) -> String? {
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN))
        guard fcntl(fd, F_GETPATH, &buffer) == 0 else { return nil }
        let path = String(decoding: buffer.prefix { $0 != 0 }.map(UInt8.init(bitPattern:)), as: UTF8.self)
        return FileMark(URL(filePath: path)) == mark ? path : nil
    }

    /// The folders for apps, and those a vendor keeps its apps in.
    private func watchPlaces() {
        let inner = folders.flatMap { f in Self.names(f).filter { !$0.hasPrefix(".") && !$0.hasSuffix(".app") }.map { f + "/" + $0 } }.filter { p in var st = stat(); return lstat(p, &st) == 0 && st.st_mode & S_IFMT == S_IFDIR }
        let all = Set(folders + inner)
        for (path, held) in places where !all.contains(path) || FileMark(URL(filePath: path)) != held.mark { held.source.cancel(); places[path] = nil }
        for path in all where places[path] == nil {
            guard let mark = FileMark(URL(filePath: path)), let (source, _) = watch(path, [.write, .rename, .delete]) else { continue }
            places[path] = (source, mark)
        }
    }
    private func found() -> [Found] {
        unnamed = 0
        return places.keys.flatMap { f in Self.names(f).filter { $0.hasSuffix(".app") }.map { f + "/" + $0 } }.compactMap { path in
            let url = URL(filePath: path)
            var st = stat()
            // Safari is only a link here.
            guard lstat(path, &st) == 0, st.st_mode & S_IFMT == S_IFDIR, let mark = FileMark(url) else { return nil }
            if let known = apps[mark] { return Found(id: known.id, path: path, mark: mark) }
            guard let id = AppScanner.bundleID(url) else { unnamed += 1; return nil }
            return Found(id: id.lowercased(), path: path, mark: mark)
        }
    }
    private static func names(_ folder: String) -> [String] { (try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? [] }

    private func watch(_ path: String, _ what: DispatchSource.FileSystemEvent) -> (any DispatchSourceFileSystemObject, Int32)? {
        let fd = open(path, O_EVTONLY | O_CLOEXEC)
        guard fd >= 0 else { return nil }
        let s = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: what, queue: queue)
        s.setEventHandler { [weak self] in self?.heard() }
        s.setCancelHandler { close(fd) }
        s.resume()
        return (s, fd)
    }
}
