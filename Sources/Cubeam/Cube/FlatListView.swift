import CubeamCore
import SwiftUI

extension CubePart {
    /// Whoever presses these wants to see the things themselves, so the piece is not divided into its reasons first.
    var opensAsList: Bool { self == .apps || self == .large }
}

struct FlatKey: Equatable {
    let part: CubePart, only: Reason?, query: String, order: ListOrder, spots: [URL?], stamps: [Int], language: Language
}

extension AppModel {
    /// The list of this piece stands open beside it. Not while it is read for the first time, not where macOS lets nobody look, and not when there is nothing: there is no list then.
    func isListed(_ p: CubePart) -> Bool { p.opensAsList && ![.start, .scanning].contains(stage(p)) && !isRefused(p) && !isBare(p) }
    /// Not one large file on this Mac. The piece then stands shut in the middle, without a list and without words to choose from.
    func isBare(_ p: CubePart) -> Bool { p == .large && stage(p) == .found && hasNothing(p) }
    var listed: CubePart? { openPart.flatMap { isListed($0) ? $0 : nil } }

    /// Sorted once, and again only when something in it has changed: there may be thousands of rows.
    func flat(_ p: CubePart) -> FlatList {
        let query = inside.query.trimmingCharacters(in: .whitespaces), models = lists(p).map { self[$0] }, order = main(p).order
        let key = FlatKey(part: p, only: inside.only, query: query, order: order, spots: models.map(\.spot), stamps: models.map(\.stamp), language: language)
        if let known = inside.flat[p], known.key == key { return known.list }
        let list = p == .apps ? FlatList(apps: main(p).apps, only: key.only, query: query, order: order, isNear: { i in models.contains { $0.isAtSpot(i) } })
            : FlatList(files: models.flatMap { m in m.piles.flatMap(\.items) + m.rest.items }, only: key.only, query: query, order: order, isNear: { i in models.contains { $0.isAtSpot(i) } })
        inside.flat[p] = (key, list)
        return list
    }

    /// How many are shown and how much that is.
    fileprivate func tally(_ p: CubePart) -> String {
        let all = flat(p), only = inside.only
        if only == .copies, !hasCopies { return self[.copies].phase == .scanning ? tr("Tekşirilmoqda") : tr("Tekşiruv ötkazilmagan") }
        let count = p == .apps ? tr("\(all.apps.count) ta ilova") : only == .phones ? tr("\(all.files.count) ta nusxa") : tr("\(all.files.count) ta fayl"), size = Format.size(all.size)
        if all.isEmpty { return count }
        // Of apps that are gone their own row says how many.
        if all.apps.isEmpty, all.files.isEmpty { return size }
        guard only != nil || !inside.query.isEmpty else { return tr("\(count), jami \(size)") }
        // "Bir oy oçilmagan" says it all by itself.
        guard let only, p == .large else { return "\(count), \(size)" }
        return "\(count), \(size). \(only.why.text)"
    }
    /// The words above the list. Equal files are looked for only when somebody asks, and until then their word is the way to ask.
    fileprivate func words(_ p: CubePart) -> [Reason?] {
        let found = Set(lists(p).flatMap { self[$0].piles }.filter { !$0.isEmpty }.map(\.id))
        return FlatList.words(p == .apps ? FlatList.appWords : FlatList.fileWords, with: hasCopies ? found : found.union([.copies]), chosen: inside.only)
    }
    /// The list was read and has not a single row. The page then says so in one line, without a button and without heads over nothing.
    func hasNothing(_ p: CubePart) -> Bool {
        p.opensAsList && main(p).readAt != nil && inside.query.isEmpty && inside.only == nil && flat(p).isEmpty
    }
    /// Files are compared only when somebody asks for it.
    var hasCopies: Bool { self[.copies].readAt != nil && self[.copies].phase != .scanning }
}

private extension CleanItem {
    /// The list that has its tick.
    var home: Section { if case .copy = kind { .copies } else if case .largeFile = kind { .large } else { .apps } }
}

/// Everything of one section in one list, with its reasons as words above it. Beside it stands this piece of the cube, and what is ticked is seen on it.
/// Once its things are on their way it stays where it is, only paler, until they are back or gone.
struct FlatListView: View {
    let part: CubePart
    let stage: CubeStage
    let touch: CubeTouch
    let at: CubeLayout
    @Environment(AppModel.self) private var app
    /// How many rows are there. They come one by one while the words of the page cannot be seen yet: all of them at once would hold up the cube on its way.
    @State private var grown = 0
    private static let screenful = 24

    /// Another word or another order starts at the top.
    private struct Top: Hashable { let only: Reason?, order: ListOrder }

    var body: some View {
        let all = app.flat(part), only = app.inside.only, isOpen = stage == .found, choices = app.words(part)
        let left = at.list.left, right = at.list.right, words = at.title + 44, top = words + 38, foot = at.button - 26
        // Nothing shows under the button, nor under the line above it that tells what goes now.
        let line: CGFloat = [.cleaning, .erasing].contains(stage) ? foot - at.line + 26 : 0
        ZStack {
            // One word alone is no choice.
            if choices.count > 1 { InTurn(4) {
                Capsules(items: choices, chosen: only, title: { $0?.title.text ?? tr("Hammasi") }) { word in
                    withAnimation(.easeOut(duration: 0.2)) { app.inside.only = word }
                }
                .fixedSize()
                .position(x: at.middle, y: words + 14)
            } }
            VStack(spacing: 0) {
                // A search that finds nothing keeps the heads, or they would come and go with every letter.
                if !all.isEmpty || !app.inside.query.isEmpty { InTurn(4) { Columns(part: part, sections: app.lists(part)) } }
                InTurn(5) { EveryRow(groups: every(all, only)) }
                rows(all, only)
                    .id(Top(only: only, order: app.main(part).order))
                    .mask(VStack(spacing: 0) { ListFade(); Color.clear.frame(height: line) })
            }
            .frame(width: at.size.width - left - right, height: foot - top, alignment: .top)
            .position(x: (left + at.size.width - right) / 2, y: (top + foot) / 2)
            if part == .apps { PointedApp(touch: touch, at: at) }
        }
        .environment(\.isQuiet, true)
        .environment(\.isAtRest, !isOpen)
        .opacity(isOpen ? 1 : 0.35)
        .allowsHitTesting(isOpen)
        .accessibilityHidden(!isOpen)
        .modifier(Looks(sections: app.lists(part)))
        .task {
            while grown < Self.screenful {
                try? await Task.sleep(for: .milliseconds(12))
                if Task.isCancelled { return }
                grown += 1
            }
            grown = .max
        }
    }

    @ViewBuilder private func rows(_ all: FlatList, _ only: Reason?) -> some View {
        if only == .copies, !app.hasCopies { FindCopies().frame(maxHeight: .infinity, alignment: .top) }
        // Which one stays is seen only where the equal ones stand together.
        else if only == .copies, app.inside.query.isEmpty, !all.isEmpty { CopiesList(model: app[.copies]) }
        // Right after they went the title says so, and nothing was looked for in vain.
        else if all.isEmpty { empty.opacity(stage == .found ? 1 : 0).frame(maxHeight: .infinity, alignment: app.hasNothing(part) ? .center : .top) }
        else { list(all) }
    }

    private var empty: some View {
        let query = app.inside.query, isWhole = app.inside.only == nil, isRead = app.main(part).readAt != nil
        let word = part == .apps ? isWhole ? tr("Ilovalar topilmadi") : tr("Işlatilmaydigan ilovalar yöq") : isWhole ? tr("Katta fayllar aniqlanmadi") : tr("Fayllar topilmadi")
        return VStack(spacing: 14) {
            // Nobody knows yet that there are none.
            if isRead || !query.isEmpty { Text(query.isEmpty ? word : tr("“\(query)” topilmadi")).font(.ui(.strong)).foregroundStyle(.soft) }
            if query.isEmpty { FindLarge(part: part) }
        }
        .padding(.top, app.hasNothing(part) ? 0 : 60)
    }

    private func list(_ all: FlatList) -> some View {
        let isOpen = opensGone(all), near = min(all.near, grown), far = grown - near
        return ScrollView {
            LazyVStack(spacing: 0) {
                FindLarge(part: part).frame(maxWidth: .infinity)
                if !all.gone.isEmpty {
                    GoneRow(apps: all.gone, isOpen: isOpen, canFold: !isHeld(all)).id(GoneRow.id)
                    if isOpen { ForEach(all.gone) { GoneLine(app: $0) } }
                }
                if all.near > 0 {
                    // An app needs no word above it: its row says what it is.
                    if let spot = app.lists(part).lazy.compactMap({ app[$0].spot }).first, spot.pathExtension != "app" {
                        Text(tr("Tanlangan papka: \(spot.lastPathComponent)")).font(.ui(.note)).foregroundStyle(.soft).lineLimit(1).truncationMode(.middle)
                            .padding(.horizontal, 20).frame(maxWidth: .infinity, minHeight: 30, alignment: .leading)
                    }
                    FlatRows(apps: all.apps.prefix(near), files: all.files.prefix(near))
                    Rectangle().fill(CubeInk.soft).opacity(0.18).frame(height: 1).padding(.horizontal, 20).padding(.vertical, 6)
                }
                FlatRows(apps: all.apps.dropFirst(all.near).prefix(far), files: all.files.dropFirst(all.near).prefix(far))
            }
            // The last row can be brought above the button.
            .padding(.bottom, 64)
        }
        .modifier(LeadsToRow(isWhole: grown == .max))
        .modifier(KeyWalk(rows: { stops(all) }, press: { press($0, all) }, look: { id in app.lists(part).contains { app[$0].look(id) } }, fold: { id, on in app.lists(part).forEach { app[$0].unfold(id, on) } }))
    }

    // MARK: Apps that are gone

    /// Open by itself where something in it was asked for.
    private func isHeld(_ all: FlatList) -> Bool {
        let m = app[.apps]
        return !app.inside.query.isEmpty || m.spot != nil && all.gone.contains { ([$0.app] + $0.leftovers).contains { m.isAtSpot($0) } }
    }
    private func opensGone(_ all: FlatList) -> Bool { !all.gone.isEmpty && (app[.apps].unfolded.contains(GoneRow.id) || isHeld(all)) }

    // MARK: Ticks and keys

    /// What "select all" stands for. Only where nothing is lost with all of it: one of every copy stays, and the app of a spent installer is there.
    /// Everything else here is the person's own, and is ticked one by one.
    private func every(_ all: FlatList, _ only: Reason?) -> [InsideGroup] {
        guard part == .large, only == .installers || only == .copies && app.hasCopies else { return [] }
        return app.lists(part).compactMap { s in
            let own = all.files.filter { $0.home == s && $0.verdict != .blocked }
            return own.isEmpty ? nil : InsideGroup(id: s.rawValue, title: "", section: s, items: own, size: CleanPlan.sum(own), quick: own.map(\.id))
        }
    }
    private func stops(_ all: FlatList) -> [KeyRow] {
        let m = app[.apps]
        var stops: [KeyRow] = all.gone.isEmpty ? [] : [KeyRow(GoneRow.id)]
        if opensGone(all) { stops += KeyRow.of(all.gone, in: m) }
        stops += KeyRow.of(all.apps, in: m)
        return stops + all.files.filter { $0.verdict != .blocked }.map { KeyRow($0.id) }
    }
    private func press(_ id: String, _ all: FlatList) {
        if id == GoneRow.id { app[.apps].toggle(all.gone) } else if part == .apps { app[.apps].press(id) } else if let item = all.files.first(where: { $0.id == id }) { app[item.home].press(id) }
    }
}

/// Brings the row of the app that was pressed on the cube into sight and lights it up once.
private struct LeadsToRow: ViewModifier {
    /// Whether all rows are there: one that is still missing could not be found.
    let isWhole: Bool
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The goal whose row stands in sight already.
    @State private var found: UUID?
    private struct Step: Equatable { let goal: UUID?, isWhole: Bool }

    func body(content: Content) -> some View {
        let goal = app.inside.goal
        // A list that opens for one row is not shown from its top first. Never quite away, as the words of a page on their way in.
        let isLooking = goal.map { $0.isFresh && $0.id != found } == true
        ScrollViewReader { proxy in
            content
                .opacity(isLooking ? 0.001 : 1)
                .animation(.easeOut(duration: 0.25), value: isLooking)
                .task(id: Step(goal: goal?.id, isWhole: isWhole)) { if isWhole, let goal { await lead(goal, proxy) } }
        }
    }

    private func lead(_ goal: InsideModel.Goal, _ proxy: ScrollViewProxy) async {
        func wait(_ s: Double) async -> Bool { (try? await Task.sleep(for: .seconds(s))) != nil }
        guard let row = app.flat(.apps).apps.first(where: { $0.app.url.path == goal.path }) else { return app.inside.goal = nil }
        if goal.isFresh || reduceMotion {
            proxy.scrollTo(row.id, anchor: .center)
            // Rows that were never on screen are guessed the first time, and stand in their places after it.
            guard await wait(0.05) else { return }
            proxy.scrollTo(row.id, anchor: .center)
            found = goal.id
        } else { withAnimation(.easeInOut(duration: 0.35)) { proxy.scrollTo(row.id, anchor: .center) } }
        // The cube and the words have to be in their places, or the light would be missed.
        guard await wait(goal.isFresh ? 0.45 : reduceMotion ? 0.1 : 0.35) else { return }
        AccessibilityNotification.Announcement(row.app.name).post()
        withAnimation(.easeOut(duration: 0.2)) { app.inside.lit = row.id }
        guard await wait(0.55) else { return }
        withAnimation(.easeInOut(duration: 0.8)) { app.inside.lit = nil }
        app.inside.goal = nil
    }
}

/// Under the piece beside the list: which of its apps is pointed at, in the same words as on the first page.
private struct PointedApp: View {
    /// Asked here and not in the list, or every step of the pointer would lay out all its rows.
    let touch: CubeTouch
    let at: CubeLayout
    @Environment(AppModel.self) private var app
    var body: some View {
        let one = touch.app.flatMap(app.pointed(at:))
        ZStack {
            // Nothing stands here while nothing is pointed at: VoiceOver would stop at the empty lines.
            if let one {
                VStack(spacing: 1) {
                    Text(one.name).font(.ui(.body, .medium)).foregroundStyle(CubeInk.mark)
                    Text(one.line).font(.ui(.note, digits: true)).foregroundStyle(CubeInk.soft)
                }
                .lineLimit(1)
                .fixedSize()
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.18), value: one == nil)
        .position(x: InsideBody.side.x, y: at.size.height * InsideBody.side.y + 116)
        .allowsHitTesting(false)
    }
}

/// Apart from the list, so that a tick draws the rows it is on and not thousands of others.
private struct FlatRows: View {
    let apps: ArraySlice<InstalledApp>, files: ArraySlice<CleanItem>
    @Environment(AppModel.self) private var app
    var body: some View {
        ForEach(apps) { AppRow(model: app[.apps], app: $0) }
        ForEach(files) { ItemRow(model: app[$0.home], item: $0, nested: false) }
    }
}

/// The line under the name of the section, which follows the word above the list and the search.
struct FlatLine: View {
    let part: CubePart
    @Environment(AppModel.self) private var app
    var body: some View {
        let m = app.main(part), isWhole = app.inside.only == nil && app.inside.query.isEmpty
        HStack(spacing: 12) {
            // In the middle of the page it is said already that there is nothing.
            if m.notice != nil || !app.hasNothing(part) { Text(m.notice?.text ?? app.tally(part)) }
            // What nobody has looked for yet is not looked for again: its own button stands in the list.
            if app.inside.only != .copies || app.hasCopies { CubeLooked(isLooking: app.isLooking(m.section), at: isWhole ? m.readAt : nil) { app.rescan(part) } }
        }
    }
}

// MARK: Leftovers of apps that are gone

private extension SectionModel {
    /// All of them or none. What an app only remembers waits for a tick of its own.
    func toggle(_ gone: [InstalledApp]) {
        let free = gone.filter { !$0.isOnlyMemory }
        guard !free.isEmpty else { return unfold(GoneRow.id, true) }
        if free.allSatisfy({ selection.contains($0.app.id) }) { tick(gone.flatMap { [$0.app.id] + $0.leftovers.map(\.id) }, false) } else { tick(free.flatMap { $0.parts.map(\.id) }, true) }
    }
}

/// One row for all of them. They are no apps any more, so they do not stand among those.
private struct GoneRow: View {
    static let id = "gone"
    let apps: [InstalledApp]
    let isOpen: Bool, canFold: Bool
    @Environment(AppModel.self) private var app
    @State private var hovering = false

    var body: some View {
        let model = app[.apps], on = apps.count { model.selection.contains($0.app.id) }
        HStack(spacing: 13) {
            Tick(isOn: on > 0, isMixed: on > 0 && on < apps.count)
            Image(systemName: "app.dashed").font(.system(size: 27, weight: .light)).foregroundStyle(.soft).frame(width: 32, height: 32).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(Reason.orphans.title.text).font(.ui(.body, .medium)).lineLimit(1)
                Text(tr("\(apps.count) ta ilova")).font(.ui(.note)).foregroundStyle(.soft)
            }
            Spacer(minLength: 12)
            if canFold { UnfoldButton(isOpen: isOpen) { model.unfold(Self.id, !isOpen) }.accessibilityHidden(true) }
            // Under the days of the others there is nothing to say.
            Color.clear.frame(width: 84, height: 1)
            Text(Format.size(apps.reduce(0) { $0 + $1.total })).font(.ui(.body, .medium, digits: true)).frame(width: 84, alignment: .trailing)
        }
        .padding(.horizontal, 12)
        .frame(height: 60)
        .contentShape(Rectangle())
        .modifier(RowBackground(hovering: hovering, id: Self.id))
        .onHover { hovering = $0 }
        .onTapGesture { model.toggle(apps) }
        .oneRow(Self.id) { if canFold { Button(UnfoldButton.name(isOpen)) { model.unfold(Self.id, !isOpen) } } }
        .accessibilityAddTraits(on == apps.count ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { model.toggle(apps) }
        .padding(.top, 2)
    }
}

private struct GoneLine: View {
    let app: InstalledApp
    @Environment(AppModel.self) private var all

    var body: some View {
        let model = all[.apps], on = model.selection.contains(app.app.id), isOpen = model.unfolded.contains(app.id), hasMore = !app.leftovers.isEmpty || app.stays > 0
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Tick(isOn: on)
                Text(app.app.name).font(.ui(.note)).lineLimit(1).truncationMode(.middle)
                Text(app.isOnlyMemory ? app.app.fullName : tr("\(app.places) ta qoldiq")).font(.ui(.small)).foregroundStyle(.soft).lineLimit(1)
                Spacer(minLength: 12)
                if hasMore { UnfoldButton(isOpen: isOpen) { model.unfold(app.id, !isOpen) }.accessibilityHidden(true) }
                Text(Format.size(app.total)).font(.ui(.note, digits: true)).foregroundStyle(.soft).frame(minWidth: 84, alignment: .trailing)
            }
            .padding(.leading, 58).padding(.trailing, 12)
            .frame(height: 38)
            .modifier(KeyMark(id: app.id))
            .padding(.horizontal, 8)
            .contentShape(Rectangle())
            .onTapGesture { model.toggle(app) }
            .contextMenu { RowMenu(model: model, item: app.app) }
            .oneRow(app.id) { if hasMore { Button(UnfoldButton.name(isOpen)) { model.unfold(app.id, !isOpen) } } }
            .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
            .accessibilityAction { model.toggle(app) }
            if isOpen {
                ForEach(app.leftovers) { LeftoverRow(model: model, item: $0, inset: 87) }
                StayingRows(app: app, inset: 87)
            }
        }
    }
}

// MARK: What nobody has looked for yet

/// Every file is read for it, so it begins only when somebody presses.
private struct FindCopies: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let m = app[.copies]
        VStack(spacing: 8) {
            if m.phase == .scanning {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.mini)
                    Text(m.progress.bytesFound > 0 ? tr("\(Format.size(m.progress.bytesFound)) topildi") : tr("Bir xil fayllar qidirilmoqda"))
                    Button(tr("Töxtatiş")) { app.cancel(.copies) }.buttonStyle(CubeLinkStyle())
                }
                Text(m.progress.path.isEmpty ? " " : m.progress.path.replacingOccurrences(of: app.workspace.home.path, with: "~")).font(.ui(.note)).lineLimit(1).truncationMode(.middle).frame(maxWidth: 440)
            } else { Button(tr("Bir xil fayllarni qidiriş")) { app.scan(.copies) }.buttonStyle(CubeLinkStyle()) }
        }
        .font(.ui(.body))
        .foregroundStyle(CubeInk.soft)
        .padding(.top, 60)
    }
}

/// Somebody who came for equal files may not have the large ones yet.
private struct FindLarge: View {
    let part: CubePart
    @Environment(AppModel.self) private var app
    var body: some View {
        if part == .large, app[.large].readAt == nil, app.inside.only != .copies {
            Button(tr("Katta fayllarni qidiriş")) { app.scan(.large) }.buttonStyle(CubeLinkStyle()).font(.ui(.body)).frame(height: 44)
        }
    }
}
