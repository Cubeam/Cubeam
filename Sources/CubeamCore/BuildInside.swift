import Foundation
import UniformTypeIdentifiers

/// Looks into a folder a tool builds into, for what the next build does not bring back.
/// The folder is known by its name and its neighbours (`ToolParts.isBuildFolder`), and neither says what somebody has put or left there.
public enum BuildInside: String, Codable, Sendable {
    /// An app as it went out: it can be built again, but never as the same build.
    case release
    /// Something of the person's own: git keeps it or does not know it yet, or it was saved there by hand.
    case work
    /// Unity's copy of a scene that was not saved.
    case scene
    /// Not all of it could be looked at, so nobody can say.
    case unread

    public var words: Phrase {
        switch self {
        case .release: "Içida tayyor reliz bor"
        case .work: "Içida saqlangan fayl bor"
        case .scene: "Içida saqlanmagan sahna nusxasi bor"
        case .unread: "Içini töliq tekşirib bölmadi"
        }
    }

    /// nil: all of it is made again by the next build. Anything that gets in the way of the look counts as a find.
    static func look(in folder: URL, home: URL, git: Git?) throws -> BuildInside? {
        guard ToolParts.isBuildFolder(folder) else { return nil }
        // Unity builds a phone app here on the way, and always puts the finished one where the person said, outside this folder.
        let halfway = folder.path + "/Bee/", unread = Unread()
        var found: BuildInside?
        do {
            try Unread.$now.withValue(unread) {
                try TreeWalker.walk(folder) { e in
                    if isRelease(e), folder.lastPathComponent != "Library" || !e.path.hasPrefix(halfway) { found = .release; return .stop }
                    if e.name == "__Backupscenes", e.isDirectory { found = found ?? .scene; return .skipChildren }
                    if e.level == 1, e.isRegularFile, isByHand(e.name) { found = .work }
                    return .go
                }
            }
            if found == .release { return found }
            if try isKnownToGit(folder, home: home, git) { return .work }
        } catch {
            try Task.checkCancellation()
            return found ?? .unread
        }
        return found ?? (unread.count > 0 ? .unread : nil)
    }

    private static func isRelease(_ e: TreeWalker.Entry) -> Bool {
        let name = e.name.lowercased(), ext = (name as NSString).pathExtension
        if e.isDirectory { return ext == "xcarchive" }
        guard e.isRegularFile else { return false }
        switch ext {
        case "aab", "ipa", "dmg", "pkg", "msi": return true
        case "apk": return !name.contains("debug")
        // Without it nobody can read what a published app says when it breaks.
        default: return name == "mapping.txt" && e.path.lowercased().contains("release")
        }
    }

    /// Tools leave no films, tables or archives at the top of such a folder. Plain text they do.
    private static func isByHand(_ name: String) -> Bool {
        guard !name.hasPrefix("."), ToolParts.isPersonal(URL(filePath: "/" + name)) else { return false }
        let ext = (name as NSString).pathExtension.lowercased()
        return ["md", "csv", "rtf"].contains(ext) || UTType(filenameExtension: ext)?.conforms(to: .text) != true
    }

    private static func isKnownToGit(_ folder: URL, home: URL, _ git: Git?) throws -> Bool {
        var at = SafetyGuard.canonical(folder).deletingLastPathComponent()
        let inside = SafetyGuard.canonical(folder).path, parent = at
        // The home folder itself may be a repository of settings, which knows nothing of projects.
        while SafetyGuard.isInside(at, home), !FileManager.default.fileExists(atPath: at.appending(path: ".git").path) { at.deleteLastPathComponent() }
        guard SafetyGuard.isInside(at, home) else { return false }
        guard let git else { throw SafetyError.toolFailed }
        if try !git.run(["ls-files", "-z", "--", inside], in: parent).isEmpty { return true }
        let new = try git.run(["ls-files", "-z", "--others", "--exclude-standard", "--directory", "--no-empty-directory", "--", inside], in: parent)
        return new.split(separator: "\0").contains { !$0.hasSuffix(".DS_Store") }
    }
}
