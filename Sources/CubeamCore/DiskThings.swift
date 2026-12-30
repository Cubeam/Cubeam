import Foundation

/// One thing on the disk under the name people know it by. A program can keep what it has in several folders; here they are one.
/// Made from the nodes of one scan and never changed.
public struct DiskThing: Identifiable, Sendable {
    /// Where it lies, the largest place first. Never empty.
    public let places: [DiskNode]
    public let name: Phrase
    public let size: Int64
    /// How many small things `.small` folds together.
    public let count: Int
    /// One thing for whoever uses it, though Finder shows folders in it. Nobody goes into it.
    public let isWhole: Bool
    /// What it is and where it is removed. nil where that is not certain: a guess is worse than nothing.
    public let about: Phrase?
    /// Whose each place is, so that what lies in it can be named too.
    let spots: [DiskNames.Spot]
    /// Small things that the map shows as one. Then nothing else of this has a meaning but their size.
    public let gathered: [DiskThing]

    init(places: [DiskNode], name: Phrase, size: Int64, count: Int, isWhole: Bool, about: Phrase?, spots: [DiskNames.Spot], gathered: [DiskThing] = []) {
        (self.places, self.name, self.size, self.count, self.isWhole, self.about, self.spots, self.gathered) = (places, name, size, count, isWhole, about, spots, gathered)
    }
    /// All of these as one, to be entered like a folder. Never of nothing.
    public init(gathering all: [DiskThing], name: Phrase = .plain(""), size: Int64? = nil) {
        self.init(places: all[0].places, name: name, size: size ?? all.reduce(0) { $0 + $1.size }, count: all.count, isWhole: false, about: nil, spots: all[0].spots, gathered: all)
    }
    /// What is no folder: macOS, the free room, its snapshots. Its words are those of its kind.
    public init(_ node: DiskNode) {
        self.init(places: [node], name: .plain(node.name), size: node.size, count: node.count, isWhole: !node.canOpen, about: nil, spots: [.init(part: .init(owner: .system, zone: .sealed), inside: nil)])
    }

    /// Every node is in one thing only, so its number does for the thing as well. Those that are gathered may each be there by themselves too.
    public var id: Int { gathered.isEmpty ? places[0].id : -1000 - places[0].id }
    public var kind: DiskNode.Kind { places[0].kind }
    public var canOpen: Bool { !gathered.isEmpty || !isWhole && places.contains(where: \.canOpen) }
    public var paths: [String] { gathered.isEmpty ? places.map(\.path).filter { !$0.isEmpty } : [] }
    /// The one file a folder is there for, or the thing itself.
    public var heart: DiskNode {
        var at = places[0]
        while places.count == 1, let one = DiskNames.only(in: at) { at = one }
        return at
    }
}

/// Turns folders into the things people know. Folders that only hold the folders of programs are passed over, a program's folders become one thing,
/// and what is one thing for those who use it stays shut.
///
/// Whose a folder is `DiskOwners` says. What the parts of a program are is written down here, and only for programs whose folders were looked into.
public struct DiskNames: Sendable {
    struct Spot: Sendable {
        var part: DiskOwners.Part
        /// The names from the folder where the program begins down to this one. Empty for that folder, nil outside a program.
        var inside: [String]?
        /// Another owner's part begins right here.
        var isStart = false
    }
    let owners: DiskOwners

    init(_ owners: DiskOwners) { self.owners = owners }
    /// Names of the installed apps by bundle identifier, and where they stand.
    public init(home: String, installed: [String: String] = [:], places: [String: String] = [:]) { owners = DiskOwners(home: home, installed: installed, places: places) }

    /// The disk itself, where every way begins.
    public func disk(_ map: DiskMap) -> DiskThing {
        DiskThing(places: [map.root], name: .plain(""), size: map.root.size, count: map.root.count, isWhole: false, about: nil, spots: [Spot(part: .init(owner: .system, zone: .sealed), inside: nil)])
    }

    /// What can surely go, wherever it lies, the largest first: a folder of which nearly all can go is one thing, and of the others what lies in them.
    public func loose(in thing: DiskThing, _ spare: SpareRoom) -> [DiskThing] {
        var out: [DiskThing] = []
        func look(_ t: DiskThing) {
            let g = spare.size(in: t)
            guard g > 0 else { return }
            if t.kind != .disk, !t.canOpen || Double(g) >= 0.9 * Double(t.size) {
                out.append(DiskThing(places: t.places, name: t.name, size: g, count: t.count, isWhole: true, about: t.about, spots: t.spots))
            } else { things(in: t).forEach(look) }
        }
        look(thing)
        return out.sorted { ($0.size, $1.id) > ($1.size, $0.id) }
    }

    /// The app that has put this aside among macOS's own folders for passing files, where it stands, and how much is its own. Its page can clean that.
    /// Only by the inner name of an installed app: any other name could be somebody else's.
    public func app(keeping thing: DiskThing) -> (path: String, size: Int64)? {
        var found: [String: Int64] = [:]
        for place in thing.places where place.path.hasPrefix("/private/var/folders/") {
            let id = (place.path as NSString).lastPathComponent.lowercased()
            if !id.hasPrefix("com.apple."), !OwnID.isOwn(id), let app = owners.places[id] { found[app, default: 0] += place.size }
        }
        return found.max { ($0.value, $1.key) < ($1.value, $0.key) }.map { ($0.key, $0.value) }
    }

    /// Things of one folder that have the same name, and the folder each of them really lies in: `~/Library` and `/Library`.
    public func twins(_ all: [DiskThing]) -> [Int: Phrase] {
        var out: [Int: Phrase] = [:]
        func around(_ t: DiskThing) -> String {
            var way = (t.places[0].path as NSString).deletingLastPathComponent
            while way != owners.home, way.count > 1, (way as NSString).lastPathComponent == t.name.text { way = (way as NSString).deletingLastPathComponent }
            return way
        }
        for same in Dictionary(grouping: all.filter { $0.gathered.isEmpty && [.folder, .file].contains($0.kind) }, by: \.name.text).values where same.count > 1 {
            let ways = same.map(around)
            guard Set(ways).count > 1 else { continue }
            for (t, way) in zip(same, ways) { out[t.id] = way == owners.home ? "Uy papkasi" : way == "/" ? "Disk" : way.hasPrefix("/private/") ? "Vaqtinça fayllar" : .plain((way as NSString).lastPathComponent) }
        }
        return out
    }

    // MARK: What lies in a thing

    /// The largest first, and what is too small for a name last.
    public func things(in thing: DiskThing) -> [DiskThing] {
        guard thing.gathered.isEmpty else { return thing.gathered }
        var found = Found()
        for (place, spot) in zip(thing.places, thing.spots) {
            // Next to nothing lies in this one, and its own name says nothing.
            if thing.places.count > 1, spot.part.owner == .temporary, !place.canOpen { found.add(small: place); continue }
            // Of a program with parts the other places have none. They stay one thing each.
            if thing.places.count > 1, spot.inside != nil, !hasParts(place, spot) { found.add(piece(place, spot, whole: true), key: nil); continue }
            var at = place, here = spot
            // A folder that holds nothing but one more folder is no step of its own.
            while at.kind == .folder, here.inside == nil, let one = Self.only(in: at), one.kind == .folder, one.canOpen {
                let next = self.spot(of: one, in: here)
                guard next.inside == nil else { break }
                (at, here) = (one, next)
            }
            for child in at.children { take(child, in: at.kind == .disk || at.kind == .system ? nil : here, &found) }
        }
        return found.things()
    }

    private struct Found {
        private var all: [DiskThing] = [], known: [DiskOwner: Int] = [:], small: [DiskNode] = []
        /// Things with the same key are one.
        mutating func add(_ t: DiskThing, key: DiskOwner?) {
            guard let key else { return all.append(t) }
            guard let i = known[key] else { known[key] = all.count; return all.append(t) }
            let was = all[i], pairs = (Array(zip(was.places, was.spots)) + Array(zip(t.places, t.spots))).sorted { $0.0.size > $1.0.size }
            all[i] = DiskThing(places: pairs.map(\.0), name: was.name, size: was.size + t.size, count: was.count + t.count, isWhole: was.isWhole && t.isWhole, about: was.about ?? t.about, spots: pairs.map(\.1))
        }
        mutating func add(small node: DiskNode) { small.append(node.kind == .small ? node : DiskNode(id: node.id, kind: .small, size: node.size, count: 1)) }
        func things() -> [DiskThing] {
            var out = all.sorted { ($0.size, $1.id) > ($1.size, $0.id) }
            if let first = small.max(by: { $0.size < $1.size }) {
                out.append(DiskThing(places: [first], name: .plain(""), size: small.reduce(0) { $0 + $1.size }, count: small.reduce(0) { $0 + $1.count }, isWhole: true, about: nil,
                                     spots: [Spot(part: .init(owner: .small, zone: .sealed), inside: nil)]))
            }
            return out
        }
    }

    private func take(_ node: DiskNode, in around: Spot?, _ found: inout Found) {
        switch node.kind {
        case .small: return found.add(small: node)
        case .disk, .shared, .system, .macOS, .swap, .guarded, .snapshots, .free:
            return found.add(DiskThing(node), key: nil)
        case .home, .folder, .file: break
        }
        let spot = around.map { spot(of: node, in: $0) } ?? start(node)
        if spot.part.owner == .temporary, Self.isStep(node), !node.canOpen { return found.add(small: node) }
        if node.canOpen, isPassed(node, spot) { for child in node.children { take(child, in: spot, &found) }; return }
        let owner = spot.part.owner, begins = spot.inside?.isEmpty == true, isShared = isShared(node, spot, in: around)
        // What a program has put aside in several places is one thing as well.
        let passed = owner == .temporary && !begins && node.kind == .folder ? passer(node) : nil
        found.add(piece(node, spot, whole: false), key: isShared ? owner : passed)
    }

    /// Two libraries of photos are two things, two folders of Telegram are one. Apps stay apart too, whatever they are called.
    private func isShared(_ node: DiskNode, _ spot: Spot, in around: Spot?) -> Bool {
        spot.inside?.isEmpty == true && node.kind == .folder && around.map { if case .folder = $0.part.zone { false } else if case .apps = $0.part.zone { false } else { true } } ?? (spot.part.owner == .temporary)
    }

    // MARK: While the disk is read

    /// What a folder on the way from the disk down will be, as far as its name and its place tell: what lies in it nobody knows yet.
    enum Early { case step(Spot), thing(DiskThing, key: DiskOwner?) }
    /// `around` is nil right on the disk.
    func early(_ node: DiskNode, in around: Spot?) -> Early {
        let spot = around.map { spot(of: node, in: $0) } ?? start(node)
        return node.kind != .file && isPassed(node, spot) ? .step(spot) : .thing(piece(node, spot, whole: false), key: isShared(node, spot, in: around) ? spot.part.owner : nil)
    }

    /// Where a way begins: right on the disk, or in what macOS keeps apart.
    private func start(_ node: DiskNode) -> Spot {
        if node.path.hasPrefix(DiskMapScanner.assets + "/") { return Spot(part: .init(owner: .program("Xcode"), zone: .sealed), inside: ["AssetsV2", node.name]) }
        let part = owners.top(node.path)
        return Spot(part: part, inside: part.owner == .temporary ? [] : nil)
    }

    // MARK: Files for a while

    /// `/private/var/folders/ab/cdef/T` and the folders above it are made by macOS. What programs put there begins below.
    private static func isStep(_ node: DiskNode) -> Bool { node.kind == .folder && node.path.hasPrefix("/private/var/folders/") && node.path.count(where: { $0 == "/" }) < 7 }
    /// Whose a folder among the temporary files is.
    private func passer(_ node: DiskNode) -> DiskOwner {
        // Claude Code adds the number of the person: "claude-501".
        node.name.hasPrefix("claude-") && node.name.dropFirst(7).allSatisfy(\.isNumber) ? .program("Claude") : owners.owner(named: Self.named(node.name))
    }
    /// "flutter_tools.AbCdEf" is "flutter_tools": letters by chance keep two folders from having one name, and tell a person nothing.
    static func named(_ name: String) -> String {
        guard let cut = name.lastIndex(where: { ".-_".contains($0) }), cut > name.startIndex, UUID(uuidString: name) == nil else { return name }
        let head = name[..<cut], tail = name[name.index(after: cut)...]
        guard tail.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }) else { return name }
        // A number at the end counts something, one between letters does not.
        let hasDigit = tail.reversed().drop(while: \.isNumber).contains(where: \.isNumber), hasBoth = tail.contains(where: \.isUppercase) && tail.contains(where: \.isLowercase)
        // Behind a point, unless it is the name of an app: "com.maker.App2Go". Behind a dash whole words are usual, so more is asked for there.
        let isChance = name[cut] == "." ? (6...12).contains(tail.count) && !head.contains(".") && (hasBoth || hasDigit) : (8...40).contains(tail.count) && hasDigit
        return isChance ? String(head) : name
    }

    /// Whose a node is, seen from the folder around it.
    private func spot(of node: DiskNode, in around: Spot) -> Spot {
        if let inside = around.inside { return Spot(part: around.part, inside: inside + [node.name]) }
        let own = owners.part(node.name, at: node.path, in: around.part, isRepository: false), part = own ?? around.part
        // An SDK of Android can lie anywhere. It is known by what lies in it, not by where.
        if !part.owner.isProgram, Self.isAndroidKit(node) { return Spot(part: .init(owner: .program("Android"), zone: .sealed), inside: [], isStart: true) }
        return Spot(part: part, inside: part.owner.isProgram && part.zone.isSealed ? [] : nil, isStart: own != nil)
    }

    /// The home folder is no thing of its own, nor is a folder that only holds the folders of programs.
    private func isPassed(_ node: DiskNode, _ spot: Spot) -> Bool {
        if node.kind == .home { return true }
        if let inside = spot.inside { return spot.part.owner == .temporary ? Self.isStep(node) : part(inside, of: spot.part.owner) == .through }
        switch spot.part.zone {
        case .shelf, .google, .cloud, .local, .assets, .agent: return true
        // `/opt` with nothing but Homebrew in it is Homebrew, and the folder of a vendor with one app is that app.
        case .optional, .apps: return Self.only(in: node).map { self.spot(of: $0, in: spot).inside != nil } ?? false
        case .home, .library, .folder, .project, .sealed: return false
        }
    }

    private func piece(_ node: DiskNode, _ spot: Spot, whole: Bool) -> DiskThing {
        let inside = spot.inside
        var name = Phrase.plain(Self.bare(node)), about: Phrase?, isWhole = whole || !node.canOpen
        if let inside {
            if inside.isEmpty {
                if !whole, node.kind == .folder { name = Self.name(of: spot.part.owner, node) ?? name }
                about = word(spot.part.owner, node)
                isWhole = isWhole || !hasParts(node, spot)
            } else {
                if case .thing(let own, let word) = part(inside, of: spot.part.owner) { (name, about) = (own, word) }
                if spot.part.owner == .temporary, node.kind == .folder { name = Self.name(of: passer(node), node) ?? name }
                isWhole = true
            }
        } else if spot.isStart, spot.part.owner == .trash || spot.part.owner == .worktrees {
            name = Self.name(of: spot.part.owner, node) ?? name
        } else if !isWhole {
            // Folder in folder down to a single file: that is the file, under the name of the folder somebody has given it.
            var at = node
            while let one = Self.only(in: at) { at = one }
            isWhole = at.kind == .file && !at.canOpen
        }
        return DiskThing(places: [node], name: name, size: node.size, count: node.count, isWhole: isWhole, about: about, spots: [spot])
    }

    // MARK: Folders

    /// The one thing a folder is there for. What lies beside it is too little to be seen.
    static func only(in node: DiskNode) -> DiskNode? {
        guard let first = node.children.first, first.kind == .folder || first.kind == .file, Double(first.size) >= 0.98 * Double(node.size) else { return nil }
        return first
    }
    private static func bare(_ node: DiskNode) -> String {
        for end in [".app", ".photoslibrary"] where node.name.hasSuffix(end) && node.name.count > end.count { return String(node.name.dropLast(end.count)) }
        return node.name
    }
    /// Any two of these beside each other.
    private static func isAndroidKit(_ node: DiskNode) -> Bool {
        node.children.count(where: { $0.kind == .folder && ["build-tools", "platforms", "ndk", "system-images", "platform-tools", "cmdline-tools"].contains($0.name) }) >= 2
    }

    // MARK: Words

    private static func name(of owner: DiskOwner, _ node: DiskNode) -> Phrase? {
        switch owner {
        case .program(let name): .plain(name)
        case .mail: "Mail"
        case .messages: "Messages"
        case .backups: "iPhone nusxalari"
        case .worktrees: "Loyiha nusxalari"
        case .trash: "Savat"
        case .temporary: "Vaqtinça fayllar"
        case .system: "macOS fayllari"
        case .photos, .place, .swap, .shared, .small, .unknown: nil
        }
    }

    /// Where a thing is removed is said only when the app that removes it is there.
    private func has(_ id: String) -> Bool { owners.installed[id] != nil }

    private func word(_ owner: DiskOwner, _ node: DiskNode) -> Phrase? {
        guard case .program(let name) = owner, node.kind == .folder else { return nil }
        switch name {
        case "Docker" where has("com.docker.docker"): return "Konteyner va obrazlar. Docker ilovasida tozalanadi"
        case "UTM" where has("com.utmapp.utm"): return "Virtual kompyuterlar. UTM ilovasida öçiriladi"
        case "Telegram" where has("ru.keepcoder.telegram"): return "Suhbatlardagi rasm va videolar. Telegram sozlamalarida tozalanadi"
        case "Colima": return "Konteyner va obrazlar saqlanadigan virtual kompyuter"
        case "Google Chrome": return "Brauzer maʼlumotlari: tarix, saytlar va kengaytmalar"
        case "VS Code": return "Kengaytmalar, sozlamalar va loyihalar tarixi"
        case "iCloud Drive": return "iCloud Driveʼdagi fayllarning Macʼdagi nusxasi"
        default: return nil
        }
    }

    // MARK: The parts of a program

    private enum Part: Equatable {
        /// Only a step on the way.
        case through
        case thing(Phrase, Phrase?)
    }

    private func hasParts(_ node: DiskNode, _ spot: Spot) -> Bool {
        guard let inside = spot.inside else { return false }
        if spot.part.owner == .temporary { return inside.isEmpty && node.canOpen }
        return node.children.contains { $0.kind == .folder && part(inside + [$0.name], of: spot.part.owner) != nil }
    }

    /// nil for what nobody has looked into. It keeps the name of its folder.
    private func part(_ inside: [String], of owner: DiskOwner) -> Part? {
        guard case .program(let program) = owner, !inside.isEmpty else { return nil }
        switch program {
        case "Android": return android(inside)
        case "Xcode": return xcode(inside)
        case "Homebrew": return inside == ["Cellar"] || inside == ["Caskroom"] ? .through : nil
        case "Steam":
            guard inside.first == "steamapps" else { return nil }
            if inside.count < 3 { return inside.count == 1 || inside[1] == "common" ? .through : nil }
            return inside.count == 3 && inside[1] == "common" ? .thing(.plain(inside[2]), has("com.valvesoftware.steam") ? "Steam ilovasida öçiriladi" : nil) : nil
        case "Unity":
            // `/Applications/Unity/Hub/Editor/6000.2.7f2`
            if inside == ["Editor"] { return .through }
            return inside.count == 2 && inside[0] == "Editor" ? .thing("Unity \(inside[1])", has("com.unity3d.unityhub") ? "Unity Hubʼda öçiriladi" : nil) : nil
        default: return nil
        }
    }

    private func xcode(_ inside: [String]) -> Part? {
        switch inside {
        case ["Xcode"]: .through
        case ["CoreSimulator"]: .thing("Simulyatorlar", nil)
        case ["XCTestDevices"]: .thing("Sinov simulyatorlari", nil)
        case ["CommandLineTools"]: .thing("Command Line Tools", nil)
        case ["Xcode", "DerivedData"]: .thing("Yiğiş natijalari", nil)
        case ["Xcode", "Archives"]: .thing("Arxivlar", nil)
        case ["Xcode", "iOS DeviceSupport"]: .thing("iPhone fayllari", nil)
        case ["Xcode", "watchOS DeviceSupport"]: .thing("Apple Watch fayllari", nil)
        // Parts of Xcode that macOS keeps: "com_apple_MobileAsset_iOSSimulatorRuntime".
        case let all where all.first == "AssetsV2" && all.count == 2: asset(all[1])
        default: nil
        }
    }
    private func asset(_ folder: String) -> Part? {
        let name = folder.split(separator: "_").last.map(String.init) ?? folder
        guard name.hasSuffix("SimulatorRuntime") else { return name.contains("Metal") ? .thing(.plain("Metal Toolchain"), "Xcode uçun yuklangan") : nil }
        let system = String(name.dropLast(16))
        return .thing("\(["appleTVOS": "tvOS", "xrOS": "visionOS"][system] ?? system) simulyatori", "Xcode uçun yuklangan")
    }

    private func android(_ all: [String]) -> Part? {
        // `~/Library/Android/sdk`, `~/.android/avd`, or the kit itself wherever it lies.
        if all == ["sdk"] || all == ["avd"] { return .through }
        if all.count == 2, all[0] == "avd" { return all[1].hasSuffix(".avd") ? .thing("Emulyator: \(all[1].dropLast(4).replacing("_", with: " "))", nil) : nil }
        let inside = all.first == "sdk" ? Array(all.dropFirst()) : all, last = inside.last ?? ""
        let kit: Phrase? = has("com.google.android.studio") ? "Android ilovalarini yaratiş uçun kerak. Android Studioʼda öçiriladi" : nil
        switch (inside.first ?? "", inside.count) {
        case ("ndk", 1), ("platforms", 1), ("build-tools", 1), ("sources", 1), ("system-images", 1), ("system-images", 2): return .through
        case ("ndk", 2): return .thing("Android NDK \(last.split(separator: ".").prefix(2).joined(separator: "."))", kit)
        case ("ndk-bundle", 1): return .thing("Android NDK", kit)
        case ("platforms", 2): return Self.android(last).map { .thing("\($0) kutubxonasi", kit) }
        case ("sources", 2): return Self.android(last).map { .thing("\($0) manba kodi", kit) }
        case ("build-tools", 2): return .thing("Build Tools \(Self.short(last))", kit)
        case ("system-images", 3): return Self.android(inside[1]).map { .thing("\($0) emulyator tizimi", nil) }
        case ("cmake", 1): return .thing("CMake", kit)
        case ("cmdline-tools", 1): return .thing("Command-line Tools", kit)
        case ("platform-tools", 1): return .thing("Platform Tools", kit)
        case ("emulator", 1): return .thing("Android Emulator", has("com.google.android.studio") ? "Macʼda işlaydigan Android telefoni. Android Studioʼda öçiriladi" : nil)
        default: return nil
        }
    }

    /// "android-36.1" is "Android 16 (36.1)": the folder has the number of the programmers, people know the other one.
    static func android(_ folder: String) -> String? {
        guard folder.hasPrefix("android-") else { return nil }
        let level = short(String(folder.dropFirst(8)))
        guard let api = Int(level.prefix(while: \.isNumber)) else { return nil }
        let version: String? = switch api {
        case 33...: "\(api - 20)"
        case 31, 32: "12"
        case 28...30: "\(api - 19)"
        default: nil
        }
        // Older ones and those between two versions are told apart by their number.
        guard let version else { return "Android API \(level)" }
        return "Android \(version)" + (level == "\(api)" && api != 32 ? "" : " (\(level))")
    }
    /// "36.0.0" is 36 for everybody, "36.1.0" is 36.1.
    private static func short(_ version: String) -> String {
        let numbers = version.prefix { $0.isNumber || $0 == "." }
        var out = String(numbers)
        while out.hasSuffix(".0") { out.removeLast(2) }
        return out + version.dropFirst(numbers.count)
    }
}

private extension DiskOwner {
    /// One name for all of its folders. A place of the person's own is opened folder by folder, and so are the Trash and the copies agents have made.
    var isProgram: Bool {
        switch self {
        case .program, .mail, .messages, .photos, .backups, .system, .temporary: true
        case .place, .worktrees, .trash, .swap, .shared, .small, .unknown: false
        }
    }
}

private extension DiskOwners.Zone {
    var isSealed: Bool { if case .sealed = self { true } else { false } }
}
