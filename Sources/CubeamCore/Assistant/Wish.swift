import Foundation

/// What a question wants to know, told by its words alone. Most questions about a Mac are a few old ones in many dresses,
/// and those Cubeam answers from its own figures: at once, for nothing, and with nothing leaving the Mac.
public enum Wish: Sendable, Equatable {
    case slow, heat, battery, internet
    /// How much is free, and until when.
    case room
    /// Where the room went lately.
    case grew
    /// Who holds most of it.
    case holders
    /// How much one thing takes.
    case much(String)
    /// So many bytes are wanted, or simply more room.
    case need(Int64?)
    /// May it go, or what is it. Empty when they pointed at something Cubeam cannot see.
    case may(String)
    /// Whose it is: a place, or the name of a folder. Empty when they only pointed at it.
    case whose(String)
    case apps, projects, copies, files
    case hello, thanks, abilities

    /// nil when it takes judgement or knowledge of the world.
    public static func of(_ sentence: String) -> Wish? {
        // A place is said letter by letter, with all its spaces.
        if let (place, rest) = Ear.place(in: sentence) {
            let e = Ear(rest)
            return e.takes || e.asksAmount ? .much((place as NSString).lastPathComponent) : .whose(place)
        }
        let e = Ear(sentence)
        guard !e.words.isEmpty, e.words.count <= 24 else { return nil }
        if e.words.allSatisfy(Ear.manners.contains) { return e.has(Ear.thanking) ? .thanks : e.has(Ear.greeting) ? .hello : nil }
        if e.isAboutMe { return .abilities }
        // One thing or the other, this in place of that: somebody has to weigh it.
        if e.has(["yoki", "ili", "or", "orniga", "vmesto", "instead", "olaymi", "olsammi", "buy"]) || e.starts(["kupit", "sotib"]) { return nil }

        // "Who deleted my photos", "delete all but my photos": what is named is not what is to go.
        if e.removes, e.has(["kim", "kto", "who"]) || e.spares { return nil }

        let name = e.name, isNamed = !name.isEmpty, removes = e.removes
        if e.asksWhose { return .whose(name) }
        let why = e.has(["nega", "nimaga", "nechun", "pochemu", "why"]), how = e.isHow
        if e.has(["internet", "internetim", "internetni", "wifi", "vayfay", "inet", "network"]) || e.says("wi", "fi") {
            return isNamed || removes ? nil : .internet
        }
        if !removes {
            if e.starts(["batare", "batar", "batter", "zaryad", "akkum", "quvvat"]) { return .battery }
            if e.starts(["qizib", "qizidi", "qiziy", "qizigan", "qizish", "isib", "isiy", "ventilyat", "shovqin", "kuler", "gree", "nagre", "goryach", "peregre", "shumit", "overheat"]) || e.has(["hot", "heat", "heating", "fan", "fans", "loud"]) { return .heat }
            if !e.isOfRoom, e.starts(SmartQuery.stuck + ["sekin", "osil", "tormoz", "medlen", "zavis", "glyuch", "tupit", "slow", "freez", "froze", "tezlash", "tezlat", "tezroq", "uskor", "bistree", "faster", "laggy"])
                || e.has(["lag", "lags", "stuck", "hangs", "ram", "cpu"]) || e.starts(["operativ", "protsess", "processor"]) { return .slow }
        }

        // macOS says how much it lacks, never how much an update really takes.
        if e.isUpdate, e.isOfRoom || e.amount != nil, e.denies || e.starts(["yetma", "kerak", "nujn", "nuje", "need", "xvat"]) { return .need(max(e.amount ?? 0, RoomGoal.update)) }
        let amount = e.amount, takes = e.takes, isFull = e.isFull, asksAmount = e.asksAmount
        let wants = e.starts(["kerak", "nujn", "nuje", "need", "bosha", "osvobo", "siga", "yetadi", "yetarmi", "xvatit", "fit"]) || e.has(["nado", "ochib", "och", "enough", "free", "clear"]) || e.plansToPut
        if let amount, wants, !why { return .need(amount) }

        if removes {
            if isNamed { return .may(name) }
            // "What nobody opened for a month": of these Cubeam has a list, of anything else that is old it has not.
            if e.saysHowLong, !e.asksWhat { return e.isOfProjects ? .projects : e.isOfApps ? .apps : nil }
            // "What can I delete" names nothing, "can I delete this" points at something.
            return e.points && !e.asksWhat || e.has(["uni", "buni", "shuni", "ularni"]) ? .may("") : .need(nil)
        }
        if e.isWhat, isNamed, !how { return e.has(SmartQuery.folderWords) ? .whose(name) : .may(name) }
        if isNamed, takes || asksAmount, !how { return .much(name) }

        // From here on everything is about the whole Mac, or about one kind of file on it.
        guard !isNamed || e.points || e.namesOnlyKinds else { return nil }
        let isOfRoom = e.isOfRoom || amount != nil
        if e.has(["qachon", "kogda", "when"]), isFull || e.starts(["tol", "tugay"]) { return .room }
        if isOfRoom, e.has(["qayerga", "qayoqqa", "qaerga", "qayga", "kuda", "where"]) || e.starts(["toldir", "filled", "yoqol", "kamay", "propal", "disappear", "ischez"]) || (why && (isFull || !takes)) { return .grew }
        if e.starts(["dublikat", "duplicat", "dubl", "odinakov", "takrorlan"]) || e.says("bir", "xil") || e.has(["identical"]) { return .copies }
        if e.isOfProjects { return how ? nil : .projects }
        let isLarge = e.starts(["katta", "bolsh", "krupn", "tyajel", "larg", "big", "huge", "ogir", "ulkan", "heav"])
        if e.isOfApps {
            return e.starts(["keraksiz", "nenuj", "unused", "useless", "ishlatilma", "ishlatma", "ochilma", "ochma", "eski", "star", "neispolz", "old"]) || (e.starts(["kerak", "nujn", "ispolz", "polzu", "need", "use"]) && e.denies) ? .apps : nil
        }
        if isLarge, e.starts(["fayl", "file"] + Ear.kinds) { return .files }
        guard !isNamed || e.points else { return nil }
        if asksAmount, isOfRoom || isFull || e.starts(["bosh", "svobodn", "ostal", "qoldi"]) || e.has(["left", "free"]) { return .room }
        if takes || (isLarge && e.starts(["narsa", "vesh", "thing"])) { return .holders }
        if isOfRoom, isFull || wants || e.denies || e.starts(["yetma", "kam"]) { return .need(nil) }
        return nil
    }

    /// "What is X, does anything break without it?" Cubeam can weigh X, but only somebody who knows the world can explain it.
    public static func wantsWords(_ sentence: String) -> Bool {
        let e = Ear(sentence)
        guard case .may(let name)? = of(sentence), !name.isEmpty else { return false }
        return e.isWhat || e.has(["nima"]) || e.says("chto", "takoe") || e.says("what", "is") || e.starts(Ear.breaking)
    }

    /// Behind it stands something they are about to do, and what that takes only somebody who knows the world can think through.
    /// Cubeam has an answer of its own, for whoever has no AI.
    public static func wantsThought(_ sentence: String) -> Bool {
        let e = Ear(sentence)
        return switch of(sentence) {
        case .need(.some): true
        // "Clean my Mac" is a job for Cubeam. "The disk is full" wants a way out.
        case .need(nil): e.tellsMore || !e.asksWhat && (e.isFull || e.denies || e.starts(["yetma"]))
        case .room, .grew, .holders, .files, .apps, .much, .projects: e.tellsMore || e.asksCounsel || e.removes && e.saysHowLong
        case .slow, .heat, .battery: e.asksCounsel
        // Something is to go so that there is room, and it is not a thing that may go: the room is what they are after.
        case .may(let name): !name.isEmpty && (e.reduces || e.opensRoom)
        default: false
        }
    }

    /// Whether the question goes to the AI where there is one. `followsAI`: the answer on the screen is the AI's, so only it knows what "it" is.
    public static func isDeep(_ sentence: String, _ wish: Wish?, disk: DiskSpace?, followsAI: Bool = false) -> Bool {
        guard let wish else { return true }
        if followsAI, wish == .may("") || wish == .whose("") { return true }
        if wantsWords(sentence) { return true }
        guard wantsThought(sentence) else { return false }
        // Where there is room enough already nobody has to think, unless it fails all the same: then the room is not why.
        return !(wish.goal(on: disk) != nil && wish.lists(disk: disk).isEmpty) || Ear(sentence).fails
    }
    /// Whether an amount can follow from it: a figure, a plan, something to put there. "The disk is full" says none of these,
    /// and "leave my videos alone" after it still says none. `earlier`: what was asked before in this conversation.
    public static func takesGoal(_ sentence: String, after earlier: [String] = []) -> Bool {
        func told(_ s: String) -> Bool? {
            let e = Ear(s)
            if e.amount != nil || e.tellsMore { return true }
            return switch of(s) { case .need(.some): true; case .need(nil), .room, .grew, .holders, .files, .apps, .projects: false; default: nil }
        }
        return earlier.contains { told($0) == true } || told(sentence) ?? !earlier.contains { told($0) == false }
    }
    /// One thing meant and not named: "uni keyin o'chirsam bo'ladimi". Several are "ularni", and those the AI may have listed itself.
    public static func pointsBack(_ sentence: String) -> Bool {
        let e = Ear(sentence)
        return e.has(["uni", "buni", "shuni", "ego", "eyo", "yego", "it"]) && e.name.isEmpty
    }
    /// What grew lately bears on it. Otherwise the AI is not told, and does not tell.
    public static func isAboutGrowth(_ sentence: String) -> Bool {
        let e = Ear(sentence)
        return [.grew, .room].contains(of(sentence)) || e.isFull && e.amount == nil && !e.starts(["batar", "zaryad", "akkum", "quvvat"])
            || e.starts(["qaytar", "qaytma", "tolma", "takrorlanm", "kopay", "kattalash", "osyap", "osdi", "osib", "rastet", "rasti", "viros", "uvelich", "povtor", "grow", "grew", "increas", "refill"]) || e.has(["again", "opyat", "snova"]) && e.isOfRoom
    }

    /// "20 GB more" is said beside what was asked before, and so is "may it go".
    public func after(_ before: Wish?, _ sentence: String) -> Wish {
        if self == .may(""), Ear(sentence).points {
            switch before { case .much(let name)?, .may(let name)?, .whose(let name)?: return .may(name); default: return self }
        }
        guard case .need(let more?) = self, case .need(let had?) = before, Ear(sentence).has(["yana", "ustiga", "esho", "eshche", "esce", "more", "another"]) else { return self }
        return .need(had + more)
    }
    /// What should be free in the end. nil when it is not about room, or there is plenty.
    public func goal(on disk: DiskSpace?) -> RoomGoal? {
        if let disk, case .need(let want) = self { RoomGoal.of(want, disk) } else { nil }
    }

    /// Lists that have to be read before there is an answer.
    public func lists(disk: DiskSpace?) -> [MacFacts.Topic] {
        switch self {
        // There is room for it already, so nothing has to be looked for.
        case .need(.some) where disk.flatMap { d in goal(on: d).map { d.free >= $0.whole } } ?? false: []
        case .need: [.junk, .agents, .developer, .large, .apps]
        case .may(let name): name.isEmpty || Finding.isSystem(name) ? [] : [.junk, .agents, .developer, .large, .apps]
        case .apps: [.apps]
        case .projects: [.agents]
        case .files: [.large]
        default: []
        }
    }
    /// Asks how the Mac is doing at this moment.
    public var isAboutNow: Bool { [.slow, .heat, .battery].contains(self) }
}

/// The sentence in one spelling, and what can be heard in it.
private struct Ear {
    let words: [String]
    private let raw: [String]

    init(_ sentence: String) {
        // "50gb" stays one word here; amounts are read by the search, which knows them all.
        raw = sentence.split(whereSeparator: { $0.isWhitespace || $0 == "," || $0 == ";" || $0 == "?" || $0 == "!" }).map { $0.trimmingCharacters(in: .punctuationCharacters) }.filter { !$0.isEmpty }
        words = raw.map { let w = SmartQuery.fold($0); return Self.spoken[w] ?? w }
        self.sentence = sentence
    }
    private let sentence: String
    /// Written the way it is said.
    private static let spoken = ["nma": "nima", "nmaga": "nimaga", "nmani": "nimani", "nmalar": "nimalar", "kere": "kerak", "kerek": "kerak", "kera": "kerak", "manga": "menga", "sanga": "senga", "uyin": "oyin", "uyinga": "oyinga", "yuq": "yoq", "juy": "joy", "bervor": "ber", "qib": "qilib", "qip": "qilib", "sho": "chto", "nujna": "nujno"]

    func has(_ any: Set<String>) -> Bool { words.contains(where: any.contains) }
    func starts(_ any: [String]) -> Bool { words.contains { w in any.contains { w.hasPrefix($0) } } }
    func says(_ a: String, _ b: String) -> Bool { zip(words, words.dropFirst()).contains { $0 == a && $1.hasPrefix(b) } }

    static let greeting: Set<String> = ["salom", "assalomu", "alaykum", "assalom", "privet", "zdravstvuyte", "zdravstvuy", "hi", "hello", "hey", "qalaysan", "qalaysiz", "qale"]
    static let thanking: Set<String> = ["rahmat", "raxmat", "tashakkur", "spasibo", "blagodaryu", "thanks", "thank", "thx"]
    static let manners = greeting.union(thanking).union(["katta", "kottakon", "sizga", "senga", "sizlarga", "bolshoe", "ogromnoe", "you", "very", "much", "so", "va", "dobriy", "den", "yaxshimisiz", "yaxshimisan"])

    /// "Kimniki", "qaysi ilovaniki", "чья это папка", "which app made it".
    var asksWhose: Bool {
        if has(["nimaniki", "kimniki", "qaysiniki", "ilovaniki", "dasturniki", "programmaniki", "chey", "chya", "whose", "belong", "belongs"]) || starts(["nimanik", "kimnik", "ilovanik", "dasturnik", "prinadlej", "otnosit"]) { return true }
        // "Чьё" sounds like "чё", which is only "what".
        if has(["chyo", "che", "chi"]), has(SmartQuery.folderWords) || starts(["fayl"]) { return true }
        if says("what", "app") || says("which", "app") || says("what", "program") || says("which", "program") { return has(["made", "created", "creates", "makes", "owns", "from", "left"]) }
        if says("kakoy", "program") || says("kakoe", "prilojen") || says("kakogo", "prilojen") || says("kakaya", "program") { return has(SmartQuery.folderWords) || has(["ot", "sozdala", "sozdalo"]) }
        return false
    }
    private static let places = ["~/", "file:///", "Library/", "/Users/", "/Library/", "/Applications/", "/private/", "/var/", "/tmp/", "/opt/", "/usr/", "/System/", "/Volumes/"]
    /// A place written out, and the sentence without it. In quotes it is taken as it stands; otherwise the words of the question are cut off its end.
    static func place(in sentence: String) -> (String, String)? {
        for (open, close) in [("«", "»"), ("\"", "\""), ("“", "”"), ("'", "'"), ("`", "`")] {
            guard let a = sentence.range(of: open), let b = sentence.range(of: close, range: a.upperBound..<sentence.endIndex) else { continue }
            let inside = String(sentence[a.upperBound..<b.lowerBound])
            if places.contains(where: inside.hasPrefix) { return (inside, String(sentence[..<a.lowerBound]) + " " + String(sentence[b.upperBound...])) }
        }
        guard let start = places.compactMap({ p in sentence.range(of: p).flatMap { r in r.lowerBound == sentence.startIndex || sentence[sentence.index(before: r.lowerBound)].isWhitespace ? r.lowerBound : nil } }).min() else { return nil }
        var words = sentence[start...].replacingOccurrences(of: "\\ ", with: "\u{1}").split(separator: " ").map { $0.replacingOccurrences(of: "\u{1}", with: " ") }, rest: [String] = []
        // "Application Support/Foo nimaniki, öçirsam böladimi?"
        while let last = words.last, words.count > 1, !last.contains("/") {
            let w = Ear(last)
            guard w.name.isEmpty || w.asksWhose || w.removes else { break }
            rest.insert(words.removeLast(), at: 0)
        }
        let path = words.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " ?!,;"))
        return (path.count > 2 && path.hasSuffix("/") ? String(path.dropLast()) : path, sentence[..<start] + " " + rest.joined(separator: " "))
    }

    var isAboutMe: Bool {
        says("nima", "qila") && starts(["olas", "olasiz", "bilas"]) || says("nima", "qilas") || says("nimalar", "qil") || says("nimalarni", "qil") || (starts(["umee"]) && starts(["chto"])) || (says("you", "do") && says("can", "you"))
            || has(["kimsan", "kimsiz"]) || (says("who", "are") && has(["you"]))
    }
    /// "How do I", not "how much".
    var isHow: Bool {
        has(["qanday", "qanaqa", "qandoq", "kak"]) || words.enumerated().contains { i, w in w == "how" && !(i + 1 < words.count && ["much", "big", "many", "full", "large"].contains(words[i + 1])) }
    }
    var removes: Bool {
        reduces || words.contains { w in SmartQuery.removal.subtracting(Self.unclear).contains(w) || ["ochir", "tozala", "udal", "delet", "remov", "eras", "uninstal", "ochist", "steret", "clean"].contains { w.hasPrefix($0) } }
    }
    /// "Make it less": of a thing that is only asked for when something of it is to go.
    var reduces: Bool { starts(["kamaytir", "qisqartir", "kichrayt", "umenshi", "umensha", "sokrat", "reduc", "shrink"]) }
    /// "…and make room", beside the thing that is to go.
    var opensRoom: Bool { isOfRoom && has(["och", "oching", "ochib", "ochsam", "ochsak", "ochmoqchiman", "ochish", "osvobodi", "osvobodit", "free", "make", "boshat", "boshatib"]) }
    var isOfProjects: Bool { starts(["loyiha", "proekt", "project", "worktree", "vorktri", "vorktre"]) }
    var isOfApps: Bool { starts(["ilova", "dastur", "programm", "prilojen", "applic"]) || has(["app", "apps"]) }
    /// Something of it is to stay.
    var spares: Bool { starts(["qolsin", "tegma", "ostav", "tashqari"]) || has(["krome", "except", "keep", "besides"]) }
    /// "For a month", "since last year".
    var saysHowLong: Bool { has(Self.spans) || starts(["ochilmagan", "tegilmagan", "ishlatilmagan"]) && has(["beri", "buyon"]) }
    private static let spans: Set<String> = ["oydan", "oylik", "yildan", "yillik", "haftadan", "haftalik", "kundan", "mesyats", "mesyatsa", "mesyatsev", "goda", "god", "nedel", "nedeli", "month", "months", "year", "years", "week", "weeks"]
    /// "It says there is no room and does not update."
    var fails: Bool { starts(["yangilanma", "yangilolma", "ornatilma", "ornatolma", "yuklanma"]) || isUpdate && (denies || has(["cant", "wont", "fails", "failed", "error", "xato", "oshibka", "ola", "olmayapman", "olmayapti"])) }
    /// Words of the search for removing that also mean room.
    private static let unclear: Set<String> = ["free", "clear", "osvobodi", "osvobodit", "boshat", "boshatish", "boshatib", "boshatsam"]
    var points: Bool { has(["shuni", "buni", "uni", "shu", "bu", "eto", "etot", "etu", "this", "it", "that", "these", "them", "shularni", "bularni"]) }
    var asksWhat: Bool { starts(["nima", "qaysi", "chto", "kakie", "kakoy", "what", "which", "nelar"]) }
    /// "X nima?", "что такое X", "what is X".
    var isWhat: Bool {
        guard !takes, !asksAmount else { return false }
        let end = words.filter { !["u", "bu", "narsa", "ozi", "degani", "degan"].contains($0) }.last
        return end == "nima" || end == "nimaga" || says("chto", "takoe") || says("chto", "za") || (words.first == "what" && has(["is", "are"])) || has(["whats"])
    }
    var asksAmount: Bool { starts(["qancha", "necha", "skolko"]) || says("how", "much") || says("how", "big") || says("how", "large") }
    var takes: Bool {
        starts(["egalla", "yeyap", "yeydi", "yegan", "zanima", "zanyal", "taking", "using", "vesit", "weigh"]) || has(["oladi", "olyapti", "olgan", "olib", "olibdi", "olipti", "olvotti", "olayapti", "yeb", "take", "takes", "uses", "eating", "eats", "yedi"])
    }
    var isFull: Bool {
        starts(["toldi", "tolib", "tolgan", "tolay", "tolyap", "toladi", "zapoln", "zabit", "zabil", "zakonch", "zakanch", "tugadi", "tugab", "tugay", "qolma"]) || has(["full", "tola"]) || says("out", "of")
    }
    var isUpdate: Bool { starts(["yangilan", "yangilay", "yangilash", "obnov", "update", "updating", "upgrade"]) }
    /// "I want to install a game, it is 50 GB": nobody says that they need room, but they do.
    var plansToPut: Bool { starts(["ornat", "yuklamoq", "yuklab", "kochirmoq", "ustanov", "skach", "zagruz", "perenes", "instal"]) || has(["download", "copy", "put"]) }
    /// A plan, a day, a condition: more than the bare question.
    var tellsMore: Bool {
        isUpdate || plansToPut || starts(["sotmoq", "sotaman", "sotish", "prodat", "prodayu", "prodaj", "safar", "poezd", "montaj", "montir", "syomk", "suratga", "yozmoq", "tortmoq", "olmoqchi"])
            || has(["agar", "esli", "if", "ertaga", "indin", "zavtra", "tomorrow", "soat", "soatlik", "chas", "chasa", "chasov", "hour", "hours", "siqadimi", "sigadimi", "yetadimi", "xvatit", "enough", "fit", "sell", "selling", "trip", "oyin", "oyinga", "igra", "igru", "igri", "game", "games", "keyin", "potom", "then"])
    }
    /// "What shall I do": figures alone are no answer to that.
    var asksCounsel: Bool {
        says("nima", "qilay") || says("nima", "qilsam") || says("nima", "qilish") || says("chto", "delat") || says("chto", "mne") || says("should", "i") || says("to", "do")
            || starts(["maslahat", "sovet", "posovet", "advice", "advise", "recommend"])
    }
    var denies: Bool { has(["yoq", "emas", "net", "no", "ne", "not", "dont"]) || starts(["kerakmas"]) }
    var isOfRoom: Bool { starts(["joy", "disk", "xotira", "mest", "pamyat", "space", "storage", "xard", "vinchest", "ssd"]) && !starts(["operativ"]) }

    /// "50 GB", "yuz gigabayt", "20gb".
    var amount: Int64? {
        SmartQuery(sentence).parts.lazy.compactMap { p -> Int64? in
            guard case .size(let r) = p.rule else { return nil }
            return r.lowerBound > 0 ? r.lowerBound : r.upperBound
        }.first.flatMap { $0 >= 1_000_000 && $0 < 100_000_000_000_000 ? $0 : nil }
    }

    /// The words that are left when everything said above is taken out: a program, a folder, a kind of file.
    var name: String {
        zip(raw, words).filter { _, w in
            guard w.contains(where: \.isLetter), w.count > 1 else { return false }
            // "50gb", "20gigabayt"
            if w.first!.isNumber, SmartQuery.sizes.keys.contains(where: { w.drop { $0.isNumber }.hasPrefix($0) }) { return false }
            return !Self.plain.contains(w) && !(Self.beginnings + Self.breaking).contains { w.hasPrefix($0) } && !SmartQuery.forms(w).contains(where: Self.common.contains)
        }.map(\.0).joined(separator: " ")
    }
    static let breaking = ["buzil", "slom", "break", "broke"]
    static let kinds = ["video", "kino", "film", "rasm", "surat", "foto", "photo", "movie", "hujjat", "dokument", "document", "musiqa", "muzik", "music"]
    var namesOnlyKinds: Bool { name.split(separator: " ").allSatisfy { n in let f = SmartQuery.fold(n); return Self.kinds.contains { f.hasPrefix($0) } } }
    private static let common: Set<String> = SmartQuery.filler.union(SmartQuery.removal).union(SmartQuery.room).union(SmartQuery.folderWords).union(SmartQuery.sizes.keys)
    /// Too short, or too much like a name, to be told by its beginning.
    private static let plain: Set<String> = [
        "chey", "chya", "chyo", "che", "chi", "whose", "created", "creates", "makes", "owns", "sozdala", "sozdalo", "kakogo", "otkuda", "from", "ichidagi", "inside", "app", "apps", "program", "programs",
        "nega", "nimaga", "nechun", "pochemu", "why", "when", "where", "how", "much", "big", "large", "largest", "biggest", "most", "ni", "ning", "ga", "da", "mi", "chi", "ku", "iltimos", "pojaluysta", "edi", "bor", "yoq", "net", "no", "eto", "etot", "etu", "takoe",
        "bugun", "kecha", "hozir", "seychas", "segodnya", "vchera", "today", "yesterday", "now", "degan", "degani", "kim", "kto", "who", "bir", "xil", "eski", "yangi", "old", "new", "this", "that", "these", "its", "whats", "take", "takes", "uses", "use", "own", "our", "ozi", "ozing",
        "och", "oching", "ochsam", "ochsak", "ochsin", "ochish", "olib", "olibdi", "olipti", "olvotti", "ekan", "ekanmi", "keyin", "keyinroq", "oldin", "avval", "songra", "biror", "biron", "butunlay", "umuman", "qayta", "endi", "shunda", "unda", "balki", "hammasini", "barchasini", "qolgani", "qolganini", "boshqa", "boshqasini",
        "potom", "pozje", "seychas", "ranshe", "sovsem", "polnostyu", "voobshche", "voobshe", "vsyo", "ostalnoe", "drugoe", "togda", "teper", "esli", "chtobi", "nichego", "operatsionnuyu", "later", "then", "after", "before", "completely", "entirely", "ever", "else", "other", "rest", "if", "everything", "nothing", "room", "some", "more", "less", "smaller", "havent", "opened", "papku", "ona", "ono", "oni", "eee", "ee", "qopti", "qopdi", "qoldimi", "yubor", "yubordi", "yuboring", "yuborsam",
        "ikki", "uch", "tort", "besh", "olti", "yarim", "yil", "oy", "hafta", "kun",
        "oydan", "oylik", "yildan", "yillik", "haftadan", "haftalik", "kundan", "mesyats", "mesyatsa", "mesyatsev", "goda", "god", "nedel", "nedeli", "month", "months", "year", "years", "week", "weeks",
        "uni", "buni", "shuni", "bularni", "shularni", "shundan", "buncha", "shuncha", "muncha", "left", "full", "filled", "free", "make", "made", "will", "go", "went", "gone", "be", "keeps", "still", "just", "work", "works", "running", "nada", "nado", "kak", "mak", "makbuk", "macbook", "komp", "internet", "internetim", "internetni", "wifi", "wi", "fi", "vayfay", "inet", "network", "app", "apps", "lar", "bosh", "did", "does", "done", "dont", "my", "noutbuk", "laptop",
        "pc", "computer", "bez", "nee", "neyo", "neye", "without", "anything", "narsani", "game", "igri", "igra", "oyin", "uchun", "for", "zarar", "xavfli", "xavflimi", "zararli", "zararlimi", "safe", "ok", "okay", "am", "im", "there", "about", "out", "too", "very", "ochen", "tez", "tezda", "fast", "quickly", "kelib", "borib", "xolos", "faqat", "yana", "still", "enough", "fit", "ega",
    ]
    private static let beginnings = [
        "kimnik", "qaysinik", "prinadlej", "otnosit", "belong",
        "qil", "bol", "ochir", "ochib", "ochma", "ochil", "tozala", "bosha", "kerak", "keraksiz", "nujn", "nuje", "nenuj", "need", "udal", "delet", "remov", "eras", "uninstal", "ochist", "clean", "bezopas", "safe", "mojno", "mumkin", "yetma", "yetadi", "yetar", "siga", "xvat", "osvobo",
        "qayer", "qaer", "qayoq", "qayga", "qachon", "kogda", "kuda", "dela", "delo", "uxod", "ushl", "ketdi", "ketyap", "ketgan", "ketib", "kelyap", "qoldi", "qolib", "qolyap", "qolgan", "qolma", "qoyg", "qoyd", "qoyib", "tol", "zapoln", "kamaytir", "qisqartir", "kichrayt", "umensh", "sokrat", "reduc", "shrink", "tegilma", "tashla", "zabit", "zakonch", "zakanch", "ostal", "tugadi", "tugab", "tugay", "tugagan", "kamay", "kopay",
        "qancha", "qanday", "qanaqa", "necha", "skolko", "egalla", "yeyap", "yeydi", "yegan", "yedi", "zanima", "zanyal", "olyap", "oladi", "olayap", "olgan", "taking", "using", "vesit", "weigh", "nima", "chto", "what", "which", "qaysi", "kakie", "kakoy", "kakaya",
        "sekin", "slow", "tormoz", "medlen", "katta", "kattaroq", "bolsh", "krupn", "svobod", "narsa", "fayl", "file", "ilova", "dastur", "programm", "prilojen", "applic", "loyiha", "proekt", "project", "worktree", "vorktri", "vorktre", "ishla", "unused", "useless", "ispolz", "neispolz", "polzu", "polzov", "star",
        "dublikat", "duplicat", "dubl", "odinakov", "takrorlan", "identic", "disappear", "propal", "ischez", "yoqol", "kompyuter", "komputer", "noutbuk", "korsat", "pokaj", "nayd", "gigabayt", "megabayt", "terabayt",
    ]
}
