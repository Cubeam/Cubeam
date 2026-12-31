import CubeamCore
import SwiftUI

/// Where the pointer and the keys are. The cube and the names each tell of themselves, and neither may wipe out what the other said.
@MainActor @Observable
final class CubeTouch {
    var overCube: CubeHit?
    var overName: CubeHit?
    var key: CubeHit?
    /// The cube is not where its names point.
    var isAway = false
    /// The light stands behind the cube, and no other words are to be seen.
    var isAlone = false
    /// The search of the list is open, and what is typed goes there.
    var isFinding = false
    var lit: CubeHit? { key ?? overName ?? overCube }
    var piece: CubePart? { lit?.piece }
    /// The place of the app that is pointed at.
    var app: String? { if case .app(let path) = lit { path } else { nil } }
    var spot: InsideFacts.Spot? { if case .spot(let s) = lit { s } else { nil } }

    func point(_ hit: CubeHit?) {
        if hit != overCube { overCube = hit }
        // Whoever takes the mouse again has left the keys.
        if hit != nil, key != nil { key = nil }
    }
    func name(_ hit: CubeHit, _ isOver: Bool) {
        if isOver { overName = hit; key = nil } else if overName == hit { overName = nil }
    }
    func forget() { (overCube, overName, key) = (nil, nil, nil) }
}

/// The one room of the cube. It is the same cube beside the greeting, on "Umumiy" and on the page of each of its pieces, and only the words around it change.
struct CubeRoom: View {
    @Environment(AppModel.self) private var app
    @State private var hand = CubeHand()
    @State private var touch = CubeTouch()
    /// The first page is there with the window. Those after it come while the cube moves.
    @State private var isFirst = true

    var body: some View {
        // What is moved or erased is counted by the work itself, so the screen asks it a few times a second.
        let page = app.page, model = app[app.isWelcome ? .home : app.current]
        TimelineView(.animation(minimumInterval: 0.2, paused: model.phase != .cleaning && !model.isErasing && app.openPart.map { ![.cleaning, .erasing].contains(app.stage($0)) } ?? true)) { _ in
            GeometryReader { geo in
                // Asked here once more: a page that opened in the very moment the window came was now and then not passed on.
                let at = CubeLayout(geo.size), page = app.page
                ZStack {
                    CubeView(facts: page == .update ? app.cube.telling : app.cube, inside: app.insideFacts, days: app.days, map: app.orbits, rising: app.rising, news: page == .update ? app.updates.news : nil, hover: hover, look: AppPictures.Look.shared.count, isLoose: app.isAtCube && [.start, .found, .free].contains(app.cubeStage) && app.working == 0, hand: hand, touch: touch, press: press)
                        .accessibilityHidden(true)
                        .onContinuousHover { phase in
                            if case .active(let p) = phase, app.page != .update { touch.point(hand.point(at: p).flatMap(known)) } else { touch.point(hand.point(at: nil)) }
                        }
                    Group {
                        switch page {
                        case .update: UpdatePage(at: at)
                        case .welcome: WelcomeView()
                        case .home: CubeHome(touch: touch, at: at)
                        case .part(let part): InsideView(part: part, open: app.inside.list, touch: touch, at: at)
                        case .history: HistoryView(at: at)
                        case .search: SearchView(model: app[.search], at: at)
                        case .assistant: AssistantView(model: app[.assistant], at: at)
                        }
                    }
                    .modifier(ComesInTurn(isAtOnce: isFirst))
                    .id("\(page)\(app.language)")
                    .transition(app.listed == nil ? .words : .list)
                }
            }
        }
        .ignoresSafeArea()
        .background { SwipeBack { if ![.home, .welcome, .update].contains(app.page) { app.goBack() } }.accessibilityHidden(true) }
        .modifier(FollowedByMusic())
        .modifier(SpokenPage())
        .onChange(of: page) {
            isFirst = false
            touch.forget()
            app.inside.asks = false
            // A sheet about the Trash belongs to its own page.
            if let s = app.trashSheet, s != app.current, CubePart(s) == nil || CubePart(s) != app.openPart { app.trashSheet = nil }
        }
        .sheet(isPresented: Binding(get: { app.trashSheet != nil }, set: { if !$0 { app.trashSheet = nil } })) {
            if let s = app.trashSheet { TrashSheet(section: s, removed: app.inTrash(s), gone: app.goneForGood(s)).presentationBackground(.dialog) }
        }
        .onChange(of: app.inside.list) { touch.forget() }
    }

    /// Beside its list a piece leans out all the time, and of the apps on it the one that is pointed at comes out.
    private var hover: CubeHit? { app.listed.map { touch.app.map(CubeHit.app) ?? .piece($0) } ?? touch.lit }
    /// Only what leads somewhere lights up.
    private func known(_ hit: CubeHit) -> CubeHit? {
        guard let p = hit.piece else { return hit }
        if case .app = hit, app.listed == .apps { return app.stage(.apps) == .found ? hit : nil }
        guard app.isAtCube else { return nil }
        return app.cubeMenu.contains(p) ? hit : nil
    }
    private func press(_ hit: CubeHit?) {
        switch hit {
        case nil: if app.openPart == .disk { app.map.drop() }
        // Beside a list the piece itself is the way back, and the apps on it lead to their rows.
        case .piece(let p): if known(.piece(p)) != nil { app.open(p) } else if app.listed != nil { app.goHome() }
        case .app(let path): if known(.app(path)) != nil { app.lead(to: path) } else if app.listed != nil { app.goHome() }
        case .spot(let s): app.open(s)
        }
    }
}

extension EnvironmentValues {
    /// How many parts of the page are made already.
    @Entry var madeParts = Int.max
}

/// Makes a page in several steps while its words cannot be seen yet. All of them in one step would hold the cube still for four or five pictures, just after the press.
private struct ComesInTurn: ViewModifier {
    @State private var made: Int
    init(isAtOnce: Bool) { _made = State(initialValue: isAtOnce ? .max : 0) }
    func body(content: Content) -> some View {
        content.environment(\.madeParts, made).task {
            // One for each picture, and long over when the first word is seen.
            while made < InTurn<EmptyView>.last {
                try? await Task.sleep(for: .milliseconds(16))
                if Task.isCancelled { return }
                made += 1
            }
            made = .max
        }
    }
}

/// A part of a page that is made in its turn: the lower the sooner. What stands beside it in a row or a column moves when it comes, and all that is over before anything of the page is seen.
struct InTurn<Content: View>: View {
    static var last: Int { 12 }
    let turn: Int
    @ViewBuilder let content: Content
    @Environment(\.madeParts) private var made
    init(_ turn: Int, @ViewBuilder content: () -> Content) { self.turn = turn; self.content = content() }
    var body: some View { if made >= min(turn, Self.last) { content } }
}

private struct Faint: ViewModifier {
    let share: Double
    func body(content: Content) -> some View { content.opacity(share) }
}

private extension AnyTransition {
    /// The words of the next page come when the pieces have nearly found their places.
    /// They are never quite away: macOS draws words only when they can be seen, and all of them at once would hold the pieces up on their way.
    static var words: AnyTransition { come(after: 0.45) }
    /// Beside a list only one piece is left, and the others are gone sooner than that.
    static var list: AnyTransition { come(after: 0.16) }
    private static func come(after wait: Double) -> AnyTransition {
        .asymmetric(insertion: .modifier(active: Faint(share: 0.001), identity: Faint(share: 1)).animation(.easeOut(duration: 0.35).delay(wait)), removal: .opacity.animation(.easeIn(duration: 0.15)))
    }
}

extension AppModel {
    func open(_ p: CubePart) {
        guard isAtCube, cubeStage != .asking, let s = p.section else { return }
        withAnimation(.easeInOut(duration: 0.35)) { open(row: s) }
    }
    /// An app that was pressed on the cube: the list of the apps opens, or stands there already, and goes to its row. Nothing is ticked or started.
    func lead(to path: String) {
        let isFresh = listed != .apps
        if isFresh { open(CubePart.apps) }
        guard openPart == .apps else { return }
        // A word above the list or a search may keep its row away.
        if !flat(.apps).apps.contains(where: { $0.app.url.path == path }) { (inside.only, inside.query) = (nil, "") }
        inside.goal = .init(path: path, isFresh: isFresh)
    }
    /// A press on a piece of the opened one leads to its list, and beside a list back from it.
    func open(_ spot: InsideFacts.Spot) {
        guard let p = openPart, !p.opensAsList, stage(p) == .found else { return }
        withAnimation(.easeInOut(duration: 0.35)) {
            guard inside.list == nil else { return inside.show(nil) }
            switch spot {
            case .part(let i): let all = shelves(p); if all.indices.contains(i), all[i].size > 0 { inside.show(.reason(all[i].id)) }
            case .rest: if rest(p).count > 0 { inside.show(.rest) }
            case .ice: inside.show(.ice)
            case .thing(OrbitFacts.middle): map.climb()
            case .thing(OrbitFacts.group): if let first = CubeCanvas.gathered { map.gather(from: first) }
            case .thing(let id): if let thing = map.things.first(where: { $0.id == id }) { if let way = map.way(on: thing) { open(way.section, at: way.path) } else { map.press(thing) } }
            }
        }
    }
    func goHome() { withAnimation(.easeInOut(duration: 0.35)) { current = .home } }
    /// One step: from a list to its cube, from what stands out of the cube to the whole of it, from a folder to the one above it, from the history to the disk, and from there to the home page.
    func goBack() {
        withAnimation(.easeInOut(duration: 0.35)) {
            if current == .history { current = .map }
            else if openPart != nil, inside.list != nil, openPart?.opensAsList != true { inside.show(nil) }
            else if openPart == .disk, !map.isAtTop || map.picked != nil { map.climb() } else { current = .home }
        }
    }
}

/// Words about a clean-up, the same on every page of the cube.
enum CubeWords {
    @MainActor static func amount(_ meter: EraseMeter?, isErasing: Bool) -> String {
        if let p = meter?.progress, let first = p.closing.first { return p.closing.count == 1 ? tr("\(first) yopilmoqda") : tr("\(p.closing.count) ta ilova yopilmoqda") }
        guard let p = meter?.progress else { return isErasing ? tr("Savatdan öçirilmoqda") : tr("Tozalanmoqda") }
        let size = Format.progress(p.bytes, of: p.total)
        return size.done + " " + size.rest
    }
    @MainActor static func count(_ meter: EraseMeter, isErasing: Bool) -> String {
        let p = meter.progress
        if !p.closing.isEmpty { return p.isClosingLate ? tr("Ilova saqlaş haqida sörayotgan bölişi mumkin") : " " }
        if meter.wasStopped { return tr("Joriy fayldan keyin töxtatiladi") }
        let done = isErasing ? tr("\(p.count) tadan \(p.finished) tasi öçirildi") : tr("\(p.count) tadan \(p.finished) tasi tozalandi")
        guard let s = meter.secondsLeft(at: AppModel.uptime) else { return done }
        return done + ", " + (s < 60 ? tr("\(s) soniya qoldi") : tr("\(Int((Double(s) / 60).rounded(.up))) daqiqa qoldi"))
    }
    /// How a clean-up ended: the room that came free, or how much waits in the Trash when none did.
    static func result(_ o: Outcome) -> String {
        if o.removed.isEmpty { return tr("Fayllar köçirilmadi") }
        return o.cleared > 0 ? free(o) : tr("\(Format.size(CleanPlan.sum(o.trashed.map(\.item)))) Savatga köçirildi")
    }
    /// Under it. Nothing to say while all of it lies in the Trash: the line above the button tells of that.
    static func under(_ o: Outcome, goal: RoomGoal? = nil) -> String { o.removed.isEmpty || o.cleared == 0 ? " " : room(o, goal: goal) }
    static func room(_ o: Outcome) -> String {
        if o.tellsHeld { return held(o.held) }
        guard let r = o.room else { return " " }
        guard o.hasMadeRoom else { return tr("Böş joy macOS hisobida hali özgarmadi") }
        let before = Format.size(r.before), after = Format.size(r.after)
        // "It was 102 GB, now it is 102 GB" would read as if nothing had happened.
        return before == after ? tr("\(after) böş") : tr("Böş joy \(before) dan \(after) ga yetdi")
    }
    /// Why less came free than was erased. Said only of what was proven file by file.
    static func held(_ h: [HeldRoom]) -> String {
        h.isByMacOS ? tr("\(Format.size(h.bytes)) joyni macOS nusxasi egallab turibdi. Nusxa keyinroq avtomatik öçiriladi") : tr("\(Format.size(h.bytes)) joyni disk nusxasi egallab turibdi. Joy nusxa öçirilganda böşaydi")
    }
    /// "Free" is said only when macOS really counts more room than before.
    static func free(_ o: Outcome) -> String {
        // Whoever asked for room is told what there really is more of, not what the files weighed. What other programs have freed meanwhile is not counted.
        // The same where a snapshot keeps a part of it.
        if o.isForGood || o.tellsHeld, o.hasMadeRoom, let r = o.room { return tr("\(Format.size(min(r.gained, o.cleared))) joy böşatildi") }
        return o.hasMadeRoom ? tr("\(Format.size(o.cleared)) joy böşatildi") : tr("\(Format.size(o.cleared)) öçirildi")
    }
    /// Beside what they wanted.
    static func room(_ o: Outcome, goal: RoomGoal?) -> String {
        guard let goal, goal.want > 0, let r = o.room, o.hasMadeRoom, goal.isMet(r.after) || !o.tellsHeld else { return room(o) }
        return goal.isMet(r.after) ? tr("Böş joy \(Format.size(r.after)) ga yetdi, \(Format.size(goal.want)) uçun yetarli") : tr("Böş joy \(Format.size(r.after)) ga yetdi, yana \(Format.size(goal.whole - r.after)) kerak")
    }
}

/// The figure above the cube.
struct CubeFigure: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .font(.ui(fitting: 34, .light, digits: true))
            .foregroundStyle(CubeInk.strong)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .contentTransition(.numericText())
            .accessibilityAddTraits(.isHeader)
    }
}

/// What is on its way now, above the button that stops it.
struct CubeProgress: View {
    /// Keeps the bar off the button under it in a small window, and the words above it off the lowest name: `Cubeam --inside` measures that.
    static let lift: CGFloat = 4
    let name: String, done: Double
    var body: some View {
        VStack(spacing: 6) {
            // A name of any length must not move what is below it.
            Text(name.isEmpty ? " " : tr("Hozir: \(name)")).font(.ui(.note)).foregroundStyle(CubeInk.soft).lineLimit(1).truncationMode(.middle)
            ProgressLine(done: done).frame(width: 300)
        }
        .padding(.bottom, Self.lift)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// How many of the sections have been read, above the button that stops it.
struct CubeSurvey: View {
    let survey: AppModel.Survey
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        VStack(spacing: 6) {
            Text(survey.line).font(.ui(.note, digits: true)).foregroundStyle(CubeInk.soft).lineLimit(1).minimumScaleFactor(0.8)
                // Two sentences fading into each other could not be read.
                .transaction { $0.animation = nil }
            HStack(spacing: 4) {
                ForEach(survey.all.indices, id: \.self) { i in
                    Capsule().fill(i < survey.done.count ? AnyShapeStyle(Palette.mark(scheme)) : AnyShapeStyle(.primary.opacity(0.10)))
                }
            }
            .frame(width: 300, height: 5)
        }
        .padding(.bottom, CubeProgress.lift)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// When a list was read, once that is no longer news, and the way to read it again.
struct CubeLooked: View {
    let isLooking: Bool, at: Date?
    /// Where the big button already says it.
    var canAsk = true
    let look: () -> Void
    var body: some View {
        if isLooking { LookingNow() } else {
            TimelineView(.everyMinute) { now in
                HStack(spacing: 12) {
                    if let at, now.date.timeIntervalSince(at) > 10 * 60 { Text(Format.looked(at, now: now.date)) }
                    if canAsk { Button(tr("Qayta tekşiriş"), action: look).buttonStyle(CubeLinkStyle()) }
                }
            }
        }
    }
}
