import Foundation

/// Names as makers give them ("com.maker.app.helper") and what can be told from them alone.
enum InnerName {
    private static func words(_ s: String) -> Set<String> { Set(s.split(separator: " ").map(String.init)) }
    static let helpers = words("helper gpu renderer plugin installer shipit launcher agent updater autoupdater menu networking service daemon extension safari binarycookies alerts framework xpc xpcservice login loginitem loginhelper crashpad handler autoupdate privileged tool wake system sparkle widget widgets share quicklook finder findersync intents notificationservice sharemenu")
    /// Begin the names of many makers, so they say nothing about whose it is.
    static let hosts = words("com.github io.github com.gitlab io.gitlab com.electron com.electronjs com.todesktop net.sourceforge com.googlecode com.install4j com.yourcompany com.example com.company com.wails com.webcatalog org.chromium uk.co jp.co co.uk com.apple icloud.com org.gnu org.kde net.java com.oracle org.cocoapods com.unity unity.defaultcompany")
    static let tops = words("com org net io me de ru uz us co app dev company info cx ai fr jp uk eu ch at nl se cc tv so md to fm im is it pl xyz tech software studio art pro live homebrew edu gov cz br ca au in kr cn tw es pt no fi dk be ie il ua kz by abnerworks games ws gg sh works tools design space one team online cloud systems digital media group unity")
    static let editions = words("beta nightly canary dev alpha preview snapshot insiders edge ce ee pro lite express origin for stable eap global intl cn teams professional readonly isolated next staging debug test trial free setapp mas enterprise community")
    static let common = helpers.union(words("cache caches data app apps settings config desktop mac macos client browser electron emulator storage network logs log temp tmp test main core server shared common default support local java python node web store files file media home user users update downloads documents music photos"))
    private static let endings = words("json js txt log db lock yml toml sh conf cfg ips diag framework component driver bundle app kext zip dmg pkg sock tmp py md xml html dat bin asar node dylib")

    /// Only letters and digits, small: "Fake-App 2" and "fakeapp2" are one name.
    static func plain(_ s: String) -> String {
        var out = String.UnicodeScalarView()
        for c in s.lowercased().unicodeScalars where c == "_" || c.properties.isAlphabetic && !c.properties.generalCategory.isMark || c.properties.numericType != nil { out.append(c) }
        return String(out)
    }

    /// What Safari's engine keeps for an app that is not Apple's ("com.apple.WebKit.GPU+com.maker.app"): the app's, though the name begins like one of macOS's own.
    static func isOfEngine(_ name: String) -> Bool {
        let n = name.lowercased()
        guard n.hasPrefix("com.apple.webkit."), let plus = n.firstIndex(of: "+") else { return false }
        let app = n[n.index(after: plus)...]; return !app.isEmpty && !app.hasPrefix("com.apple.")
    }

    /// The inner name in the name of a file: "2BUA8C4S2C.com.maker.app.plist" is about com.maker.app.
    /// `isKnown`: whether an app goes by this name. "com.maker.neo.RunCat" ends like the six signs macOS adds to some files, and is all name.
    static func core(_ file: String, isKnown: (String) -> Bool = { _ in false }) -> String {
        var s = Substring(file)
        // What the parts of Safari's engine keep for one app: "com.apple.WebKit.GPU+com.maker.app".
        if s.hasPrefix("com.apple.WebKit."), let plus = s.firstIndex(of: "+") { s = s[s.index(after: plus)...] }
        for end in [".plist", ".savedState", ".binarycookies"] where s.hasSuffix(end) { s = s.dropLast(end.count) }
        func tail() -> Substring? { s.lastIndex(of: ".").map { s[s.index(after: $0)...] } }
        if let t = tail(), isMachine(t) { s = s.dropLast(37) }
        func bare(_ s: Substring) -> String {
            var s = s
            for _ in 0..<2 {
                if s.hasPrefix("group.") { s = s.dropFirst(6) }
                let u = Array(s.utf8.prefix(11))
                if u.count == 11, u[10] == 46, u[..<10].allSatisfy({ isCapital($0) || isDigit($0) }) { s = s.dropFirst(11) }
            }
            return s.lowercased()
        }
        if s.utf8.count(where: { $0 == 46 }) > 2, let t = tail(), t.utf8.count == 6, t.utf8.allSatisfy({ isLetter($0) || isDigit($0) }), t.utf8.contains(where: { isCapital($0) || isDigit($0) }) {
            let whole = bare(s); if isKnown(whole) { return whole }
            s = s.dropLast(7)
        }
        return bare(s)
    }
    static func isCapital(_ c: UInt8) -> Bool { c >= 65 && c <= 90 }
    static func isDigit(_ c: UInt8) -> Bool { c >= 48 && c <= 57 }
    static func isLetter(_ c: UInt8) -> Bool { isCapital(c) || c >= 97 && c <= 122 }
    /// The number macOS gives a Mac or a sitting: 8 signs, a dash, 27 more.
    static func isMachine(_ s: Substring) -> Bool {
        let u = Array(s.utf8); func hex(_ c: UInt8) -> Bool { isDigit(c) || c >= 65 && c <= 70 }
        return u.count == 36 && u[..<8].allSatisfy(hex) && u[8] == 45 && u[9...].allSatisfy { hex($0) || $0 == 45 }
    }

    static func maker(_ id: String) -> String {
        let p = id.split(separator: ".", omittingEmptySubsequences: false), m = p.prefix(2).joined(separator: ".")
        return hosts.contains(m) ? p.prefix(3).joined(separator: ".") : m
    }

    /// "com.maker.app": at least three words, all in small letters.
    static func isInner(_ s: String) -> Bool {
        let p = s.utf8.split(separator: 46, omittingEmptySubsequences: false)
        guard p.count >= 3, let a = p.first, let c = a.first, c >= 97 && c <= 122 else { return false }
        func small(_ c: UInt8) -> Bool { c >= 97 && c <= 122 || isDigit(c) || c == 45 }
        return a.allSatisfy(small) && p.dropFirst().allSatisfy { !$0.isEmpty && $0.allSatisfy { small($0) || $0 == 95 || $0 == 32 } }
    }
    /// The same with two words and digits in front allowed.
    static func isLoose(_ s: String) -> Bool {
        let p = s.utf8.split(separator: 46, omittingEmptySubsequences: false)
        func small(_ c: UInt8) -> Bool { c >= 97 && c <= 122 || isDigit(c) || c == 45 || c == 95 }
        return p.count >= 2 && !p[0].isEmpty && p[0].allSatisfy(small) && p.dropFirst().allSatisfy { !$0.isEmpty && $0.allSatisfy { small($0) || $0 == 32 } }
    }
    static func isFile(_ s: String) -> Bool {
        guard let dot = s.lastIndex(of: ".") else { return false }
        let end = String(s[s.index(after: dot)...]); return endings.contains(end) || end.hasPrefix("sqlite") && end.dropFirst(6).allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" }
    }

    static func isHelper(_ s: String) -> Bool {
        s.split(separator: ".", omittingEmptySubsequences: false).allSatisfy { x in
            let u = Array(x.utf8)
            if helpers.contains(String(x)) || u.count >= 6 && u.allSatisfy({ isDigit($0) || $0 >= 97 && $0 <= 102 }) || !u.isEmpty && u.allSatisfy(isDigit) || u.count > 1 && u[0] == 118 && u[1...].allSatisfy(isDigit) { return true }
            return ["helper", "updater", "installer", "launcher", "agent", "service", "extension", "daemon"].contains { x.hasSuffix($0) || x.hasPrefix($0) }
        }
    }
}

private extension Unicode.GeneralCategory {
    var isMark: Bool { self == .nonspacingMark || self == .spacingMark || self == .enclosingMark }
}
