import Foundation

/// macOS writes a report whenever a program crashes. Of those about Cubeam the journal keeps the few words that tell where it was, so that the fault can be found.
/// The report itself holds much more, names of files among it, and is not touched.
extension Journal {
    /// Every report is told once. `id`: the menu bar has the same with ".menu". `app`: where this Cubeam stands. A copy in another place may carry the same identifier, and its crash is not a crash of this one.
    public func noteCrashes(in w: Workspace, id: String, app: URL, now: Date = .now) {
        let folder = w.library.appending(path: "Logs/DiagnosticReports"), first = max(now.addingTimeInterval(-Double(Self.days) * 86_400), cleared ?? .distantPast)
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).filter { $0.hasPrefix("Cubeam") && $0.hasSuffix(".ips") }
        guard !names.isEmpty else { return }
        let known = Set(deeds().filter { $0.act == .crashed }.compactMap(\.details?.first))
        for name in names.sorted() {
            guard let data = try? Data(contentsOf: folder.appending(path: name)), let crash = Self.crash(data, of: [id, id + ".menu"], at: app), crash.at >= first, let mark = crash.details?.first, !known.contains(mark) else { continue }
            write(crash)
        }
    }

    /// The first line says whose it is, the rest what was going on.
    static func crash(_ data: Data, of ids: [String], at app: URL) -> Deed? {
        guard let cut = data.firstIndex(of: 10), let head = json(data[..<cut]), let body = json(data[data.index(after: cut)...]),
              let id = head["bundleID"] as? String, ids.contains(id), Self.isInside(app, body["procPath"] as? String), let mark = (head["incident_id"] as? String).flatMap(UUID.init), let at = (head["timestamp"] as? String).flatMap(time) else { return nil }
        var d = Deed(.crashed, id.hasSuffix(".menu") ? "CubeamMenu" : "Cubeam", at: at)
        var said = ["report \(mark.uuidString)"]
        d.version = (head["app_version"] as? String).flatMap(PublicApps.version) ?? "?"
        if d.version != "?" { said.append("version \(d.version)") }
        if let e = body["exception"] as? [String: Any] { said.append(["type", "signal"].compactMap { e[$0] as? String }.filter(isWord).joined(separator: " ")) }
        // Swift says in plain words what went wrong. Whatever else stands there may have been put together from anything.
        let words = (body["asi"] as? [String: Any])?.values.flatMap { $0 as? [String] ?? [] } ?? []
        if let why = faults.first(where: { f in words.contains { $0.contains(f) } }) { said.append(why) }
        said += frames(body)
        d.details = said.filter { !$0.isEmpty }
        return d
    }
    private static let faults = ["Index out of range", "Unexpectedly found nil while unwrapping an Optional value", "Unexpectedly found nil while implicitly unwrapping an Optional value", "Array index is out of range",
                                 "Negative Array index is out of range", "Range requires lowerBound <= upperBound", "Dictionary literal contains duplicate keys", "Duplicate values for key", "Not enough bits to represent the passed value",
                                 "Double value cannot be converted to Int", "Division by zero", "Can't remove first element from an empty collection", "Can't remove more items from a collection than it contains",
                                 "String index is out of bounds", "Incorrect actor executor assumption", "Attempted to read an unowned reference", "Simultaneous accesses", "Attempt to insert nil", "unrecognized selector"]

    /// The part of the program that has crashed, from the inside out: "Cubeam+123456" is found again in the source of that version.
    private static func frames(_ body: [String: Any]) -> [String] {
        guard let n = body["faultingThread"] as? Int, let threads = body["threads"] as? [[String: Any]], threads.indices.contains(n), let frames = threads[n]["frames"] as? [[String: Any]] else { return [] }
        let images = (body["usedImages"] as? [[String: Any]] ?? []).map { $0["name"] as? String ?? "?" }
        return JournalFrames.pick(frames.compactMap { f in
            guard let i = f["imageIndex"] as? Int, images.indices.contains(i), isWord(images[i]), let at = f["imageOffset"] as? Int else { return nil }
            return "\(images[i])+\(at)"
        })
    }
    static func isWord(_ s: String) -> Bool { !s.isEmpty && s.utf8.count <= 60 && s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "._-".contains($0)) } }
    private static func json(_ d: Data) -> [String: Any]? { try? JSONSerialization.jsonObject(with: d) as? [String: Any] }
    /// "2026-12-26 10:11:12.00 +0500".
    private static func time(_ s: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        for format in ["yyyy-MM-dd HH:mm:ss.SS Z", "yyyy-MM-dd HH:mm:ss.SSS Z", "yyyy-MM-dd HH:mm:ss Z"] { f.dateFormat = format; if let d = f.date(from: s) { return d } }
        return nil
    }

    /// Whether the program of a report ran from inside this app. macOS leaves the names of people out of its reports: a home is "/Users/USER", a disk "/Volumes/VOLUME", and "*" stands for folders of any names.
    static func isInside(_ app: URL, _ told: String?) -> Bool {
        func parts(_ path: String) -> ArraySlice<Substring> {
            let all = path.split(separator: "/")
            // The same folder has two names: "/var" and "/private/var".
            return all.first == "private" ? all.dropFirst() : all[...]
        }
        func fits(_ told: ArraySlice<Substring>, _ place: ArraySlice<Substring>) -> Bool {
            guard let name = place.first else { return told.first == "Contents" }
            guard let word = told.first else { return false }
            if word == "*" { return place.indices.contains { fits(told.dropFirst(), place[($0 + 1)...]) } }
            return (word == name || word == "USER" || word == "VOLUME") && fits(told.dropFirst(), place.dropFirst())
        }
        return told.map { fits(parts($0), parts(app.path)) } ?? false
    }

    // MARK: Too busy

    /// macOS also writes down a program that kept the processor or the disk busy for minutes, or that hung. Only an administrator may read those of the whole Mac, and nobody is asked for it.
    static func folders(of w: Workspace) -> [URL] {
        let own = w.library.appending(path: "Logs/DiagnosticReports")
        return w.trashOverride == nil ? [own, URL(filePath: "/Library/Logs/DiagnosticReports")] : [own]
    }
    public func noteBusy(in w: Workspace, id: String, app: URL, now: Date = .now) {
        let first = max(now.addingTimeInterval(-Double(Self.days) * 86_400), cleared ?? .distantPast)
        let files = Self.folders(of: w).flatMap { f in
            ((try? FileManager.default.contentsOfDirectory(atPath: f.path)) ?? []).filter { n in n.hasPrefix("Cubeam") && [".diag", ".hang", ".spin"].contains { n.hasSuffix($0) } }.sorted().map { f.appending(path: $0) }
        }
        guard !files.isEmpty else { return }
        let known = Set(deeds().filter { $0.act == .slow }.compactMap(\.details?.first))
        for f in files {
            guard let data = try? Data(contentsOf: f, options: .mappedIfSafe), let d = Self.busy(String(decoding: data.prefix(400_000), as: UTF8.self), of: [id, id + ".menu"], at: app), d.at >= first, let mark = d.details?.first, !known.contains(mark) else { continue }
            write(d)
        }
    }
    /// Its head is "Name:   value", and further down stands what took longest, the outermost first.
    static func busy(_ text: String, of ids: [String], at app: URL) -> Deed? {
        var head: [String: String] = [:], frames: [String] = [], isStack = false
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix("Heaviest stack") { if frames.isEmpty { isStack = true }; continue }
            if isStack {
                if line.isEmpty { break }
                if let m = line.firstMatch(of: /\(([A-Za-z0-9_.-]+) \+ (\d+)\)/) { frames.append("\(m.1)+\(m.2)") }
            } else if let m = line.wholeMatch(of: /([A-Z][A-Za-z\/ ]+):\s+(.+)/), head[String(m.1)] == nil { head[String(m.1)] = String(m.2) }
        }
        guard let id = head["Identifier"], ids.contains(id), isInside(app, head["Path"]), let mark = head["Incident Identifier"].flatMap(UUID.init), let at = head["Date/Time"].flatMap(time) else { return nil }
        var d = Deed(.slow, id.hasSuffix(".menu") ? "CubeamMenu" : "Cubeam", at: at)
        d.version = head["Version"]?.split(separator: " ").first.flatMap { PublicApps.version(String($0)) } ?? "?"
        d.details = ["report \(mark.uuidString)"] + [
            d.version == "?" ? nil : "version \(d.version)", head["Event"],
            head["Duration"].map { "for \($0)" }, head["CPU used"].map { "processor \($0)" }, head["Writes caused"].map { "written \($0)" }].compactMap(\.self).filter { JournalText.plain($0) != nil }
            + JournalFrames.pick(Array(frames.reversed()))
        return d
    }
}
