import Foundation
import Security

/// What its maker has published can be fetched again. That is told by the maker's seal on the file, or by the maker's own list on this disk, never by the name.
enum Published {
    /// An installer that carries the seal of the owner's team: an archive of the kind "xar", with the certificates in its table of contents.
    static func isInstaller(_ path: String, of team: String?) -> Bool {
        guard let team, let f = FileHandle(forReadingAtPath: path) else { return false }
        defer { try? f.close() }
        guard let head = try? f.read(upToCount: 28), head.count == 28, head.prefix(4) == Data("xar!".utf8) else { return false }
        func number(_ at: Range<Int>) -> UInt64 { head[at].reduce(0) { $0 << 8 | UInt64($1) } }
        guard number(8..<16) < 8 << 20, (try? f.seek(toOffset: number(4..<6))) != nil, let packed = try? f.read(upToCount: Int(number(8..<16))), packed.count > 2,
              let table = try? (Data(packed.dropFirst(2)) as NSData).decompressed(using: .zlib), let m = String(decoding: table as Data, as: UTF8.self).firstMatch(of: /<X509Certificate>([^<]+)</),
              let d = Data(base64Encoded: String(m.1), options: .ignoreUnknownCharacters), let c = SecCertificateCreateWithData(nil, d as CFData), let name = SecCertificateCopySubjectSummary(c) as String? else { return false }
        return name.hasPrefix("Developer ID Installer: ") && name.hasSuffix("(\(team))")
    }

    /// A package of Unity's kind, sealed by the maker of the program it lies with. One that somebody packed on their own is sealed for them or not at all.
    static func isPackage(_ path: String, of ids: Set<String>) -> Bool {
        guard let seal = entry("package/.attestation.p7m", of: path) else { return false }
        var decoder: CMSDecoder?, content: CFData?, status = CMSSignerStatus.unsigned
        guard CMSDecoderCreate(&decoder) == errSecSuccess, let decoder, seal.withUnsafeBytes({ CMSDecoderUpdateMessage(decoder, $0.baseAddress!, $0.count) }) == errSecSuccess, CMSDecoderFinalizeMessage(decoder) == errSecSuccess,
              CMSDecoderCopySignerStatus(decoder, 0, SecPolicyCreateBasicX509(), false, &status, nil, nil) == errSecSuccess, status == .valid,
              CMSDecoderCopyContent(decoder, &content) == errSecSuccess, let content, let said = try? JSONSerialization.jsonObject(with: content as Data) as? [String: Any],
              let name = said["packageName"] as? String, let version = said["packageVersion"] as? String, let channel = said["publishingChannel"] as? String, channel.count > 3 else { return false }
        return (path as NSString).lastPathComponent == "\(name)-\(version).tgz" && ids.contains { $0.split(separator: ".").dropFirst().first?.hasPrefix(channel) ?? false }
    }

    /// A plug-in of a JetBrains editor that the maker's own list names, in this version of the editor or in one beside it: it lies in the public shop, and nothing in it was changed since.
    /// The list of plug-ins fetched when an editor moves to a new version is no proof: one written at home is put on it as well, when the new version cannot run it.
    static func isInShop(_ folder: String) -> Bool {
        let all = (folder as NSString).deletingLastPathComponent as NSString
        let editor = all.deletingLastPathComponent as NSString, versions = editor.deletingLastPathComponent, list = "/updatedBrokenPlugins.db"
        guard all.lastPathComponent == "plugins", FileManager.default.fileExists(atPath: (editor as String) + list) else { return false }
        for jar in ((try? FileManager.default.contentsOfDirectory(atPath: folder + "/lib")) ?? []).filter({ $0.hasSuffix(".jar") }).sorted().prefix(80) {
            guard let d = entry("META-INF/plugin.xml", of: folder + "/lib/" + jar), let m = String(decoding: d, as: UTF8.self).firstMatch(of: /<id>\s*([^<\s][^<]*?)\s*<\/id>/) else { continue }
            let id = Array(m.1.utf8), entry = Data([UInt8(id.count >> 8 & 255), UInt8(id.count & 255)] + id)
            // Every name in the list stands behind its length.
            return Gallery.isUntouched(folder) && ([editor.lastPathComponent] + ((try? FileManager.default.contentsOfDirectory(atPath: versions)) ?? [])).contains { FileManager.default.contents(atPath: versions + "/" + $0 + list)?.range(of: entry) != nil }
        }
        return false
    }

    private static func entry(_ name: String, of archive: String) -> Data? {
        let p = Process(), pipe = Pipe()
        p.executableURL = URL(filePath: "/usr/bin/tar"); p.arguments = ["-xOqf", archive, name]
        p.standardOutput = pipe; p.standardError = FileHandle.nullDevice; p.standardInput = FileHandle.nullDevice
        guard (try? p.run()) != nil else { return nil }
        let d = pipe.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
        return d.isEmpty ? nil : d
    }
}
