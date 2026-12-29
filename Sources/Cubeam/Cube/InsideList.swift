import CubeamCore
import QuickLook
import SwiftUI

/// The things themselves, beside the cube or beside the one piece they are in. There is no card under them: they stand in the same room.
struct InsideList: View {
    let part: CubePart
    let list: InsideModel.List
    let at: CubeLayout
    @Environment(AppModel.self) private var app

    /// The left edge of the list. What is left of it belongs to the cube.
    nonisolated static func left(_ width: CGFloat) -> CGFloat { max(292, width * 0.285) }
    private static let right: CGFloat = 26

    var body: some View {
        let groups = app.rows(part, list), ways = list == .all ? app.ways(part) : [], isLong = groups.reduce(0) { $0 + $1.count } > 3
        let left = Self.left(at.size.width), top = at.title + 44, bottom = at.button - 34
        VStack(spacing: 0) {
            if !ways.isEmpty, isLong || !app.inside.query.isEmpty || app.inside.way != .reason {
                Capsules(items: ways, chosen: app.inside.way, title: name) { way in withAnimation(.easeOut(duration: 0.2)) { app.inside.way = way; app.inside.folded = [] } }
                    .padding(.bottom, 10)
                    // Under the title, which stands in the middle of the window.
                    .offset(x: at.middle - (left + at.size.width - Self.right) / 2)
            }
            if list == .ice { IceShelf() } else {
                Columns(part: part, sections: app.lists(part))
                EveryRow(groups: groups)
                if groups.isEmpty { empty } else { rows(groups) }
            }
        }
        .frame(width: at.size.width - left - Self.right, height: bottom - top + 34, alignment: .top)
        .position(x: (left + at.size.width - Self.right) / 2, y: (top + bottom + 34) / 2)
        .modifier(Looks(sections: app.lists(part)))
    }

    private func name(_ way: InsideModel.Way) -> String {
        switch way { case .reason: tr("Sababi"); case .kind: tr("Turi"); case .age: tr("Eskiligi") }
    }
    private var empty: some View {
        Text(app.inside.query.isEmpty ? tr("Fayllar qolmadi") : tr("“\(app.inside.query)” topilmadi")).font(.ui(.strong)).foregroundStyle(.soft).padding(.top, 60)
    }

    private func rows(_ groups: [InsideGroup]) -> some View {
        // Of junk a line stands above the button, and nothing may show under it.
        let line: CGFloat = part.saysPlan ? at.button - at.line + 16 : 0, first = groups.first(where: \.isByHand)?.id
        return ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(groups) { g in
                    let isOpen = !app.inside.folded.contains(g.id)
                    // Where nothing is safe all of it is picked by hand, and nobody has to be told where that begins.
                    if g.id == first, groups.first?.isByHand == false { ByHand(says: groups.contains { $0.isByHand && !$0.quick.isEmpty }) }
                    if list == .all, part != .disk { GroupBar(group: g, isOpen: isOpen) }
                    if isOpen { InsideRows(group: g).padding(.leading, list == .all && part != .disk ? 20 : 0) }
                }
            }
            // The last row can be brought above the button.
            .padding(.bottom, line > 0 ? line + 44 : 64)
        }
        .modifier(KeyWalk(rows: { stops(groups) }, press: press, look: { id in app.lists(part).contains { app[$0].look(id) } }, fold: { id, on in app.lists(part).forEach { app[$0].unfold(id, on) } }))
        .mask(VStack(spacing: 0) { ListFade(foot: line > 0 ? 48 : 70); Color.clear.frame(height: line) })
        // Parted anew it starts at the top.
        .id(app.inside.way)
    }

    private func stops(_ groups: [InsideGroup]) -> [KeyRow] {
        groups.filter { !app.inside.folded.contains($0.id) }.flatMap { g -> [KeyRow] in
            if !g.nodes.isEmpty { return g.nodes.filter(\.canOpen).map { KeyRow("\($0.id)") } }
            if !g.projects.isEmpty { return g.projects.filter { $0.blocked == nil }.map { KeyRow($0.id) } }
            return g.items.filter { $0.verdict != .blocked }.map { KeyRow($0.id) }
        }
    }
    private func press(_ id: String) {
        switch part {
        case .disk: if let node = app.map.things.first(where: { "\($0.id)" == id }) { LayerRow.open(node, in: app) }
        case .ice: app.freezer.projects?.first { $0.id == id }.map(app.freezer.toggle)
        default: app.main(part).press(id)
        }
    }
}

/// A file as macOS shows it on the space bar, from whichever list it is.
struct Looks: ViewModifier {
    let sections: [Section]
    @Environment(AppModel.self) private var app
    func body(content: Content) -> some View {
        content.quickLookPreview(Binding(get: { sections.lazy.compactMap { app[$0].shown }.first }, set: { url in for s in sections { app[s].shown = s == sections.first { app[$0].shown != nil } ? url : nil } }))
    }
}

/// Apart from the list, so that a tick draws the rows it is on and not thousands of others.
private struct InsideRows: View {
    let group: InsideGroup
    @Environment(AppModel.self) private var app
    var body: some View {
        let model = app[group.section]
        if !group.nodes.isEmpty { ForEach(group.nodes) { LayerRow(node: $0) } }
        else if !group.projects.isEmpty { ForEach(group.projects) { ProjectRow(item: $0) } }
        else { ForEach(group.items) { ItemRow(model: model, item: $0, nested: false) } }
    }
}

/// The names of the columns. A press on one puts the rows in its order, and one more turns them round.
struct Columns: View {
    let part: CubePart
    let sections: [Section]
    @Environment(AppModel.self) private var app
    var body: some View {
        let orders = sections.first.map(ListOrder.of) ?? []
        VStack(spacing: 6) {
            HStack(spacing: 13) {
                word(tr("Nomi"), .name)
                Spacer()
                if orders.contains(.date) { word(part == .ice ? tr("Işlatilgan") : tr("Oçilgan"), .date).frame(minWidth: 84, alignment: .trailing) }
                word(tr("Hajmi"), .size).frame(width: part == .ice ? 130 : 84, alignment: .trailing)
            }
            .font(.ui(.note))
            .padding(.leading, 20)
            .padding(.trailing, 20)
            Rectangle().fill(CubeInk.soft).opacity(0.18).frame(height: 1).padding(.horizontal, 8)
        }
    }
    @ViewBuilder private func word(_ title: String, _ column: ListOrder.Column) -> some View {
        if let now = sections.first.map({ app[$0].order }) {
            let isOn = now.column == column, next = now.pressed(column)
            Button { for s in sections { app[s].order = next } } label: {
                HStack(spacing: 3) {
                    Text(title)
                    if isOn { Image(systemName: (column == .name) != now.isReversed ? "arrow.up" : "arrow.down").font(.system(size: 9, weight: .bold)) }
                }
                .foregroundStyle(isOn ? CubeInk.strong : CubeInk.soft)
                .frame(height: 20)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            // What a press will do.
            .help(next.title)
            .accessibilityLabel(title)
            .accessibilityValue(isOn ? now.title : "")
            .accessibilityHint(next.title)
            .accessibilityAddTraits(isOn ? .isSelected : [])
        }
    }
}

/// "Select all" in words, above the rows: all that is shown and surely safe, and nothing that only the person can judge. For a single thing its own tick is enough.
struct EveryRow: View {
    static let height: CGFloat = 46
    private let groups: [InsideGroup]
    init(groups: [InsideGroup]) { self.groups = groups.filter { !$0.isByHand && !$0.quick.isEmpty } }
    @Environment(AppModel.self) private var app
    @Environment(\.colorScheme) private var scheme
    @State private var hovering = false
    var body: some View {
        let all = groups.reduce(0) { $0 + $1.quick.count }, on = groups.reduce(0) { n, g in let ticks = app.ticks(g); return n + g.quick.count { ticks.contains($0) } }
        if all > 1 {
            HStack(spacing: 14) {
                Button { for g in groups { app.tick(g, on != all) } } label: {
                    HStack(spacing: 10) {
                        Tick(isOn: on > 0, isMixed: on > 0 && on < all)
                        Text(on == all ? tr("Belgini oliş") : tr("Hammasini tanlaş")).font(.ui(.body, .semibold)).foregroundStyle(CubeInk.strong)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 32)
                    .background(fill(hovering ? 0.28 : 0, 0.82), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .onHover { hovering = $0 }
                Text(tr("\(all) tadan \(on) tasi tanlangan")).font(.ui(.body, digits: true)).foregroundStyle(CubeInk.soft).contentTransition(.numericText())
                Spacer(minLength: 0)
                Text(Format.size(groups.reduce(0) { $0 + $1.size })).font(.ui(.body, .semibold, digits: true)).foregroundStyle(CubeInk.strong)
            }
            .lineLimit(1)
            .padding(.leading, 8).padding(.trailing, 20)
            .frame(height: Self.height)
            .background(fill(0.12, 0.5), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .padding(.top, 2).padding(.bottom, 8)
            .animation(.snappy(duration: 0.2), value: on)
        }
    }
    private func fill(_ dark: Double, _ light: Double) -> Color { scheme == .dark ? Color([0.549, 0.686, 1]).opacity(dark) : .white.opacity(dark == 0 ? 0 : light) }
}

/// Below it stands what "select all" does not touch.
private struct ByHand: View {
    /// Not where macOS or an open app holds all of it: there is nothing to pick.
    let says: Bool
    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Rectangle().fill(CubeInk.soft).opacity(0.18).frame(height: 1)
            if says { Text(tr("Qölda tanlanadi")).font(.ui(.body)).foregroundStyle(CubeInk.soft) }
        }
        .padding(.horizontal, 20).padding(.top, 14).padding(.bottom, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityAddTraits(.isHeader)
    }
}

private extension AppModel {
    func ticks(_ g: InsideGroup) -> Set<String> { g.section == .freezer ? freezer.selection : self[g.section].selection }
    /// All of it or none.
    func tick(_ g: InsideGroup, _ on: Bool) {
        if g.section == .freezer {
            if on { freezer.selection.formUnion(g.quick) } else { freezer.selection.subtract(g.quick) }
        } else { self[g.section].tick(g.quick, on) }
    }
}

/// The head of a group: its tick, its name, how many and how much.
struct GroupBar: View {
    let group: InsideGroup
    let isOpen: Bool
    @Environment(AppModel.self) private var app

    var body: some View {
        let ticks = app.ticks(group)
        let on = group.quick.count { ticks.contains($0) }
        HStack(spacing: 13) {
            if group.quick.isEmpty { Color.clear.frame(width: 19, height: 19) } else {
                Button { app.tick(group, on != group.quick.count) } label: { Tick(isOn: on > 0, isMixed: on > 0 && on < group.quick.count).padding(4).contentShape(Rectangle()) }
                    .buttonStyle(.plain).padding(-4)
                    .accessibilityLabel(on == group.quick.count ? tr("Belgini oliş") : tr("Hammasini tanlaş"))
            }
            Button { withAnimation(.snappy(duration: 0.25)) { if isOpen { app.inside.folded.insert(group.id) } else { app.inside.folded.remove(group.id) } } } label: {
                HStack(spacing: 9) {
                    Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(CubeInk.soft).rotationEffect(.degrees(isOpen ? 90 : 0)).frame(width: 12)
                    Text(group.title).font(.ui(.body, .semibold)).foregroundStyle(CubeInk.strong)
                    Text(tr("\(group.count) ta")).font(.ui(.note)).foregroundStyle(.soft)
                    Spacer()
                    Text(Format.size(group.size)).font(.ui(.body, .semibold, digits: true)).foregroundStyle(CubeInk.strong)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(.isHeader)
        }
        .padding(.horizontal, 20)
        .frame(height: 48)
    }
}

/// A folder of the disk. Nothing is ticked here: a press leads into it.
private struct LayerRow: View {
    let node: DiskNode
    @Environment(AppModel.self) private var app
    @State private var hovering = false
    @State private var isExplaining = false
    private var leads: Bool { node.canOpen || node.kind == .snapshots }

    static func open(_ node: DiskNode, in app: AppModel) {
        guard node.canOpen else { return }
        withAnimation(.easeInOut(duration: 0.35)) { app.inside.show(nil); app.map.open(node) }
    }

    /// Where it lies too: the disk and the home folder each have a Library.
    private var about: String {
        if node.kind == .system { return MapText.systemHelp }
        if node.kind == .shared { return MapText.sharedHelp }
        if node.kind == .snapshots { return MapText.snapshotsAbout(app.map.snapshots) }
        let share = MapText.share(Double(node.size) / Double(max(1, app.map.focus?.size ?? 1)))
        guard app.map.isAtTop, let folder = node.url?.deletingLastPathComponent().path else { return share }
        return share + ", " + (folder == app.workspace.home.path ? "~" : folder)
    }

    var body: some View {
        HStack(spacing: 13) {
            Image(systemName: node.canOpen ? "folder" : node.kind == .file ? "doc" : "circle.dotted").font(.system(size: 14, weight: .medium)).foregroundStyle(CubeInk.mark).frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(MapText.name(node)).font(.ui(.body, .medium)).lineLimit(1).truncationMode(.middle)
                Text(about).font(.ui(.note, digits: true)).foregroundStyle(.soft).lineLimit(1)
            }
            Spacer(minLength: 12)
            if let url = node.url { RevealButton(url: url) }
            // Never a zero and never a guess where macOS keeps the size to itself.
            if node.kind == .snapshots { Text(tr("hajmi nomaʼlum")).font(.ui(.note)).foregroundStyle(.soft) } else { Text(Format.size(node.size)).font(.ui(.body, .medium, digits: true)).frame(width: 84, alignment: .trailing) }
            Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.faint).opacity(leads ? 1 : 0)
        }
        .padding(.horizontal, 12)
        .frame(height: 52)
        .contentShape(Rectangle())
        .modifier(RowBackground(hovering: hovering && leads, id: "\(node.id)"))
        .onHover { hovering = $0 }
        .onTapGesture(perform: press)
        .popover(isPresented: $isExplaining, arrowEdge: .bottom) { SnapshotsNote() }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(leads ? .isButton : [])
        .accessibilityAction(.default, press)
    }
    private func press() { if node.kind == .snapshots { isExplaining = true } else { Self.open(node, in: app) } }
}

/// One line under the cube of the disk. The rest is told to whoever presses it.
struct SnapshotsLink: View {
    @Environment(AppModel.self) private var app
    @State private var isExplaining = false
    var body: some View {
        Button(MapText.snapshots(app.map.snapshots) + ": " + MapText.snapshotsAbout(app.map.snapshots)) { isExplaining = true }.buttonStyle(CubeLinkStyle())
            .popover(isPresented: $isExplaining, arrowEdge: .top) { SnapshotsNote() }
    }
}

/// What snapshots are, why their size is not here, and when they go.
struct SnapshotsNote: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let all = app.map.snapshots
        VStack(alignment: .leading, spacing: 9) {
            Text(MapText.snapshots(all)).font(.ui(.strong, .semibold))
            Text(tr("Nusxada diskning oldingi holati saqlanadi. Undagi faylning joyi nusxa öçirilganda böşaydi."))
            if app.map.held >= 50_000_000 { Text(tr("Öçirilgan fayllarning \(Format.size(app.map.held)) qismi hali nusxada.")).fontWeight(.medium) }
            if all.allSatisfy(\.isDaily) { Text(tr("Nusxalar odatda bir kun içida avtomatik öçiriladi.")) }
            Text(tr("Umumiy hajmi macOS tomonidan maʼlum qilinmaydi.")).foregroundStyle(.soft)
        }
        .font(.ui(.body))
        // It hangs from a line by the cube, which is short and has colours of its own.
        .foregroundStyle(Color.primary)
        .environment(\.isByTheCube, false)
        .lineLimit(nil)
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 290, alignment: .leading)
        .padding(18)
    }
}

/// What lies in the freezer, each project in its own block of ice.
private struct IceShelf: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let f = app.freezer, query = app.inside.query
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: IceCard.size.width), spacing: 16)], alignment: .leading, spacing: 18) {
                ForEach(f.frozen.filter { query.isEmpty || $0.name.localizedStandardContains(query) }) { IceCard(item: $0, fate: f.fates[$0.id], isFresh: f.fresh.contains($0.id), isFree: !f.isBusy) }
            }
            .padding(.horizontal, 12)
            .padding(.top, 14)
            .padding(.bottom, 64)
        }
        .mask(ListFade())
        .onAppear { f.reload(app.workspace, keepingBack: true) }
        .onDisappear { f.settled() }
    }
}
