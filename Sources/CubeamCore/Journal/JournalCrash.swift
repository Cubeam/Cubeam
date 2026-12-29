import Foundation

/// macOS writes a report whenever a program crashes. Of those about Cubeam the journal keeps the few words that tell where it was, so that the fault can be found.
/// The report itself holds much more, names of files among it, and is not touched.
extension Journal {
    /// Every report is told once. `id`: the menu bar has the same with ".menu".
    public func noteCrashes(in w: Workspace, id: String, now: Date = .now) {
        let folder = w.library.appending(path: "Logs/DiagnosticReports"), first = now.addingTimeInterval(-Double(Self.days) * 86_400)
        let names = ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).filter { $0.hasPrefix("Cubeam") && $0.hasSuffix(".ips") }
        guard !names.isEmpty else { return }
        let known = Set(deeds().filter { $0.act == .crashed }.compactMap(\.details?.first))
        for name in names.sorted() {
            guard let data = try? Data(contentsOf: folder.appending(path: name)), let crash = Self.crash(data, of: [id, id + ".menu"]), crash.at >= first, let mark = crash.details?.first, !known.contains(mark) else { continue }
            write(crash)
        }
    }

    /// The first line says whose it is, the rest what was going on.
    static func crash(_ data: Data, of ids: [String]) -> Deed? {
        guard let cut = data.firstIndex(of: 10), let head = json(data[..<cut]), let body = json(data[data.index(after: cut)...]),
              let id = head["bundleID"] as? String, ids.contains(id), let mark = (head["incident_id"] as? String).flatMap(UUID.init), let at = (head["timestamp"] as? String).flatMap(time) else { return nil }
        var d = Deed(.crashed, id.hasSuffix(".menu") ? "CubeamMenu" : "Cubeam", at: at)
        var said = ["report \(mark.uuidString)"]
        if let v = head["app_version"] as? String, let v = PublicApps.version(v) { said.append("version \(v)") }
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
        return frames.prefix(14).compactMap { f in
            guard let i = f["imageIndex"] as? Int, images.indices.contains(i), isWord(images[i]), let at = f["imageOffset"] as? Int else { return nil }
            return "\(images[i])+\(at)"
        }
    }
    private static func isWord(_ s: String) -> Bool { !s.isEmpty && s.utf8.count <= 60 && s.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || "._-".contains($0)) } }
    private static func json(_ d: Data) -> [String: Any]? { try? JSONSerialization.jsonObject(with: d) as? [String: Any] }
    /// "2026-12-26 10:11:12.00 +0500".
    private static func time(_ s: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        for format in ["yyyy-MM-dd HH:mm:ss.SS Z", "yyyy-MM-dd HH:mm:ss Z"] { f.dateFormat = format; if let d = f.date(from: s) { return d } }
        return nil
    }
}
