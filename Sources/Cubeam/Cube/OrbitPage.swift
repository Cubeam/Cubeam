import CubeamCore
import SwiftUI

/// The words around the folders of the disk: how much is free above them, and beside them the list of all that lies in the one that is open.
struct OrbitPage: View {
    let touch: CubeTouch
    let at: CubeLayout
    let keyed: InsideFacts.Spot?
    @Environment(AppModel.self) private var app

    var body: some View {
        let frame = OrbitFrame(at.size), left = at.size.width - frame.list, isRising = app.isRising
        ZStack {
            if isRising {
                OrbitCounting(at: at, middle: frame.middle.x, wide: left - 40).transition(.after)
            } else {
                // Before the list and its heads, as on the other pages.
                title.frame(width: left - 40).position(x: frame.middle.x, y: at.title).transition(.after).accessibilitySortPriority(1)
            }
            foot.opacity(isRising ? 0 : 1).allowsHitTesting(!isRising).accessibilityHidden(true, isEnabled: isRising).font(.ui(at.isSmall ? .note : .body)).foregroundStyle(CubeInk.soft).multilineTextAlignment(.center)
                .frame(width: left - 48, height: frame.foot + 14, alignment: .bottom).position(x: frame.middle.x, y: at.size.height - (at.isSmall ? 12 : 20) - (frame.foot + 14) / 2)
            VStack(spacing: 0) {
                heads
                ZStack {
                    if isRising { OrbitCounted().transition(.after) }
                    // It waits behind, so that whoever stops the reading finds it as it was.
                    OrbitLists(touch: touch, keyed: keyed)
                        .opacity(isRising ? 0 : 1).animation(isRising ? .easeIn(duration: 0.14) : .easeOut(duration: 0.22).delay(0.16), value: isRising)
                        .allowsHitTesting(!isRising).accessibilityHidden(true, isEnabled: isRising)
                }
                if !isRising, let picked = app.map.picked { OrbitPicked(thing: picked).transition(.opacity) }
            }
            .frame(width: frame.list - 14, height: at.size.height - 44)
            .position(x: left + (frame.list - 14) / 2, y: 44 + (at.size.height - 44) / 2)
        }
        .animation(.easeInOut(duration: 0.3), value: app.map.path.map(\.id))
        .animation(.easeInOut(duration: 0.3), value: isRising)
        .animation(.snappy(duration: 0.25), value: app.map.picked?.id)
        .onChange(of: [Section.junk, .agents, .developer].map { app[$0].stamp }, initial: true) { app.countSpare() }
    }

    // MARK: Above

    private var title: some View {
        let m = app[.map], spare = app.map.spare.total, byHand = app.map.byHand.total
        return VStack(spacing: 5) {
            CubeFigure(app.map.room.map { tr("\(Format.size($0)) böş") } ?? MapText.disk).animation(.snappy(duration: 0.3), value: app.map.free)
            HStack(spacing: 14) {
                if let word = m.notice?.text { Text(word) } else {
                    // Only what was really found. Where nobody has looked yet, the way to look: an empty place would say that there is nothing.
                    if spare >= MapModel.worth { loose(MapText.spare(spare), isByHand: false) }
                    if byHand >= MapModel.worth { loose(MapText.byHand(byHand), isByHand: true) }
                    if app.asksToLook {
                        if app.isLooking(.home) {
                            HStack(spacing: 7) { ProgressView().controlSize(.mini); Text(tr("Keraksiz fayllar izlanmoqda")) }.accessibilityElement(children: .combine)
                        } else { Button(tr("Keraksiz fayllarni izlaş")) { app.scan(.home) } }
                    }
                    if app.map.isStale { Text(MapText.stale) }
                }
                if m.notice == nil || m.phase == .results { CubeLooked(isLooking: app.isLooking(m.section), at: nil) { app.rescan(.disk) } }
            }
            .buttonStyle(CubeLinkStyle())
            .font(.ui(.body)).foregroundStyle(CubeInk.soft).lineLimit(1).minimumScaleFactor(0.8)
            .frame(height: 20)
        }
    }

    @ViewBuilder private func loose(_ word: String, isByHand: Bool) -> some View {
        // What is open now leads nowhere.
        if app.map.isSpare, app.map.isByHand == isByHand { Text(word) } else { Button(word) { withAnimation(.easeInOut(duration: 0.35)) { app.map.showSpare(isByHand: isByHand) } } }
    }

    // MARK: Below

    @ViewBuilder private var foot: some View {
        if app.map.isAtTop {
            VStack(spacing: 4) {
                if let finder = app.map.finder, let more = app.map.finderMore { Text(MapText.finder(finder, more: more)).lineLimit(2) }
                if app.asksForAccess, (app.map.map?.closed ?? 0) > 0 { Button(MapText.closed) { AccessNote.openSettings() }.buttonStyle(CubeLinkStyle()) }
                if !app.map.snapshots.isEmpty { SnapshotsLink() }
            }
        } else if app.map.focus?.kind == .system {
            // Most of what cannot be told here lies in folders that are only closed.
            if app.map.picked == nil, app.asksForAccess, (app.map.map?.closed ?? 0) > 0 { Button(MapText.closed) { AccessNote.openSettings() }.buttonStyle(CubeLinkStyle()) }
        } else if app.map.picked == nil, let focus = app.map.focus, focus.gathered.isEmpty, let c = MapModel.cleaner(of: focus, in: app.workspace), c.isAll || c.size >= 100_000_000 {
            Button(c.isAll ? MapText.cleanIn(c.section.title) : MapText.cleanIn(c.section.title, part: c.size)) { app.open(c.section, at: c.path) }.buttonStyle(CubeLinkStyle())
        }
    }

    // MARK: The list

    @FocusState private var hasField: Bool
    private var heads: some View {
        @Bindable var inside = app.inside
        return Group {
            if touch.isFinding, !app.isRising {
                HStack(spacing: 7) {
                    // Otherwise a second ⌘F would open the search of the whole app.
                    Button { hasField = true } label: { Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .medium)).foregroundStyle(CubeInk.soft) }
                        .buttonStyle(.plain).keyboardShortcut("f", modifiers: .command).accessibilityHidden(true)
                    TextField(tr("Qidiruv"), text: $inside.query, prompt: .noPrompt).textFieldStyle(.plain).font(.ui(.note)).hint(tr("Qidiruv"), isShown: inside.query.isEmpty).focused($hasField)
                    Button { stopFinding() } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 12)).foregroundStyle(CubeInk.soft) }.buttonStyle(.plain).accessibilityLabel(tr("Tozalaş"))
                }
                .padding(.horizontal, 18).frame(height: 20)
                .padding(.bottom, 6)
                .overlay(alignment: .bottom) { Rectangle().fill(CubeInk.soft).opacity(0.18).frame(height: 1).padding(.horizontal, 8) }
            } else {
                Columns(part: .disk, sections: [.map])
                    .overlay(alignment: .top) {
                        if !app.isRising { Button { touch.isFinding = true; hasField = true } label: { Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .medium)).foregroundStyle(CubeInk.soft).frame(width: 30, height: 20).contentShape(Rectangle()) }
                            .buttonStyle(.plain).keyboardShortcut("f", modifiers: .command).help(tr("Qidiruv")).accessibilityLabel(tr("Qidiruv")).accessibilityHint(Text(verbatim: "")) }
                    }
            }
        }
        .padding(.top, 2)
        // What was pointed at lies in another folder now.
        .onChange(of: app.map.path.map(\.id)) {
            stopFinding()
            (touch.key, touch.overName) = (nil, nil)
            if let open = app.map.focus { Spoken.say(MapText.name(open) + ", " + Format.size(open.size)) }
        }
        .onChange(of: touch.isFinding) { if !touch.isFinding { app.inside.query = "" } }
        .onDisappear(perform: stopFinding)
    }
    /// `InsideView` takes the keys back, and its Esc ends in here too.
    private func stopFinding() { touch.isFinding = false }
}

private extension AnyTransition {
    /// One goes, and then the other comes: two texts in one place cannot be read.
    static var after: AnyTransition { .asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.22).delay(0.16)), removal: .opacity.animation(.easeIn(duration: 0.14))) }
}

/// Above and below the cubes while the disk is read: how much is counted, where, and the button that stops it.
private struct OrbitCounting: View {
    let at: CubeLayout
    let middle: CGFloat, wide: CGFloat
    @Environment(AppModel.self) private var app

    private var title: String { app.map.risen.sum == 0 ? tr("Tekşirilmoqda") : tr("\(Format.size(app.map.risen.sum)) ölçandi") }
    var body: some View {
        let path = app.map.risen.path
        ZStack {
            VStack(spacing: 5) {
                CubeFigure(title)
                Text(path.isEmpty ? app.map.risen.sum == 0 ? tr("Boşlanmoqda") : tr("Yakunlanmoqda") : path.replacingOccurrences(of: app.workspace.home.path, with: "~"))
                    .font(.ui(.body)).foregroundStyle(CubeInk.soft).lineLimit(1).truncationMode(.middle).frame(maxWidth: 460).frame(height: 20)
            }
            .contentTransition(.identity)
            .frame(width: wide).position(x: middle, y: at.title)
            ProgressLine(done: app.map.riseShare, isEven: true, isFinishing: app.map.risen.isCounted).frame(width: 300).position(x: middle, y: at.button - 35)
            Button(tr("Töxtatiş")) { app.cancel(.map) }.buttonStyle(CubeButtonStyle()).keyboardShortcut(.cancelAction).position(x: middle, y: at.button)
        }
        // Said when it begins and then twice a minute: the figure changes ten times a second.
        .task {
            Spoken.say(tr("Tekşirilmoqda"))
            while (try? await Task.sleep(for: .seconds(30))) != nil { Spoken.say(title) }
        }
    }
}

/// What is counted by now. A row stands where its size puts it, and says when its folder is done.
private struct OrbitCounted: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var isStill
    /// The order that is seen, and who is out of sight meanwhile.
    @State private var seen: [Int] = []
    @State private var away: Set<Int> = []

    var body: some View {
        let all = app.map.risen.items.filter { $0.thing.size >= 10_000_000 }, rows = app[.map].order.sorted(all) { ($0.thing.size, nil, MapText.name($0.thing)) }, most = Double(max(1, all.first?.thing.size ?? 1))
        let order = rows.map(\.id), known = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0) })
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach((isStill ? order : seen).compactMap { known[$0] }) { r in 
                    let isAway = away.contains(r.id)
                    row(r, most).opacity(isAway ? 0 : 1).animation(isAway ? .easeIn(duration: 0.12) : .easeOut(duration: 0.18), value: isAway).transition(.identity)
                }
            }
            .animation(isStill ? nil : .easeInOut(duration: 0.24), value: seen)
            .padding(.top, 4)
            .padding(.bottom, 64)
        }
        .scrollIndicators(.never)
        .mask(ListFade())
        .task { while !Task.isCancelled { await follow(); try? await Task.sleep(for: .seconds(0.1)) } }
    }

    private var order: [Int] { app[.map].order.sorted(app.map.risen.items.filter { $0.thing.size >= 10_000_000 }) { ($0.thing.size, nil, MapText.name($0.thing)) }.map(\.id) }
    /// Whoever passes others fades out where it stood, and comes back once its place is free: two texts are never read through each other.
    private func follow() async {
        let new = order
        guard !isStill, new != seen else { return }
        let pass = Rising.passing(from: seen, to: new)
        // Without `withAnimation`: whoever pulls the window would see the button and the line come after it.
        away = pass
        if !pass.isDisjoint(with: seen) { try? await Task.sleep(for: .seconds(0.14)) }
        seen = new
        if seen.count > pass.count { try? await Task.sleep(for: .seconds(0.24)) }
        away = []
        try? await Task.sleep(for: .seconds(0.18))
    }

    private func row(_ r: Rising.Item, _ most: Double) -> some View {
        let t = r.thing, share = MapText.share(Double(t.size) / Double(max(1, app.map.whole))), lies = MapText.placed("", t, home: app.workspace.home.path).trimmingPrefix(", ")
        let line = r.isDone ? share + (lies.isEmpty ? "" : ", " + lies) : tr("ölçanmoqda")
        return HStack(spacing: 11) {
            Image(systemName: t.kind == .file ? "doc" : "folder").font(.system(size: 14, weight: .medium)).foregroundStyle(CubeInk.mark).frame(width: 20)
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 8) {
                    Text(MapText.name(t)).font(.ui(.body, .medium)).foregroundStyle(CubeInk.strong).lineLimit(1).truncationMode(.middle)
                    Spacer(minLength: 0)
                    Text(Format.size(t.size)).font(.ui(.body, .medium, digits: true)).foregroundStyle(CubeInk.strong).fixedSize()
                }
                Text(line).font(.ui(.note, digits: true)).foregroundStyle(r.isDone ? CubeInk.soft : CubeInk.mark).lineLimit(1).truncationMode(.middle)
            }
            // Where the arrow will stand once there is a way in.
            Color.clear.frame(width: 6, height: 1)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 5)
        .frame(height: 52)
        .overlay(alignment: .bottomLeading) {
            GeometryReader { geo in Capsule().fill(CubeInk.soft).opacity(0.35).frame(width: max(3, geo.size.width * Double(t.size) / most)) }
                .frame(height: 3).padding(.leading, 43).padding(.trailing, 33).padding(.bottom, 3)
        }
        // It moves as one, and a new figure stands there at once: the old one would shine through it.
        .contentTransition(.identity)
        .geometryGroup()
        .accessibilityElement(children: .ignore)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityLabel(MapText.name(t))
        .accessibilityValue(Format.size(t.size) + ", " + line)
    }
}

/// The lists of all folders on the way, and only the open one is to be seen. Whoever goes up finds the one above still there:
/// a dozen rows made anew took as long as three pictures of the cubes.
private struct OrbitLists: View {
    let touch: CubeTouch
    let keyed: InsideFacts.Spot?
    @Environment(AppModel.self) private var app

    var body: some View {
        let way = app.map.path
        ZStack {
            ForEach(way) { folder in
                let isOpen = folder.id == way.last?.id
                OrbitRows(folder: folder.id, isOpen: isOpen, touch: touch, keyed: isOpen ? keyed : nil)
                    .opacity(isOpen ? 1 : 0)
                    .allowsHitTesting(isOpen)
                    .accessibilityHidden(true, isEnabled: !isOpen)
                    .transition(.opacity)
            }
        }
    }
}

/// All that lies in one folder. Whoever cannot use the map, or does not see it, finds here the same and can do the same.
private struct OrbitRows: View {
    let folder: Int
    let isOpen: Bool
    let touch: CubeTouch
    let keyed: InsideFacts.Spot?
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var isStill
    /// What it says. A list that fades away, or waits behind for its folder to be open again, stays as it was and asks nobody.
    private final class Said { var rows: [OrbitRow.Facts] = [], nothing = "" }
    @State private var said = Said()
    private static let top = "top"

    private func look() -> Said {
        let map = app.map
        guard isOpen, map.focus?.id == folder else { return said }
        let whole = Double(max(1, map.focus?.size ?? 1)), most = Double(max(1, map.cubes.first?.size ?? 1)), query = app.inside.query
        said.rows = app.mapRows.map { .init(thing: $0, share: Double($0.size) / whole, long: Double($0.size) / most, gain: map.gain($0), way: map.way(on: $0), twin: map.twins[$0.id]?.text, isLit: touch.spot == .thing($0.id), isPicked: map.picked?.id == $0.id) }
        said.nothing = query.isEmpty ? tr("Fayllar qolmadi") : tr("“\(query)” topilmadi")
        return said
    }

    var body: some View {
        let said = look(), rows = said.rows
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(rows) { r in
                        OrbitRow(facts: r, hover: { if isOpen { touch.name(.spot(.thing(r.id)), $0) } }).id(r.id)
                    }
                    if rows.isEmpty { Text(said.nothing).font(.ui(.body)).foregroundStyle(CubeInk.soft).padding(.top, 40) }
                }
                .padding(.top, 4)
                .padding(.bottom, 64)
                .id(Self.top)
            }
            .scrollIndicators(.never)
            .mask(ListFade())
            // A cube that is pointed at brings its row, and so do the keys.
            .onChange(of: isOpen ? touch.overCube : nil) { if isOpen, case .spot(.thing(let id)) = touch.overCube { bring(id, proxy, rows) } }
            .onChange(of: keyed) { if case .thing(let id) = keyed { bring(id, proxy, rows) } }
            // A folder always opens at its largest things.
            .onChange(of: isOpen) { if isOpen { withTransaction(Transaction(animation: nil)) { proxy.scrollTo(Self.top, anchor: .top) } } }
        }
    }
    private func bring(_ id: Int, _ proxy: ScrollViewProxy, _ rows: [OrbitRow.Facts]) {
        guard rows.contains(where: { $0.id == id }) else { return }
        withAnimation(isStill ? nil : .easeOut(duration: 0.25)) { proxy.scrollTo(id) }
    }
}

private struct OrbitRow: View {
    /// All that a row has to know of the map. If it asked by itself, the rows of the folder that is left would be made anew too.
    struct Facts: Identifiable {
        let thing: DiskThing
        /// Of the folder, and of the largest thing in it.
        let share: Double, long: Double
        let gain: Int64
        let way: MapModel.Cleaner?
        /// Another one beside it has the same name: where the most of this one lies.
        let twin: String?
        let isLit: Bool, isPicked: Bool
        var id: Int { thing.id }
    }
    let facts: Facts
    let hover: (Bool) -> Void
    @Environment(AppModel.self) private var app

    private var thing: DiskThing { facts.thing }
    private var gain: Int64 { facts.gain }
    private var sign: String { thing.canOpen ? "folder" : thing.kind == .file ? "doc" : thing.kind == .folder ? "cube" : "circle.dotted" }
    /// Where it can go, or how much of it.
    private func goes(_ way: MapModel.Cleaner?) -> String? { way?.section.title ?? (gain > 0 ? MapText.later(MapText.gain(gain)) : nil) }
    /// Where it lies or what it is. There is seldom room for both, so it gives way to where it can go, but not for two with one name.
    private func lies(_ goes: String?) -> String? {
        guard goes == nil || facts.twin != nil else { return nil }
        // "In 2 places" beside "in 4 places" does not tell two of one name apart.
        if let twin = facts.twin, thing.places.count > 1 { return twin }
        if let line = MapText.line(thing) { return line }
        return [.home, .folder, .file].contains(thing.kind) ? String(MapText.placed("", thing, home: app.workspace.home.path).trimmingPrefix(", ")) : nil
    }
    var body: some View {
        let way = facts.way, goes = self.goes(way), lies = self.lies(goes)
        Button { app.open(.thing(thing.id)) } label: {
            HStack(spacing: 11) {
                Image(systemName: sign).font(.system(size: 14, weight: .medium)).foregroundStyle(CubeInk.mark).frame(width: 20)
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 8) {
                        Text(MapText.name(thing)).font(.ui(.body, .medium)).foregroundStyle(CubeInk.strong).lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 0)
                        Text(Format.size(thing.size)).font(.ui(.body, .medium, digits: true)).foregroundStyle(CubeInk.strong).fixedSize()
                    }
                    HStack(spacing: 0) {
                        // Only a path may be cut: half a number is a wrong one.
                        Text(MapText.share(facts.share) + (goes == nil && lies == nil ? "" : ", ")).foregroundStyle(CubeInk.soft).fixedSize()
                        if let lies { Text(lies).foregroundStyle(CubeInk.soft).truncationMode(.middle) }
                        if let goes { Text((lies == nil ? "" : ", ") + goes).foregroundStyle(CubeInk.mark).layoutPriority(1) }
                    }
                    .font(.ui(.note, digits: true)).lineLimit(1)
                }
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(CubeInk.soft).opacity(thing.canOpen || way != nil ? 1 : 0)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 5)
            .frame(height: 52)
            // A line as long as it is large, and in it what can go.
            .overlay(alignment: .bottomLeading) {
                GeometryReader { geo in
                    let w = max(3, geo.size.width * facts.long)
                    Capsule().fill(CubeInk.soft).opacity(0.35).frame(width: w)
                    if gain > 0 { Capsule().fill(CubeInk.mark).frame(width: max(3, w * Double(gain) / Double(max(1, thing.size)))) }
                }
                .frame(height: 3).padding(.leading, 43).padding(.trailing, 33).padding(.bottom, 3)
            }
            .background(CubeInk.strong.opacity(facts.isPicked ? 0.14 : facts.isLit ? 0.08 : 0), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .onHover(perform: hover)
        .contextMenu { if !thing.paths.isEmpty { Button(MapText.reveal) { thing.reveal() } } }
        .accessibilityLabel(MapText.name(thing))
        .accessibilityValue([Format.size(thing.size), MapText.share(facts.share), lies, goes].compactMap(\.self).joined(separator: ", "))
        .accessibilityAddTraits(facts.isPicked ? .isSelected : [])
    }
}

/// What was pressed and cannot be entered: what it is, and the way to where it can go.
private struct OrbitPicked: View {
    let thing: DiskThing
    @Environment(AppModel.self) private var app
    var body: some View {
        // Who has really found something in it knows better than who would look there.
        let c = app.map.found(in: thing).flatMap { max($0.size, $0.byHand) >= MapModel.worth ? $0 : nil } ?? app.keeper(of: thing) ?? MapModel.cleaner(of: thing, in: app.workspace)
        VStack(spacing: 12) {
            Text(words(c))
                .font(.ui(.note)).foregroundStyle(CubeInk.soft).multilineTextAlignment(.center).lineLimit(3).truncationMode(.middle).fixedSize(horizontal: false, vertical: true)
            // One above the other where the words have no room beside each other.
            ViewThatFits(in: .horizontal) {
                ButtonRow(least: 0) { reveal; if let c { go(c) } }
                VStack(spacing: 8) { if let c { go(c) }; reveal }.environment(\.isInButtonRow, true)
            }
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 20)
        .padding(.top, 8)
        // It comes below the list, out of sight of whoever stands on a row.
        .onChange(of: thing.id, initial: true) {
            let name = MapText.name(thing), about = words(c)
            Spoken.say(about.hasPrefix(name) ? about : Spoken.joined([name, about]))
        }
    }
    private func words(_ c: MapModel.Cleaner?) -> String {
        let about = MapText.about(thing)
        return c.map { $0.isAll ? MapText.cleanIn($0.section.title) : about ?? ($0.byHand >= MapModel.worth ? MapText.cleanIn($0.section.title, part: $0.size, byHand: $0.byHand) : MapText.cleanIn($0.section.title, part: $0.size)) } ?? about ?? MapText.placed(MapText.name(thing), thing, home: app.workspace.home.path)
    }
    @ViewBuilder private var reveal: some View {
        if !thing.paths.isEmpty { Button(MapText.reveal) { thing.reveal() }.buttonStyle(CubeButtonStyle(isQuiet: true)).keyboardShortcut("r", modifiers: [.command, .shift]) }
    }
    private func go(_ c: MapModel.Cleaner) -> some View { Button(tr("Bölimga ötiş")) { app.lead(to: c) }.buttonStyle(CubeButtonStyle()) }
}

extension AppModel {
    /// The list beside the map. What has no name of its own stands where its size puts it, and under all the others where sizes don't count.
    var mapRows: [DiskThing] {
        let query = inside.query.trimmingCharacters(in: .whitespaces), all = map.things.filter { $0.kind != .free && $0.size > 0 }
        let order = self[.map].order, isOut = { (t: DiskThing) in t.kind == .small && order.column != .size }
        let rows = order.sorted(all.filter { !isOut($0) }) { ($0.size, nil, MapText.name($0)) } + all.filter(isOut)
        return query.isEmpty ? rows : rows.filter { MapText.name($0).localizedStandardContains(query) }
    }
}
