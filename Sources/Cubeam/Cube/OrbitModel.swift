import AppKit
import CubeamCore

struct OrbitKey: Equatable { var way: [Int], spare: SpareRoom, byHand: SpareRoom, language: Language, reading: Int }

extension MapModel {
    /// What stands around the middle: all of the folder but the free room, the largest first.
    var cubes: [DiskThing] { things.filter { $0.kind != .free && $0.size > 0 }.sorted { $0.size > $1.size } }

    /// How much of it can be freed, when that is worth a word: a hundredth of the folder and 100 MB at least.
    func gain(_ thing: DiskThing) -> Int64 {
        // Where nothing else is shown it goes without saying.
        guard !isSpare else { return 0 }
        let g = spare.size(in: thing)
        return g >= 100_000_000 && Double(g) >= 0.01 * Double(thing.size) ? g : 0
    }

    /// What the cube has to know of the folder that is open.
    func orbits(_ language: Language) -> OrbitFacts? {
        guard let focus else { return nil }
        let key = OrbitKey(way: path.map(\.id), spare: spare, byHand: isByHand ? byHand : .none, language: language, reading: reading)
        if let kept = readKept(key) { return kept }
        // Only the first ones can have a cube of their own.
        let all = cubes, top = Orbits.most + 2
        var f = OrbitFacts(way: path.map { $0.gathered.isEmpty || $0.isSpare ? $0.id : OrbitFacts.group }, size: focus.size, number: language.size(focus.size), name: MapText.name(focus), things: [])
        func told(_ gain: Int64) -> String { gain > 0 ? MapText.gain(gain) : "" }
        /// Two of one name say where they lie. Beside what can go there is not always room for it, and then only the list says it.
        func under(_ t: DiskThing, _ way: Cleaner?) -> String {
            let frees = told(gain(t)), words = way?.section.title ?? frees
            guard let place = twins[t.id]?.text else { return words }
            let both = words.isEmpty ? place : place + ", " + (way?.section.title ?? MapText.later(frees))
            return words.isEmpty || OrbitWords.width(both, OrbitWords.more) <= 2 * OrbitWords.widest + 20 ? both : words
        }
        f.more = isAtTop ? "" : told(gain(focus))
        f.wide = OrbitWords.half(f.name, f.more)
        f.things = all.enumerated().map { i, t in
            let way = self.way(on: t)
            var one = OrbitFacts.Thing(id: t.id, size: t.size, number: language.number(t.size, inUnitOf: focus.size), opens: t.canOpen || way != nil, isRest: t.kind == .small, gain: gain(t))
            one.places = t.places.map(\.path).filter { !$0.isEmpty }
            if one.places.isEmpty { one.places = [OrbitMemory.key(t.kind)] }
            if i < top { (one.name, one.more) = (MapText.name(t), under(t, way)); one.wide = OrbitWords.half(one.name, one.more) }
            return one
        }
        f.gathered = (0..<min(top, all.count)).map { i in OrbitWords.half(MapText.more(all.count - i), told(all[i...].reduce(0) { $0 + gain($1) })) }
        keep(key, f)
        return f
    }
}

extension DiskThing {
    /// The one that holds what can be freed, and not the small things of a folder.
    var isSpare: Bool { !gathered.isEmpty && !name.text.isEmpty }
}

/// The words under a cube, and how much room they take.
@MainActor enum OrbitWords {
    static let name = NSFont.systemFont(ofSize: TextSize.note.rawValue, weight: .semibold), more = NSFont.systemFont(ofSize: TextSize.small.rawValue, weight: .medium)
    /// A longer name is cut: it is written in full in the list.
    static let widest = 72.0
    static func width(_ text: String, _ font: NSFont) -> Double { (text as NSString).size(withAttributes: [.font: font]).width.rounded(.up) }
    static func half(_ title: String, _ under: String) -> Double { max(min(widest, width(title, name) / 2), under.isEmpty ? 0 : width(under, more) / 2) }
}

extension AppModel {
    /// What the page of the disk shows in place of the cube.
    var orbits: OrbitFacts? {
        guard openPart == .disk, stage(.disk) == .found, inside.list == nil, var f = map.orbits(language) else { return nil }
        f.hover = map.picked?.id
        return f
    }

    /// The same while the disk is read and the folders only come.
    var rising: OrbitRising? {
        guard isRising else { return nil }
        return map.rising(language)
    }
    /// The disk is read, for the first time or anew. A map that was there waits, and comes back when it is stopped.
    var isRising: Bool { openPart == .disk && stage(.disk) == .scanning && inside.list == nil && map.rise != nil }

    /// The sections that hold what nobody needs. Whole apps, large files and frozen projects are the person's own, so they are never promised.
    func countSpare() { map.know([Section.junk, .agents, .developer].map { ($0, self[$0].items) }) }

    /// Nobody has looked for needless files since the app was opened or updated, so the page of the disk has no amount to tell and offers to look.
    var asksToLook: Bool { map.spare.total < MapModel.worth && map.byHand.total < MapModel.worth && [Section.junk, .agents, .developer].contains { parts.contains($0) && !hasLooked($0) } }

    /// The app that can clear these passing files on its own page.
    func keeper(of thing: DiskThing) -> MapModel.Cleaner? { map.keeper(of: thing, among: self[.apps].readAt == nil ? nil : self[.apps].apps) }
    /// To the section that can clean it. Of an app its row is open there, for its passing files are only one line of it.
    func lead(to way: MapModel.Cleaner) {
        if way.section == .apps, !self[.apps].unfolded.contains(way.path) { self[.apps].unfold(way.path, true) }
        open(way.section, at: way.path)
    }
}
