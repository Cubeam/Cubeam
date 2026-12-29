import Foundation

/// One line of the release notes: what has changed, and after a sign who asked for it, with a small joke: "Tekşiriş borişi körinadi ⏳ Bobur kutib çarçagandi".
/// Older versions show the same line as it is, so nothing about the notes themselves may change.
public struct NewsLine: Equatable, Sendable {
    public struct Who: Equatable, Sendable {
        public let sign: Character, name: String, joke: String
        public var act: NewsAct { NewsAct(sign) }
    }
    public let fact: String
    public let who: Who?

    /// Without a sign, or with nothing on one side of it, the whole line is the fact.
    public init(_ line: String) {
        func trimmed(_ s: Substring) -> String { s.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard let at = line.firstIndex(where: \.isSign) else { (fact, who) = (trimmed(line[...]), nil); return }
        let before = trimmed(line[..<at]), after = trimmed(line[line.index(after: at)...])
        guard !before.isEmpty, !after.isEmpty else { (fact, who) = (trimmed(line[...]), nil); return }
        // A name of two words is held together by a no-break space.
        let words = after.split(separator: " ", maxSplits: 1).map(String.init)
        fact = before
        who = Who(sign: line[at], name: words[0], joke: words.count > 1 ? trimmed(words[1][...]) : "")
    }

    /// Those who are named come first, in the order of the notes; the plain lines close the list.
    public static func list(_ notes: [String]) -> [NewsLine] {
        let all = notes.map(NewsLine.init).filter { !$0.fact.isEmpty }
        return all.filter { $0.who != nil } + all.filter { $0.who == nil }
    }

    /// Read aloud as one sentence, without the sign.
    public var spoken: String { who.map { "\(fact), \($0.name) \($0.joke)".trimmingCharacters(in: .whitespaces) } ?? fact }
}

private extension Character {
    /// Shown as a picture. Digits count as emoji too, but only with a mark after them that asks for the picture.
    var isSign: Bool {
        guard let first = unicodeScalars.first?.properties else { return false }
        return first.isEmojiPresentation || first.isEmoji && unicodeScalars.dropFirst().first?.value == 0xFE0F
    }
}
