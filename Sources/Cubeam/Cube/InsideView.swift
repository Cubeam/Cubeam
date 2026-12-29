import CubeamCore
import SwiftUI

/// The words around an opened piece: what can go and why, and one button that does it. The rest is one press away, in the lists.
struct InsideView: View {
    let part: CubePart
    /// Handed down, so that the words can never be about another page than the cube beside them.
    let open: InsideModel.List?
    let touch: CubeTouch
    let at: CubeLayout
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var hasKeys: Bool
    /// The sheet with what the button will take. `isAsking` when the button itself has brought it up.
    @State private var plan: (isAsking: Bool, rows: [PlanSheet.Row])?
    @State private var isFreezing = false
    @State private var showsFailures = false

    var body: some View {
        let stage = app.stage(part), isListed = app.isListed(part), list = stage == .found && (isListed || !part.opensAsList) ? open : nil
        ZStack {
            if isListed {
                FlatListView(part: part, stage: stage, at: at).transition(.opacity)
            } else if let list {
                InsideList(part: part, list: list, at: at).transition(.opacity)
            } else if let facts = app.insideFacts {
                names(facts, stage)
                    .opacity(stage == .asking ? 0 : 1)
                    .allowsHitTesting(stage != .asking)
                    .accessibilityHidden(stage == .asking)
                    .transition(.opacity)
            }
            InsideTitle(part: part, stage: stage, list: list, spot: list == nil ? touch.spot ?? (part == .disk ? app.map.picked.map { .layer($0.id) } : nil) : nil) { showsFailures = true }
                .frame(width: min(620, at.size.width - 360))
                .position(x: at.middle, y: at.title)
            InsideFoot(part: part, stage: stage, list: list, at: at, look: { look(list) }) { press(list) }
            corners(stage, list)
        }
        .environment(\.isByTheCube, true)
        .animation(.easeInOut(duration: 0.3), value: stage)
        .animation(.easeInOut(duration: 0.3), value: list)
        .focusable(list == nil)
        .focusEffectDisabled()
        .focused($hasKeys)
        .onKeyPress(keys: [.downArrow, .rightArrow, .upArrow, .leftArrow], phases: [.down, .repeat]) { walk($0.key) }
        .onKeyPress(.space) { tick() }
        .onKeyPress(.return) {
            guard list == nil, let spot = keyed else { return .ignored }
            app.open(spot)
            return .handled
        }
        .onKeyPress(.escape) {
            // The one that is spoken of goes first.
            if touch.key != nil, app.map.picked == nil { touch.key = nil } else { app.goBack() }
            return .handled
        }
        .onAppear { hasKeys = true }
        .onChange(of: list) { if list == nil { hasKeys = true } }
        // In another folder the keys begin anew, or the first Esc there would only take away a mark that nobody sees.
        .onChange(of: app.map.path.last?.id) { touch.key = nil }
        .sheet(isPresented: Binding(get: { plan != nil }, set: { if !$0 { plan = nil } })) {
            // It stays about the list it came up on.
            PlanSheet(section: part.section ?? .junk, rows: plan?.rows ?? [], isAsking: plan?.isAsking ?? false) { items in plan = nil; app.clean(part, items) } cancel: { plan = nil }.presentationBackground(.dialog)
        }
        .sheet(isPresented: $isFreezing) {
            FreezeSheet(items: app.freezer.picked(in: list)) {
                isFreezing = false
                let from = list
                app.inside.show(nil)
                app.freezePicked(in: from)
            } cancel: { isFreezing = false }
            .presentationBackground(.dialog)
        }
        .sheet(isPresented: $showsFailures) {
            let failures = app.main(part).outcome.failures
            FailureSheet(failures: failures, retry: part != .ice && failures.contains(where: \.canRetry) ? { showsFailures = false; app.retry(part.section ?? .junk) } : nil) { showsFailures = false }
                .presentationBackground(.dialog)
        }
        #if DEBUG
        .task(id: stage == .found) {
            let env = ProcessInfo.processInfo.environment
            // `CUBEAM_HOVER=Library` holds the mouse over that name.
            if stage == .found, let word = env["CUBEAM_HOVER"] {
                try? await Task.sleep(for: .seconds(2))
                if let facts = app.insideFacts, let spot = app.names(part, facts).first(where: { $0.value.title == word })?.key { touch.name(.spot(spot), true) }
            }
            guard let word = env["CUBEAM_CONFIRM"], stage == .found, env["CUBEAM_WALK"]?.hasPrefix("home") != true else { return }
            try? await Task.sleep(for: .seconds(2))
            if part == .ice { isFreezing = true } else { look(list, isAsking: word == "ask") }
        }
        #endif
    }

    /// The one press. It asks only where the line above it could not say what it does.
    private func press(_ list: InsideModel.List?) {
        if part == .ice { return isFreezing = true }
        let items = app.going(part, in: list).flatMap(\.items)
        if app.asksFirst(items) { look(list, isAsking: true) } else { app.clean(part, items) }
    }
    private func look(_ list: InsideModel.List?, isAsking: Bool = false) { plan = (isAsking, app.planned(app.going(part, in: list))) }

    // MARK: Names

    private func names(_ facts: InsideFacts, _ stage: CubeStage) -> some View {
        let words = app.names(part, facts), all = facts.layers.isEmpty ? InsideBody.labels(facts, size: at.size) : []
        return ZStack {
            if !facts.layers.isEmpty { ColumnNames(facts: facts, words: words, at: at, touch: touch, keyed: hasKeys ? keyed : nil, isOpen: stage == .found) }
            ForEach(all.filter { words[$0.spot] != nil }, id: \.spot) { l in
                InsideName(words: words[l.spot]!, side: l.side, isLit: touch.spot == l.spot, isKeyed: keyed == l.spot && hasKeys, isOpen: stage == .found, room: room(l),
                           open: { app.open(l.spot) }, tick: { tick(l.spot) }, hover: { touch.name(.spot(l.spot), $0) })
                    .position(l.at)
            }
            // Without reasons the cube is whole, and one line under it says why.
            if facts.parts.isEmpty, facts.layers.isEmpty, stage == .found || stage == .start || stage == .scanning, let word = alone(stage) {
                Text(word).font(.ui(.body, .medium)).foregroundStyle(CubeInk.strong).position(x: at.middle, y: InsideBody.foot(facts, size: at.size) + 22)
            }
        }
        // They come when the pieces have found their places, and with every new folder again.
        .id(facts.way)
        .transition(reduceMotion ? .identity : .asymmetric(insertion: .opacity.animation(.easeOut(duration: 0.3).delay(0.35)), removal: .opacity.animation(.easeIn(duration: 0.1))))
    }
    /// How much room there is between a name and the edge of the window.
    private func room(_ l: InsideBody.Label) -> CGFloat {
        switch l.side { case .left: l.at.x - 16; case .right: at.size.width - l.at.x - 16; default: 260 }
    }
    private func alone(_ stage: CubeStage) -> String? { stage == .found && part != .disk && part != .ice && !app.isBare(part) ? part.section?.rowTitle : nil }

    // MARK: Corners

    private func corners(_ stage: CubeStage, _ list: InsideModel.List?) -> some View {
        CubeBar(page: .part(part), list: list) {
            if list == nil {
                if part == .agents { WatchBell().buttonStyle(CubeLinkStyle()).padding(.horizontal, 10) }
                if part == .disk, stage != .scanning { CubeWord(title: tr("Tarix")) { withAnimation(.easeInOut(duration: 0.35)) { app.showHistory() } } }
                if stage == .found, hasList { CubeWord(title: tr("Hammasi")) { withAnimation(.easeInOut(duration: 0.35)) { app.inside.show(.all) } } }
            } else {
                // A field to write in would touch the edge of the window, so it alone stands lower. What is beside it stays where it is on every page.
                FindField(text: Bindable(app.inside).query).padding(.top, 14)
            }
        }
    }
    private var hasList: Bool {
        switch part { case .disk: !app.map.isEmpty; case .ice: app.freezer.projects?.isEmpty == false; default: app.lists(part).contains { !app[$0].items.isEmpty } }
    }

    // MARK: Keys

    private var keyed: InsideFacts.Spot? { if case .spot(let s) = touch.key { s } else { nil } }
    private func walk(_ key: KeyEquivalent) -> KeyPress.Result {
        guard app.stage(part) == .found, app.inside.list == nil, let facts = app.insideFacts else { return .ignored }
        guard facts.layers.isEmpty else { return walk(key, over: facts.layers) }
        let step = key == .downArrow || key == .rightArrow ? 1 : -1, words = app.names(part, facts), all = InsideBody.labels(facts, size: at.size).map(\.spot).filter { words[$0] != nil }
        guard !all.isEmpty else { return .ignored }
        let now = keyed.flatMap(all.firstIndex)
        touch.key = .spot(now.map { all[($0 + step + all.count) % all.count] } ?? (step > 0 ? all[0] : all[all.count - 1]))
        return .handled
    }
    /// Over the columns as they stand: each key leads to the next one on that side, and the first key to the largest thing.
    private func walk(_ key: KeyEquivalent, over all: [InsideFacts.Layer]) -> KeyPress.Result {
        let plan = DiskColumns(shares: all.map(\.share), hasRest: all.last?.isRest == true)
        let now = keyed.flatMap { spot in all.firstIndex { .layer($0.id) == spot } }, x: Float = key == .leftArrow ? -1 : key == .rightArrow ? 1 : 0, z: Float = key == .upArrow ? -1 : key == .downArrow ? 1 : 0
        guard let to = now.map({ plan.next(to: $0, x: x, z: z) { !all[$0].isFree } }) ?? all.firstIndex(where: { !$0.isFree }) else { return .handled }
        touch.key = .spot(.layer(all[to].id))
        return .handled
    }
    private func tick() -> KeyPress.Result {
        guard app.inside.list == nil, let spot = keyed else { return .ignored }
        tick(spot)
        return .handled
    }
    private func tick(_ spot: InsideFacts.Spot) {
        let all = app.shelves(part)
        guard app.stage(part) == .found else { return }
        if case .part(let i) = spot, all.indices.contains(i) { withAnimation(.snappy(duration: 0.25)) { app.toggle(all[i]) } } else { app.open(spot) }
    }
}

extension InsideBody {
    /// The lowest point of a cube that has come to rest.
    static func foot(_ facts: InsideFacts, size: CGSize) -> CGFloat {
        var facts = facts
        facts.view = .page
        let body = rest(facts, size: size), camera = CubeCamera(size: size)
        return body.stands.map { body.reach($0, in: camera).maxY }.max() ?? size.height / 2
    }
}

/// The name of a reason beside its piece, with how much there is and a tick for all of it.
struct InsideName: View {
    struct Words: Equatable {
        let title: String, figure: String
        /// nil where there is nothing to tick.
        let tick: TickState?
        /// On the disk a small arrow tells what can be opened from what is one thing.
        var leads = false
        /// It is spoken of, or another one is.
        var isPicked = false, isFaint = false
        /// It stands on a light column, not on a blue one.
        var isLight = false
        /// The free room is none.
        var isThing = true
    }
    let words: Words
    let side: InsideBody.Label.Side
    let isLit: Bool, isKeyed: Bool
    /// Leads to its list.
    let isOpen: Bool
    let room: CGFloat
    let open: () -> Void, tick: () -> Void, hover: (Bool) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Color.clear.frame(width: 0, height: 0).overlay(alignment: alignment) {
            HStack(spacing: 6) {
                if side == .right || side == .below { box }
                name
                if side == .left { box } else if side == .below { box.hidden() }
            }
            .frame(maxWidth: room, alignment: alignment)
            .fixedSize()
            .overlay { if isKeyed { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(CubeInk.mark, lineWidth: 2) } }
            .onHover(perform: hover)
        }
    }

    private var alignment: Alignment { switch side { case .left: .trailing; case .right: .leading; case .above: .bottom; case .below: .top; case .upon, .clear: .center } }
    private var text: HorizontalAlignment { switch side { case .left: .trailing; case .right: .leading; default: .center } }

    private var name: some View {
        Button(action: open) {
            VStack(alignment: text, spacing: 1) {
                Text(words.title).font(.ui(.body, .medium)).lineLimit(1).truncationMode(.middle).frame(maxWidth: max(80, room - 60), alignment: Alignment(horizontal: text, vertical: .center)).fixedSize()
                    .foregroundStyle(side == .upon ? AnyShapeStyle(Color([0.03, 0.10, 0.28])) : isLit ? AnyShapeStyle(CubeInk.mark) : AnyShapeStyle(CubeInk.strong))
                Text(words.figure).font(.ui(.note, digits: true)).contentTransition(.numericText())
                    .foregroundStyle(side == .upon ? AnyShapeStyle(Color([0.03, 0.10, 0.28])) : isLit ? AnyShapeStyle(CubeInk.strong) : AnyShapeStyle(CubeInk.soft))
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 4)
            .contentShape(Rectangle())
            // Wider than the words, and still nothing moves when it comes.
            .background { RoundedRectangle(cornerRadius: 10, style: .continuous).fill(scheme == .dark ? Color.white.opacity(0.20) : .white.opacity(0.70)).padding(.horizontal, -6).opacity(isLit && side != .upon ? 1 : 0) }
        }
        .buttonStyle(.plain)
        .allowsHitTesting(isOpen)
        .focusable(false)
        .animation(.easeOut(duration: 0.18), value: isLit)
        .accessibilityLabel(words.title)
        .accessibilityValue(words.figure)
    }
    @ViewBuilder private var box: some View {
        if let state = words.tick {
            Button(action: tick) {
                Tick(isOn: state != .off, isMixed: state == .mixed).padding(6).contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .allowsHitTesting(isOpen)
            .focusable(false)
            .accessibilityLabel(words.title)
            .accessibilityAddTraits(state == .on ? .isSelected : [])
        }
    }
}

private struct FindField: View {
    @Binding var text: String
    @FocusState private var isOn: Bool
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .medium)).foregroundStyle(CubeInk.soft)
            TextField(tr("Qidiruv"), text: $text, prompt: .noPrompt).textFieldStyle(.plain).font(.ui(.body)).hint(tr("Qidiruv"), isShown: text.isEmpty).focused($isOn)
                .onKeyPress(.escape) {
                    guard !text.isEmpty else { return .ignored }
                    text = ""
                    return .handled
                }
            if !text.isEmpty {
                Button { text = "" } label: { Image(systemName: "xmark.circle.fill").font(.system(size: 12)).foregroundStyle(CubeInk.soft) }.buttonStyle(.plain).accessibilityLabel(tr("Tozalaş"))
            }
        }
        .padding(.horizontal, 12)
        .frame(width: 214, height: 34)
        .background(.white.opacity(scheme == .dark ? 0.09 : 0.55), in: Capsule())
        .contentShape(Capsule())
        .onTapGesture { isOn = true }
    }
}

// MARK: The figure and its line

private struct InsideTitle: View {
    let part: CubePart
    let stage: CubeStage
    let list: InsideModel.List?
    let spot: InsideFacts.Spot?
    let showFailures: () -> Void
    @Environment(AppModel.self) private var app
    @Environment(Watch.self) private var watch

    var body: some View {
        let m = app.main(part)
        VStack(spacing: 5) {
            CubeFigure(title(m)).animation(.snappy(duration: 0.3), value: app.goingSize(part, in: nil)).animation(.snappy(duration: 0.2), value: pointed?.id)
            under(m)
                .font(.ui(.body))
                .foregroundStyle(CubeInk.soft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                // Always there, so that nothing moves when the line has nothing to say.
                .frame(height: 20)
        }
    }

    /// The piece of the disk under the mouse. While it is there the page is about it.
    private var pointed: Layer? {
        guard part == .disk, stage == .found, list == nil, case .layer(let id) = spot else { return nil }
        return app.map.layers.first { $0.id == id }
    }

    private func title(_ m: SectionModel) -> String {
        let o = m.outcome, f = app.freezer
        if let list { return part.opensAsList ? part.section?.rowTitle ?? "" : app.name(of: list, in: part) }
        switch stage {
        case .start: return tr("Tekşiruv ötkazilmagan")
        case .scanning: return m.progress.bytesFound == 0 ? tr("Tekşirilmoqda") : part == .disk ? tr("\(Format.size(m.progress.bytesFound)) ölçandi") : tr("\(Format.size(m.progress.bytesFound)) topildi")
        case .found: return found()
        case .cleaning: return part == .ice ? f.current?.name ?? (f.share < 1 ? tr("Yakunlanmoqda") : tr("Muzladi")) : CubeWords.amount(m.meter, isErasing: false)
        case .erasing: return part == .ice ? tr("Muz tekşirilmoqda") : CubeWords.amount(m.meter, isErasing: true)
        case .trash:
            if part == .ice, o.removed.isEmpty { return f.fresh.isEmpty ? tr("Loyihalar muzlatilmadi") : tr("Muzlatiş yakunlanmadi") }
            return part == .ice ? tr("\(Format.size(CleanPlan.sum(app.trashed(part).map(\.item)))) Savatga köçirildi") : CubeWords.result(o)
        // Of the frozen projects only: everything else is asked about in its own sheet.
        case .asking: return tr("\(Format.size(app.trashed(part).reduce(0) { $0 + $1.item.size })) butunlay öçiriladi")
        case .free: return part == .ice ? tr("\(o.removed.count) ta loyiha muzda") : CubeWords.result(o)
        }
    }

    private func found() -> String {
        if part == .disk {
            if let pointed, !pointed.isFree { return Format.size(pointed.size) }
            if app.map.isAtTop { return app.map.layers.first(where: \.isFree).map { tr("\(Format.size($0.size)) böş") } ?? MapText.disk }
            return app.map.focus.map { Format.size($0.size) } ?? ""
        }
        if app.isRefused(part) { return tr("Körişga ruxsat yöq") }
        if app.isBare(part) { return tr("Katta fayllar aniqlanmadi") }
        let on = app.goingSize(part, in: nil), all = app.shelves(part).reduce(0) { $0 + $1.size }
        if part == .ice {
            if on > 0 { return tr("\(Format.size(on)) böşaydi") }
            if app.freezer.projects == nil { return tr("\(app.freezer.inside.count) ta loyiha muzda") }
            return all > 0 ? tr("\(Format.size(all)) böşaşi mumkin") : tr("Muzlatiş uçun loyihalar aniqlanmadi")
        }
        if on > 0 { return tr("\(Format.size(on)) tanlandi") }
        return all > 0 ? tr("\(Format.size(all)) keraksiz fayl") : tr("Keraksiz fayllar aniqlanmadi")
    }

    @ViewBuilder private func under(_ m: SectionModel) -> some View {
        if let list { if part.opensAsList, app.flat(part).near > 0 || app.lists(part).allSatisfy({ app[$0].missed == nil }) { FlatLine(part: part) } else { Text(about(list)) } } else if let spot, stage == .found, let word = app.detail(spot, of: part) { PlacedLine(words: word, place: place(spot)) } else {
            switch stage {
            case .start: Text(app.isLooking(m.section) ? tr("Tekşirilmoqda") : m.notice?.text ?? " ")
            case .scanning:
                Text(m.progress.path.isEmpty ? tr("Boşlanmoqda") : m.progress.path.replacingOccurrences(of: app.workspace.home.path, with: "~")).truncationMode(.middle)
            case .found:
                HStack(spacing: 12) {
                    // Its name is in the title already.
                    if m.notice != nil || !app.isBare(part) { Text(m.notice?.text ?? whole).help(m.notice == nil ? folder ?? "" : "") }
                    if part == .disk { if app.map.isStale { Text(MapText.stale) } }
                    if m.notice == nil || m.phase == .results {
                        CubeLooked(isLooking: app.isLooking(m.section), at: part == .disk || part == .ice ? nil : m.readAt, canAsk: hasLeft || app.isBare(part)) { app.rescan(part) }
                    }
                }
            case .cleaning, .erasing:
                if part == .ice { Text(stage == .erasing ? " " : app.freezer.isStopping ? tr("Töxtatilmoqda") : app.freezer.step.word).opacity(app.freezer.current == nil ? 0 : 1) }
                else if let meter = m.meter { Text(CubeWords.count(meter, isErasing: stage == .erasing)) }
            case .trash, .free:
                if part == .ice {
                    HStack(spacing: 10) {
                        Text(m.notice?.text ?? ended(m.outcome))
                        if !m.outcome.failures.isEmpty { Button(tr("\(m.outcome.failures.count) tasi öçirilmadi"), action: showFailures).buttonStyle(CubeLinkStyle()) }
                    }
                } else { ResultLines(app: app, watch: watch, model: m).under(ended(m.outcome), showFailures: showFailures) }
            case .asking: Text(tr("Loyihalar muzda saqlanadi, Savatdagi asli öçiriladi"))
            }
        }
    }
    /// Where the one that is spoken of lies: its name need not be that of its folder.
    private func place(_ spot: InsideFacts.Spot) -> String? {
        guard let thing = app.map.picked, spot == .layer(thing.id), !thing.paths.isEmpty else { return nil }
        return MapText.placed(MapText.name(thing), thing, home: app.workspace.home.path)
    }
    /// The same of the folder that is open.
    private var folder: String? {
        guard part == .disk, !app.map.isAtTop, let thing = app.map.focus, !thing.paths.isEmpty else { return nil }
        return MapText.placed(MapText.name(thing), thing, home: app.workspace.home.path)
    }
    /// The big button says it where nothing is left.
    private var hasLeft: Bool { part == .disk || app.shelves(part).contains { $0.size > 0 } }

    private var whole: String {
        let section = part.section?.rowTitle ?? ""
        switch part {
        case .disk:
            guard let root = app.map.path.first else { return section }
            return app.map.isAtTop ? tr("\(section), jami \(Format.size(root.size))") : app.map.focus.map { MapText.name($0) + ", " + MapText.share(Double($0.size) / Double(max(1, root.size))) } ?? section
        case .ice:
            let count = app.shelves(.ice).reduce(0) { $0 + $1.count }
            return count > 0 ? tr("\(count) ta eski loyiha aniqlandi") : app.freezer.projects == nil ? tr("Uzoq vaqt oçilmagan loyihalar aniqlanadi") : tr("5 MB dan katta loyiha papkalari tekşirildi")
        default:
            if app.isRefused(part) { return tr("Bu bölimni tekşiriş uçun diskka ruxsat kerak") }
            let sum = app.whole(part)
            // "Nothing was found" above a sum would leave whoever reads it asking what that sum is.
            if sum > 0, !hasLeft { return app.restLine(part) }
            return sum > 0 ? tr("\(section), jami \(Format.size(sum))") : section
        }
    }
    private func about(_ list: InsideModel.List) -> String {
        let section = part.section?.rowTitle ?? "", all = app.shelves(part)
        switch list {
        case .all:
            if part == .disk { return (app.map.isAtTop ? section : app.map.focus.map(MapText.name) ?? section) + ", " + Format.size((app.map.focus?.size ?? 0) - (app.map.isAtTop ? app.map.layers.first(where: \.isFree)?.size ?? 0 : 0)) }
            if let missed = app.lists(part).lazy.compactMap({ app[$0].missed }).first { return tr("“\(missed)” içida keraksiz fayllar aniqlanmadi") }
            return section + ", " + Format.size(app.whole(part))
        case .reason(let r): return r.why.text + ", " + Format.size(all.first { $0.id == r }?.size ?? 0)
        case .rest:
            if part == .disk { return (app.map.isAtTop ? section : app.map.focus.map(MapText.name) ?? section) + ", " + Format.size(app.map.others.reduce(0) { $0 + $1.size }) }
            return app.restWhy(part) + ", " + Format.size(app.rest(part).size)
        case .ice: return tr("Siqilgan loyihalar") + ", " + tr("\(Format.size(app.freezer.saved)) böşagan")
        }
    }
    private func ended(_ o: Outcome) -> String {
        if part == .ice {
            func pressed(_ list: [Removed]) -> Int64 { list.reduce(0) { n, r in if case .project(let f) = r.item.kind { n + f.archiveSize } else { n } } }
            guard !o.removed.isEmpty else { return " " }
            if stage == .free, o.tellsHeld { return CubeWords.held(o.held) }
            return tr("\(o.removed.count) ta loyiha \(Format.size(o.bytes)) dan \(Format.size(pressed(o.removed))) ga siqildi")
        }
        let how = CubeWords.under(o)
        // Taking an app away is not cleaning.
        let apps = o.removed.filter { if case .application = $0.item.kind { true } else { false } }
        guard part == .apps, !apps.isEmpty else { return how }
        return (apps.count == 1 ? tr("\(apps[0].item.name) öçirildi") : tr("\(apps.count) ta ilova öçirildi")) + (how == " " ? "" : ". " + how)
    }
}

/// What something is called and how much of the whole it is. Whoever points at that is told where it lies.
private struct PlacedLine: View {
    let words: String, place: String?
    @State private var isOver = false
    var body: some View {
        // As wide as the longer of the two, or it would slip away from the pointer.
        ZStack {
            Text(words).opacity(isOver && place != nil ? 0 : 1)
            if let place { Text(place).opacity(isOver ? 1 : 0) }
        }
        .truncationMode(.middle)
        .contentShape(Rectangle())
        .onHover { isOver = $0 }
        .animation(.easeOut(duration: 0.15), value: isOver)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(place.map { words + ". " + $0 } ?? words)
    }
}

extension FreezeProgress.Step {
    var word: String {
        switch self {
        case .looking: tr("Tekşirilmoqda")
        case .pressing: tr("Siqilmoqda")
        case .checking: tr("Asli bilan soliştirilmoqda")
        case .laying, .done: tr("Asli Savatga köçirilmoqda")
        }
    }
}

// MARK: The button

/// The one button, and a line above it for what it will do or what is on its way. Only the freezer still has one more beside it.
private struct InsideFoot: View {
    let part: CubePart
    let stage: CubeStage
    let list: InsideModel.List?
    let at: CubeLayout
    let look: () -> Void
    let clean: @MainActor @Sendable () -> Void
    @Environment(AppModel.self) private var app
    @Environment(Watch.self) private var watch
    private static let command = UUID()

    var body: some View {
        let m = app.main(part)
        ZStack {
            Group {
                // The rows of a list end above this line. In a list that opened by itself they do not: all of it goes to the Trash, and the button says so.
                if let list { if saysPlan, list != .ice { planLine(list) } } else { line(m) }
            }
            .lineLimit(1).fixedSize(horizontal: stage != .cleaning && stage != .erasing, vertical: true).frame(width: 640).position(x: at.middle, y: at.line)
            CubeButtons(at: at) { left(m) } main: { main(m) } right: { right(m) }
            UndoKey(isOn: part != .ice && stage == .trash && !m.outcome.trashed.isEmpty) { app.putBack(m.section) }
        }
        .disabled(m.isReturning)
    }

    @ViewBuilder private func main(_ m: SectionModel) -> some View {
        Group {
            switch stage {
            case .start: Button(tr("Tekşiriş")) { app.scan(m.section) }.keyboardShortcut(.defaultAction).disabled(app.isLooking(m.section))
            case .scanning: Button(tr("Töxtatiş")) { app.cancel(m.section) }.keyboardShortcut(.cancelAction)
            case .found: found(m)
            case .cleaning, .erasing:
                if part == .ice { Button(tr("Töxtatiş")) { app.freezer.stop() }.keyboardShortcut(.cancelAction).disabled(stage == .erasing || app.freezer.isStopping || app.freezer.current == nil) }
                else { Button(tr("Töxtatiş")) { m.meter?.stop() }.keyboardShortcut(.cancelAction).disabled(m.meter.map { $0.wasStopped || $0.progress.isOver } ?? true) }
            // Without a key: what cannot be brought back is not to be pressed in passing.
            case .trash where part == .ice && !app.trashed(part).isEmpty: Button(tr("Joyni böşatiş")) { app.inside.asks = true }
            case .trash: Button(tr("Tayyor")) { app.close(part) }.keyboardShortcut(.defaultAction)
            case .asking: Button(tr("Butunlay öçiriş")) { app.inside.asks = false; app.eraseOriginals() }
            case .free: Button(tr("Tayyor")) { app.close(part) }.keyboardShortcut(.defaultAction)
            }
        }
    }

    @ViewBuilder private func found(_ m: SectionModel) -> some View {
        if part == .disk {
            if list == nil, let thing = app.map.picked {
                // Where Cubeam can clean it, there; otherwise the app that made it.
                if let c = cleaner { Button(tr("Bölimga ötiş")) { app.open(c.section, at: c.path) } }
                else if let a = thing.remover, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: a.id) { Button(tr("\(a.name)ʼni oçiş")) { NSWorkspace.shared.openApplication(at: url, configuration: .init()) } }
                else { finder(thing) }
            }
            else if app.map.isStale, list == nil { Button(tr("Qayta tekşiriş")) { app.scan(.map) } }
        }
        else if list == .ice { EmptyView() }
        else if app.isRefused(part) { Button(tr("Ruxsat beriş")) { AccessNote.openSettings() } }
        else if part == .ice, app.freezer.projects == nil { Button(tr("Tekşiriş")) { app.scan(.freezer) }.keyboardShortcut(.defaultAction).disabled(app.isLooking(.freezer)) }
        else {
            let size = app.goingSize(part, in: list), hasSome = list != nil || app.shelves(part).contains { $0.size > 0 }
            // Under a page without a row there is nothing to press.
            if size == 0, part.opensAsList, app.inside.query.isEmpty, app.flat(part).isEmpty { EmptyView() }
            else if size > 0 || hasSome {
                let isOff = size == 0 || part == .ice && (app.freezer.isBusy || need != nil), word = part == .ice ? tr("Muzlatiş") : saysPlan ? tr("Tozalaş") : tr("Savatga")
                // With ⌘: Return alone must not take anything away.
                Button(list == nil || size == 0 ? word : word + " " + Format.size(size), action: clean).keyboardShortcut(.return, modifiers: .command).disabled(isOff)
                    .preference(key: CleanCommand.Key.self, value: isOff ? nil : CleanCommand(title: word, id: Self.command, run: clean))
            } else { Button(tr("Qayta tekşiriş")) { app.rescan(part) }.disabled(app.isLooking(m.section)) }
        }
    }
    /// The section that cleans what is spoken of or the folder that is open, where that is worth a word.
    private var cleaner: MapModel.Cleaner? {
        guard !app.map.isAtTop || app.map.picked != nil, let thing = app.map.picked ?? app.map.focus, let c = MapModel.cleaner(of: thing, in: app.workspace) else { return nil }
        return c.isAll || MapText.about(thing) == nil && c.size >= 100_000_000 ? c : nil
    }
    private var hasRemover: Bool { app.map.picked?.remover.map { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0.id) != nil } ?? false }
    @ViewBuilder private func finder(_ thing: DiskThing) -> some View {
        if !thing.paths.isEmpty { Button(MapText.reveal) { thing.reveal() }.keyboardShortcut("r", modifiers: [.command, .shift]) }
    }
    /// Sections of junk: some of it goes for good and some to the Trash, so the line above the button says how much of each.
    private var saysPlan: Bool { part.saysPlan }
    @ViewBuilder private func planLine(_ list: InsideModel.List?) -> some View {
        let plan = CleanPlan(app.going(part, in: list).flatMap(\.items))
        if plan != CleanPlan([]) { PlanLine(plan: plan, look: look) }
    }
    /// The frozen copy is written while the original is still there. nil when there is room enough for it.
    private var need: Int64? {
        let picked = app.freezer.picked(in: list), need = picked.reduce(0) { $0 + $1.frozenSize } + Freezer.reserve
        return !picked.isEmpty && (app.disk?.free ?? .max) < need ? need : nil
    }

    @ViewBuilder private func left(_ m: SectionModel) -> some View {
        if stage == .asking { Button(tr("Bekor qiliş")) { app.inside.asks = false }.keyboardShortcut(.cancelAction) }
        // Beside another button. Alone it is the one in the middle.
        else if part == .disk, stage == .found, list == nil, let thing = app.map.picked, cleaner != nil || hasRemover { finder(thing) }
    }
    @ViewBuilder private func right(_ m: SectionModel) -> some View {
        if part == .ice, stage == .trash, !app.trashed(part).isEmpty { Button(tr("Tayyor")) { app.close(part) }.keyboardShortcut(.defaultAction) }
    }

    @ViewBuilder private func line(_ m: SectionModel) -> some View {
        switch stage {
        case .cleaning, .erasing:
            if part == .ice { if stage == .cleaning { CubeProgress(name: app.freezer.count > 1 ? tr("\(app.freezer.count) tadan \(app.freezer.place)-loyiha") : "", done: app.freezer.share) } }
            else if let p = m.meter?.progress { CubeProgress(name: p.name, done: p.done) }
        // How much there will be nobody knows beforehand, so the line only says that it goes on.
        case .scanning: ProgressLine(done: nil).frame(width: 300)
        case .found: if saysPlan, app.goingSize(part, in: nil) > 0 { planLine(nil) } else { Group { hint(m) }.font(.ui(.body)).foregroundStyle(CubeInk.soft) }
        case .trash, .free: if part != .ice { ResultLines(app: app, watch: watch, model: m).line }
        default: EmptyView()
        }
    }

    /// One thing more that can be done from here.
    @ViewBuilder private func hint(_ m: SectionModel) -> some View {
        if part == .disk {
            if let c = cleaner {
                let word = c.isAll ? MapText.cleanIn(c.section.title) : MapText.cleanIn(c.section.title, part: c.size)
                // The button under it leads there already.
                if app.map.picked != nil { Text(word) } else { Button(word) { app.open(c.section, at: c.path) }.buttonStyle(CubeLinkStyle()) }
            } else if let picked = app.map.picked {
                if let word = MapText.about(picked) { Text(word) }
            } else if app.map.isAtTop {
                VStack(spacing: 7) {
                    if let finder = app.map.finder, let more = app.map.finderMore { Text(MapText.finder(finder, more: more)) }
                    if app.asksForAccess, (app.map.map?.closed ?? 0) > 0 { Button(MapText.closed) { AccessNote.openSettings() }.buttonStyle(CubeLinkStyle()) }
                    else if !app.map.snapshots.isEmpty { SnapshotsLink() }
                }
            }
        } else if part == .ice, let need {
            Text(tr("Muzlatiş uçun \(Format.size(need)) böş joy kerak. Nusxa asli öçirilmasdan oldin yoziladi"))
        } else if app.isBare(part), !app.hasCopies {
            // Smaller files may still be there twice, and there is no list with that word above it.
            Button(tr("Bir xil fayllarni qidiriş")) { withAnimation(.easeInOut(duration: 0.35)) { app.inside.only = .copies } }.buttonStyle(CubeLinkStyle())
        } else if !app.isRefused(part), part != .ice || app.freezer.projects != nil, !app.shelves(part).contains(where: { $0.size > 0 }),
                  // Files that are there twice are on this very page.
                  let next = m.section.next.flatMap({ CubePart($0) == part ? $0.next : $0 }) {
            HStack(spacing: 10) {
                Text(tr("Keyingi bölim:"))
                Button(next.rowTitle) { withAnimation(.easeInOut(duration: 0.35)) { app.current = next } }.buttonStyle(CubeLinkStyle())
            }
        }
    }
}
