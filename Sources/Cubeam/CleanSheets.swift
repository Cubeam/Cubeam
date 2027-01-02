import CubeamCore
import SwiftUI

// MARK: Lines

/// Above the button before it is pressed: how much goes for good and how much to the Trash, and the way to see it thing by thing.
struct PlanLine: View {
    let plan: CleanPlan
    let look: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            Text(Self.words(plan)).font(.ui(.body, digits: true)).foregroundStyle(CubeInk.soft).contentTransition(.numericText())
            Button(tr("Köriş"), action: look).buttonStyle(CubeLinkStyle())
        }
        .font(.ui(.body))
        .lineLimit(1)
        .animation(.snappy(duration: 0.2), value: plan.goneSize + plan.trashedSize)
    }
    static func words(_ p: CleanPlan) -> String {
        let gone = Format.size(p.goneSize), moved = Format.size(p.trashedSize)
        return !p.makesRoom ? tr("\(moved) Savatga köçiriladi") : p.trashed.isEmpty ? tr("\(gone) butunlay öçiriladi") : tr("\(gone) butunlay öçiriladi, \(moved) Savatga köçiriladi")
    }
}

/// What lies in the Trash because of Cubeam still takes its room.
struct TrashLine: View {
    let size: Int64
    let open: () -> Void
    var body: some View {
        HStack(spacing: 10) {
            Text(tr("Savatdagi \(Format.size(size)) hali öçirilmagan")).font(.ui(.body, digits: true)).foregroundStyle(CubeInk.soft)
            Button(tr("Joyni böşatiş"), action: open).buttonStyle(CubeLinkStyle())
        }
        .font(.ui(.body))
        .lineLimit(1)
    }
}

/// The two lines of a page that tells how a clean-up ended. One of them belongs to the Trash as long as something of it lies there.
@MainActor struct ResultLines {
    let app: AppModel, watch: Watch
    let model: SectionModel
    private var o: Outcome { model.outcome }

    private var trash: Int64 { CleanPlan.sum(o.trashed.map(\.item)) }
    /// A place above the button that something else needs more than the Trash does.
    private enum Above { case service, offer, stayed }
    private var above: Above? {
        // What went wrong comes first.
        if model.notice != nil { return nil }
        if o.hasService { return .service }
        if watch.hasOffer, o.failures.isEmpty, o.removed.contains(where: { if case .worktree = $0.item.kind { true } else { false } }) { return .offer }
        return o.stayed.isEmpty && !o.isAllGone ? nil : .stayed
    }

    /// Under the figure. `said` is what the page has to tell of itself, " " when nothing.
    @ViewBuilder func under(_ said: String, showFailures: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            if let notice = model.notice { Text(notice.text) }
            else if above != nil, trash > 0 { TrashLine(size: trash, open: open) }
            else { Text(said) }
            if !o.failures.isEmpty { Button(tr("\(o.failures.count) tasi öçirilmadi"), action: showFailures).buttonStyle(CubeLinkStyle()) }
        }
    }
    /// Above the button.
    @ViewBuilder var line: some View {
        switch above {
        case .service:
            VStack(spacing: 4) {
                Text(o.hasInnerService ? tr("Fondagi xizmati hali işlayapti. Savat böşatilib, Mac qayta yoqilsa, töxtaydi") : tr("Fondagi xizmati hali işlayapti. Mac qayta yoqilganda töxtaydi")).font(.ui(.body)).foregroundStyle(CubeInk.soft)
                if !o.stayed.isEmpty { StayedLine(stayed: o.stayed) }
            }
        case .offer: WatchOffer()
        case .stayed: if o.stayed.isEmpty { Text(tr("Tekşirilgan joylarda heç narsa qolmadi")).font(.ui(.body)).foregroundStyle(CubeInk.soft) } else { StayedLine(stayed: o.stayed) }
        case nil:
            if trash > 0 { TrashLine(size: trash, open: open) }
            else if o.back > 0, !o.removed.isEmpty { Text(tr("\(o.back) ta fayl joyiga qaytarildi")).font(.ui(.body)).foregroundStyle(CubeInk.soft) }
            else if !o.removed.isEmpty, o.removed.allSatisfy(\.item.comesBack) {
                HStack(spacing: 10) {
                    Text(tr("Öçirilgan fayllar kerak bölganda qayta yaratiladi")).foregroundStyle(CubeInk.soft)
                    Button(tr("Köriş"), action: open).buttonStyle(CubeLinkStyle())
                }
                .font(.ui(.body))
                .lineLimit(1)
            } else { GrowsBackLine(outcome: o) }
        }
    }
    private func open() { app.trashSheet = model.section }
}

/// ⌘Z on a page that tells how a clean-up ended: back with everything that lies in the Trash.
struct UndoKey: View {
    let isOn: Bool
    let action: () -> Void
    var body: some View {
        // No button stands for it any more, only the line that opens the sheet of the Trash.
        if isOn { Button(tr("Qaytariş"), action: action).keyboardShortcut("z").buttonStyle(.plain).opacity(0).frame(width: 0, height: 0).accessibilityHidden(true) }
    }
}

// MARK: Sheets

/// The frame of a sheet with a list: its words, the list, and two buttons of one size, or one alone in the middle.
private struct ListSheet<Words: View, Rows: View, Buttons: View>: View {
    let title: String
    var isAlone = false
    /// What the arrow keys stop at, and what Space and Return do there.
    var stops: () -> [KeyRow] = { [] }
    var press: (String) -> Void = { _ in }
    let close: () -> Void
    @ViewBuilder let words: Words
    @ViewBuilder let rows: Rows
    @ViewBuilder let buttons: Buttons
    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).display(.medium).contentTransition(.numericText()).lineLimit(1).minimumScaleFactor(0.8).padding(.trailing, 40).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 6) { words }.font(.ui(.body)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
            ScrollView {
                LazyVStack(spacing: 0, pinnedViews: .sectionHeaders) { rows }.padding(.bottom, 6)
            }
            .frame(height: 300)
            .modifier(KeyWalk(rows: stops, press: press))
            .background(.primary.opacity(0.04))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.top, 18).padding(.bottom, 20)
            HStack(spacing: 10) { buttons }
                .environment(\.isInButtonRow, true)
                .frame(width: isAlone ? 240 : nil)
                .frame(maxWidth: .infinity)
        }
        .padding(28)
        .frame(width: 560)
        .overlay(alignment: .topTrailing) {
            Button(action: close) {
                Image(systemName: "xmark").font(.system(size: 12, weight: .semibold)).foregroundStyle(.soft)
                    .frame(width: 32, height: 32)
                    .background(.primary.opacity(hovering ? 0.08 : 0), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .onHover { hovering = $0 }
            .padding(16)
            .accessibilityLabel(tr("Yopiş"))
        }
    }
}

/// One group in such a list: what becomes of it, how much it is, and a sentence about it.
private struct SheetGroup: View {
    let title: String, figure: String
    var note: String?
    /// Its things are dealt with in Finder and not here.
    var opensTrash = false
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(title).font(.ui(.body, .semibold)).lineLimit(1).truncationMode(.middle)
                Spacer(minLength: 0)
                Text(figure).font(.ui(.body, .semibold, digits: true)).contentTransition(.numericText())
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if note != nil || opensTrash {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    if let note { Text(note).foregroundStyle(.soft).lineLimit(1) }
                    Spacer(minLength: 0)
                    if opensTrash { Button(tr("Savatni oçiş")) { BarControl.openTrash() }.buttonStyle(.words) }
                }
                .font(.ui(.note))
            }
        }
        .padding(.horizontal, 16).padding(.top, 11).padding(.bottom, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { Rectangle().fill(.heading) }
    }
}

/// One thing in such a list. Without `toggle` it is only told of.
private struct SheetRow: View {
    let item: CleanItem, about: String
    var isOn = true
    var toggle: (() -> Void)?
    @State private var hovering = false
    var body: some View {
        HStack(spacing: 12) {
            if toggle != nil { Tick(isOn: isOn) }
            VStack(alignment: .leading, spacing: 2) {
                Text(item.fullName).font(.ui(.body, .medium)).lineLimit(1).truncationMode(.middle)
                if !about.isEmpty { Text(about).font(.ui(.note)).foregroundStyle(.soft).lineLimit(1).truncationMode(.middle) }
            }
            Spacer(minLength: 12)
            Text(Format.size(item.size)).font(.ui(.body, digits: true)).foregroundStyle(.soft)
        }
        .opacity(isOn ? 1 : 0.55)
        .padding(.horizontal, 10)
        .frame(height: 46)
        .modifier(KeyMark(id: item.id))
        .padding(.horizontal, 6)
        .background(.primary.opacity(hovering && toggle != nil ? 0.045 : 0))
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { toggle?() }
        .oneRow(item.id)
        .tickRow(isOn, enabled: toggle != nil) { toggle?() }
    }
    /// The largest first.
    nonisolated static func order(_ items: [CleanItem]) -> [CleanItem] { items.sorted { ($0.size, $1.id) > ($1.size, $0.id) } }
}

extension AppModel {
    /// Where a thing lies, as the sheets say it.
    func place(_ item: CleanItem) -> String {
        guard !item.skipsTrash else { return item.note.text }
        let folder = item.url.deletingLastPathComponent().path, home = workspace.home.path
        return folder == home ? "~" : folder.hasPrefix(home + "/") ? "~" + folder.dropFirst(home.count) : folder
    }
}

/// What the press on "Tozalaş" will do, thing by thing. A tick can still be taken back here.
/// It comes up by itself only before an app has to be closed, before a password, and before something that nobody can bring back.
struct PlanSheet: View {
    struct Row: Identifiable {
        let item: CleanItem, why: String
        /// Where it is ticked: a thing in two lists goes once, and its tick is one.
        let lists: [SectionModel]
        var id: String { item.id }
    }
    /// As they were when the sheet came up: what is unticked here stays in sight.
    @State private var rows: [Row]
    private let section: Section, isAsking: Bool
    private let confirm: ([CleanItem]) -> Void, cancel: () -> Void
    @Environment(AppModel.self) private var app

    init(section: Section, rows: [Row], isAsking: Bool, confirm: @escaping ([CleanItem]) -> Void, cancel: @escaping () -> Void) {
        (self.section, self.isAsking, self.confirm, self.cancel) = (section, isAsking, confirm, cancel)
        _rows = State(initialValue: rows)
    }

    private func isOn(_ r: Row) -> Bool { r.lists.first.map { app.isGoing(r.item, in: $0) } ?? false }
    /// An app is spared as a whole, like in its own list.
    private func toggle(_ r: Row) {
        let on = !isOn(r), here = Set(rows.map(\.id))
        for m in r.lists where (app.awaited.contains(m.section) ? app.isGoing(r.item, in: m) : m.selection.contains(r.id)) != on { app.turn(r.item, in: m, among: here) }
    }

    var body: some View {
        let items = rows.filter(isOn).map(\.item), byID = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0) }), all = CleanPlan(rows.map(\.item))
        ListSheet(title: title(items), stops: { [all.lost, all.erased, all.trashed].flatMap(SheetRow.order).map { KeyRow($0.id) } }, press: { id in if let r = byID[id] { toggle(r) } }, close: cancel) {
            // Nobody's app disappears from the screen without a word.
            let open = Closing.needed(for: items, running: app.openApps, at: AppModel.runningPlaces())
            if let name = open.values.first {
                Label(open.count == 1 ? tr("\(name) hozir oçiq, avval yopiladi") : tr("\(open.count) ta ilova hozir oçiq, avval yopiladi"), systemImage: "power")
            }
            // Said beforehand: a password window that nobody expects frightens.
            if items.contains(where: \.asksPassword) { Label(tr("Öçiriş uçun macOS paroli kerak"), systemImage: "lock") }
        } rows: {
            group(tr("Butunlay öçiriladi"), all.lost, byID, note: tr("Fayllarni qayta tiklab bölmaydi"))
            group(tr("Butunlay öçiriladi"), all.erased, byID, note: tr("Kerak bölganda qayta yaratiladi yoki yuklanadi"))
            group(tr("Savatga köçiriladi"), all.trashed, byID, note: nil)
        } buttons: {
            Button(isAsking ? tr("Bekor qiliş") : tr("Yopiş"), action: cancel).buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
            // Without Return: this is the press that takes things away.
            Button(section.isOfList ? tr("Savatga") : tr("Tozalaş")) { confirm(items) }.buttonStyle(GlazeButtonStyle()).keyboardShortcut(.return, modifiers: .command).disabled(items.isEmpty)
        }
        .animation(.snappy(duration: 0.2), value: items.count)
    }

    private func title(_ items: [CleanItem]) -> String {
        if items.isEmpty { return tr("Fayllar tanlanmagan") }
        let size = Format.size(CleanPlan.sum(items)), gone = items.filter { if case .application = $0.kind { true } else { false } }
        if section == .apps, let one = gone.first { return gone.count == 1 ? tr("\(one.name) Savatga köçiriladi") : tr("\(gone.count) ta ilova Savatga köçiriladi") }
        return section.isOfList ? tr("\(size) Savatga köçiriladi") : tr("\(size) keraksiz fayl")
    }
    private func about(_ r: Row) -> String {
        // The app was spared here, so this stays with it, and a press on it does nothing.
        let waits = r.lists.first.map { !$0.isFree(r.item) } ?? false
        return [waits ? tr("faqat ilova bilan") : r.why, app.place(r.item)].filter { !$0.isEmpty }.joined(separator: ", ")
    }
    @ViewBuilder private func group(_ title: String, _ items: [CleanItem], _ rows: [String: Row], note: String?) -> some View {
        if !items.isEmpty {
            let on = items.filter { rows[$0.id].map(isOn) ?? false }
            SwiftUI.Section {
                ForEach(SheetRow.order(items)) { i in
                    if let r = rows[i.id] { SheetRow(item: i, about: about(r), isOn: isOn(r)) { toggle(r) } }
                }
            } header: { SheetGroup(title: title, figure: on.isEmpty ? tr("qoladi") : Format.size(CleanPlan.sum(on)), note: note) }
        }
    }
}

private extension Section {
    /// The things there are the person's own, and nobody calls them junk.
    var isOfList: Bool { [.apps, .large, .copies].contains(self) }
}

/// What lies in the Trash because of Cubeam, by the reason it went for. From here it goes for good or back to its place, all of it or only what is ticked.
/// On the page of a result that left nothing there it only tells what was erased.
struct TrashSheet: View {
    let section: Section
    let removed: [Removed], gone: [CleanItem]
    /// What only Finder erases has no tick, for neither button does anything to it.
    let closed: [Removed]
    private let groups: [TrashGroup]
    @State private var chosen: Set<String>
    @Environment(AppModel.self) private var app

    init(section: Section, removed: [Removed], gone: [CleanItem]) {
        (self.section, self.removed, self.gone) = (section, removed, gone)
        closed = removed.filter(\.isForFinder)
        let ids = Set(closed.map(\.item.id)), free = removed.filter { !ids.contains($0.item.id) }
        groups = TrashGroup.make(free)
        _chosen = State(initialValue: Set(free.map(\.item.id)))
    }

    var body: some View {
        if removed.isEmpty { erased } else { waiting }
    }

    private var waiting: some View {
        let byHand = removed.count { $0.why.isByHand && chosen.contains($0.item.id) }
        // Nothing to choose: told as a whole.
        let title = Self.title(removed, groups.isEmpty ? Set(removed.map(\.item.id)) : chosen)
        return ListSheet(title: title, stops: { groups.flatMap(\.all).map { KeyRow($0.item.id) } }, press: toggle, close: close) {
            Text(tr("Butunlay öçirilgan fayllarni qayta tiklab bölmaydi"))
            if byHand > 0 {
                HStack(spacing: 7) {
                    Image(systemName: "exclamationmark.circle.fill").font(.system(size: 13)).foregroundStyle(Warn()).accessibilityHidden(true)
                    Text(tr("\(byHand) ta fayl qölda tanlangan. Yana bir körib çiqing"))
                }
            }
        } rows: {
            ForEach(groups) { g in
                SwiftUI.Section {
                    ForEach(g.all, id: \.item.id) { r in
                        let id = r.item.id
                        SheetRow(item: r.item, about: about(r), isOn: chosen.contains(id)) { toggle(id) }
                    }
                } header: { SheetGroup(title: g.reason?.title.text ?? (g.isOfApps ? Section.apps.title : tr("Qolgani")), figure: Self.figure(g.all, chosen), note: g.reason?.why.text) }
            }
            if !closed.isEmpty { closedGroup }
            if !gone.isEmpty { goneGroup(tr("Butunlay öçirildi"), gone, note: tr("Kerak bölganda qayta yaratiladi yoki yuklanadi")) }
        } buttons: {
            if groups.isEmpty {
                Button(tr("Yopiş"), action: close).buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
                Button(tr("Savatni oçiş")) { BarControl.openTrash() }.buttonStyle(GlazeButtonStyle())
            } else {
                Button(tr("Qaytariş")) { app.putBackFromSheet(section, chosen) }.buttonStyle(QuietButtonStyle()).disabled(chosen.isEmpty)
                // Without a key: what cannot be brought back is not to be pressed in passing.
                Button(tr("Butunlay öçiriş")) { app.eraseFromSheet(section, chosen) }.buttonStyle(GlazeButtonStyle()).disabled(chosen.isEmpty)
            }
        }
        .animation(.snappy(duration: 0.2), value: chosen.count)
        // The list has the keys. Escape comes up to here when no row is marked.
        .onKeyPress(.escape) { close(); return .handled }
        .onExitCommand(perform: close)
    }

    /// How much the two buttons take: what is ticked, and not all that lies there.
    static func title(_ removed: [Removed], _ chosen: Set<String>) -> String {
        let on = removed.filter { chosen.contains($0.item.id) }, size = Format.size(CleanPlan.sum(on.map(\.item)))
        return on.isEmpty ? tr("Fayllar tanlanmagan") : on.count == removed.count ? tr("Savatda \(size) qoldi") : tr("Savatda \(size) tanlandi")
    }
    static func figure(_ group: [Removed], _ chosen: Set<String>) -> String {
        let on = group.map(\.item).filter { chosen.contains($0.id) }
        return on.isEmpty ? tr("qoladi") : Format.size(CleanPlan.sum(on))
    }

    private func toggle(_ id: String) { if chosen.contains(id) { chosen.remove(id) } else { chosen.insert(id) } }

    private var erased: some View {
        let bySection = Dictionary(grouping: gone) { app.whose($0) }
        return ListSheet(title: tr("\(Format.size(CleanPlan.sum(gone))) butunlay öçirildi"), isAlone: true, close: close) {
            Text(tr("Kerak bölganda qayta yaratiladi yoki yuklanadi"))
        } rows: {
            ForEach(bySection.sorted { CleanPlan.sum($0.value) > CleanPlan.sum($1.value) }, id: \.key) { s, items in goneGroup(s.rowTitle, items, note: nil) }
        } buttons: {
            Button(tr("Yopiş"), action: close).buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
        }
    }
    private func goneGroup(_ title: String, _ items: [CleanItem], note: String?) -> some View {
        SwiftUI.Section {
            ForEach(SheetRow.order(items)) { SheetRow(item: $0, about: app.place($0)) }
        } header: { SheetGroup(title: title, figure: Format.size(CleanPlan.sum(items)), note: note) }
    }
    /// Where it was, if anybody knows.
    private func about(_ r: Removed) -> String { r.hasNoPlace ? "" : app.place(r.item) }
    private var closedGroup: some View {
        let items = closed.map(\.item)
        return SwiftUI.Section {
            ForEach(closed.sorted { ($0.item.size, $1.item.id) > ($1.item.size, $0.item.id) }, id: \.item.id) { SheetRow(item: $0.item, about: about($0)) }
        } header: {
            // With nothing else in the sheet its own button leads there.
            SheetGroup(title: tr("Finderʼda öçiriş kerak"), figure: Format.size(CleanPlan.sum(items)), note: tr("macOS paroli söralişi mumkin"), opensTrash: !groups.isEmpty)
        }
    }
    private func close() { app.trashSheet = nil }
}

extension AppModel {
    /// What the sheet of the Trash is about: this clean-up on the page of its result, and what earlier ones have left on the home page.
    func inTrash(_ s: Section) -> [Removed] { s == .home && self[s].phase != .done ? waiting : self[s].outcome.trashed }
    /// Gone for good by the same clean-up, and only what is made anew.
    func goneForGood(_ s: Section) -> [CleanItem] {
        guard self[s].phase == .done else { return [] }
        let there = Set(self[s].outcome.trashed.map(\.item.id))
        return self[s].outcome.removed.map(\.item).filter { !there.contains($0.id) && $0.comesBack }
    }
    func eraseFromSheet(_ s: Section, _ chosen: Set<String>) {
        trashSheet = nil
        if s == .home, self[s].phase != .done { eraseWaiting(chosen) } else { eraseTrashed(s, chosen) }
    }
    func putBackFromSheet(_ s: Section, _ chosen: Set<String>) {
        trashSheet = nil
        if s == .home, self[s].phase != .done { putBackWaiting(chosen) } else { putBack(s, chosen) }
    }
    /// The section that finds things of this kind.
    func whose(_ item: CleanItem) -> Section {
        switch item.kind {
        case .junk: .junk
        case .worktree, .buildCache, .agent, .pieces: .agents
        case .application, .trace: .apps
        case .largeFile: .large
        case .copy: .copies
        default: .developer
        }
    }

    /// The things a press on "Tozalaş" takes, with every list that has its tick and the reason it goes for.
    func planned(_ groups: [(section: Section, items: [CleanItem])]) -> [PlanSheet.Row] {
        var lists: [String: [SectionModel]] = [:], first: [(Section, CleanItem)] = []
        for (s, items) in groups {
            for i in items { if lists[i.id] == nil { first.append((s, i)) }; lists[i.id, default: []].append(self[s]) }
        }
        // Counted like the press counts them: a cache that is named twice, or a file inside a folder that goes whole, is told once.
        let once = Dictionary(CleanItem.once(first.map(\.1)).map { ($0.id, $0) }) { a, _ in a }
        return first.compactMap { s, all in
            guard let i = once[all.id] else { return nil }
            let owner = s == .apps ? self[s].apps.first { a in a.app.id != i.id && a.leftovers.contains { $0.id == i.id } }?.app.name : nil
            return PlanSheet.Row(item: i, why: Reason.of(i)?.title.text ?? owner ?? (s == .apps ? "" : s.rowTitle), lists: lists[i.id] ?? [])
        }
    }
    func planned() -> [PlanSheet.Row] { planned(parts.map { ($0, going($0)) }) }
}
