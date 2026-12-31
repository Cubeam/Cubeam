import Foundation

/// The alphabet of 2026 is younger than what any AI has read, so now and then it slips: "uchun", "köçirish", a Cyrillic letter in a Latin word.
/// Only what is certain is put right. A word is touched when Cubeam's own texts know it, or when it already bears a letter of the new alphabet;
/// names, places, commands and whatever stands in quotes stay as they were written.
enum UzbekSpelling {
    static func mend(_ text: String) -> String {
        var out = "", last = text.startIndex
        let kept = text.matches(of: /«[^»]*»|“[^”]*”|"[^"]*"|`[^`]*`/).map(\.range)
        for m in text.matches(of: /[\p{L}ʼ]+/) where !kept.contains(where: { $0.overlaps(m.range) }) {
            let word = String(m.output)
            guard !isOfPlace(m.range, in: text), let better = mended(word, isFirst: startsSentence(m.range.lowerBound, in: text)), better != word else { continue }
            out += text[last..<m.range.lowerBound] + better
            last = m.range.upperBound
        }
        return out + text[last...]
    }

    /// "~/qorgon/build", "narsa.app", "game_2": a piece of something that is written letter by letter.
    private static func isOfPlace(_ r: Range<String.Index>, in s: String) -> Bool {
        let marks: Set<Character> = ["/", "\\", "_", "~", "@", "#", "."]
        func isLetter(_ i: String.Index) -> Bool { s[i].isLetter || s[i].isNumber }
        if r.lowerBound > s.startIndex {
            let i = s.index(before: r.lowerBound)
            if s[i].isNumber || marks.contains(s[i]) && s[i] != "." || s[i] == "." && i > s.startIndex && !s[s.index(before: i)].isWhitespace { return true }
        }
        guard r.upperBound < s.endIndex else { return false }
        let c = s[r.upperBound], next = s.index(after: r.upperBound)
        return c.isNumber || marks.contains(c) && (c != "." || next < s.endIndex && isLetter(next))
    }
    private static func startsSentence(_ i: String.Index, in s: String) -> Bool {
        guard let before = s[..<i].last(where: { !$0.isWhitespace }) else { return true }
        return ".!?:;".contains(before)
    }

    /// nil: nothing certain can be said about it.
    private static func mended(_ word: String, isFirst: Bool) -> String? {
        let w = latin(word)
        guard let first = w.first, w.dropFirst().allSatisfy({ !$0.isUppercase }) else { return w }
        let small = w.lowercased(), isNew = small.contains { "öğşç".contains($0) }
        // A capital in the middle of a sentence is a name.
        guard first.isLowercase || isFirst || isNew else { return w }
        var s = small
        if s.contains("sh") || s.contains("ch"), isNew || knows(s) { s = s.replacingOccurrences(of: "sh", with: "ş").replacingOccurrences(of: "ch", with: "ç") }
        if let whole = wholes[s] { s = whole } else if let (old, new) = stems.first(where: { s.hasPrefix($0.0) }) { s = new + s.dropFirst(old.count) }
        guard s != small else { return w }
        return first.isUppercase ? s.prefix(1).uppercased() + s.dropFirst() : s
    }

    /// Letters of two alphabets in one word. A word that is Cyrillic throughout is somebody's name.
    private static func latin(_ w: String) -> String {
        guard w.contains(where: { cyrillic[$0] != nil }), w.contains(where: { $0.isLetter && ($0.isASCII || "öğşçÖĞŞÇ".contains($0)) }) else { return w }
        return w.map { cyrillic[$0] ?? String($0) }.joined()
    }
    private static let cyrillic: [Character: String] = {
        var m: [Character: String] = [:]
        for (a, b) in zip("абвгдежзийклмнопрстуфхчшўқғҳэ", ["a", "b", "v", "g", "d", "e", "j", "z", "i", "y", "k", "l", "m", "n", "o", "p", "r", "s", "t", "u", "f", "x", "ç", "ş", "ö", "q", "ğ", "h", "e"]) {
            m[a] = b
            m[Character(String(a).uppercased())] = b.uppercased()
        }
        return m
    }()

    /// With an o or a g these are no words, whatever ending follows. "Ol" and "öl", "oç" and "öç" are two words each, so they are not here.
    private static let stems: [(String, String)] = [
        ("oçir", "öçir"), ("koproq", "köproq"), ("korsat", "körsat"), ("korin", "körin"), ("ornat", "örnat"), ("ozgar", "özgar"), ("yoqol", "yöqol"), ("yoqot", "yöqot"),
        ("qoşimça", "qöşimça"), ("qoşil", "qöşil"), ("toliq", "töliq"), ("togri", "töğri"), ("töğri", "töğri"), ("bogliq", "boğliq"), ("yigil", "yiğil"), ("yigiş", "yiğiş"), ("yigma", "yiğma"), ("boyiça", "böyiça"),
    ]
    private static let wholes = ["boladi": "böladi", "bolmaydi": "bölmaydi", "bolsa": "bölsa", "bolmasa": "bölmasa", "bolgan": "bölgan", "bolib": "bölib", "boliş": "böliş", "bolişi": "bölişi", "kop": "köp", "boş": "böş", "ğaça": "gaça"]

    /// Known by its beginning, as far as past the last "sh" or "ch" in it: endings are many, and no list holds them all.
    private static func knows(_ w: String) -> Bool {
        let c = Array(w)
        guard let i = c.indices.dropLast().last(where: { c[$0 + 1] == "h" && (c[$0] == "s" || c[$0] == "c") }) else { return false }
        let beginning = String(c.prefix(max(i + 2, min(c.count, 5))))
        var (low, high) = (0, words.count)
        while low < high { let middle = (low + high) / 2; if words[middle] < beginning { low = middle + 1 } else { high = middle } }
        return low < words.count && words[low].hasPrefix(beginning)
    }
    /// Every word of Cubeam's own texts that has one of the two letters, and some it never needed, spelled the old way.
    private static let words: [String] = {
        let own = Translations.table.keys.joined(separator: " ").lowercased().split { !$0.isLetter && $0 != "ʼ" }.map(String.init)
        let more = "qança qançalik neça çunki yaxşi yaxşiroq kuçli keyinçalik uçinçi işonç işonçli şart ança ançagina uluş barça faqatgina şunday şunday şubha taşqi yeçim çora uçraydi uçta naçor şaxsiy şoşilinç çiroyli başqa boşqa köçiriş yoziş oliş boriş keliş qoliş turiş beriş yuboriş çiqiş kiriş saqlaş tekşiriş işlatiş oçiş yetiş sotiş toliş uçiriş çeklaş ösiş köriş"
        return Set((own + more.split(separator: " ").map(String.init)).filter { $0.contains("ş") || $0.contains("ç") }
            .map { $0.replacingOccurrences(of: "ş", with: "sh").replacingOccurrences(of: "ç", with: "ch") }).sorted()
    }()
}
