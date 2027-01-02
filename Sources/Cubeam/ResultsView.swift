import CubeamCore
import QuickLook
import SwiftUI

/// Reading goes on, here or on another page.
struct LookingNow: View {
    var body: some View {
        HStack(spacing: 7) {
            ProgressView().controlSize(.mini)
            Text(tr("Tekşirilmoqda")).font(.ui(.body)).foregroundStyle(.soft)
        }
        .accessibilityElement(children: .combine)
    }
}

struct Panel: ViewModifier {
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        content
            .background(.sheet, in: shape)
            .clipShape(shape)
            .overlay { shape.strokeBorder(scheme == .dark ? .white.opacity(0.09) : .black.opacity(0.05)) }
            .shadow(color: .black.opacity(scheme == .dark ? 0 : 0.045), radius: 10, y: 3)
    }
}

/// The big button of the list on screen, for the menu. nil while it cannot be pressed.
struct CleanCommand: Equatable, Sendable {
    let title: String
    /// Which button: two lists may give it the same name.
    let id: UUID
    let run: @MainActor @Sendable () -> Void
    static func == (a: Self, b: Self) -> Bool { a.title == b.title && a.id == b.id }

    struct Key: PreferenceKey {
        static let defaultValue: CleanCommand? = nil
        static func reduce(value: inout CleanCommand?, nextValue: () -> CleanCommand?) { value = nextValue() ?? value }
    }
}

extension View {
    /// `isForGood`: one yes covers the Trash and the erasing after it.
    func confirmClean(isPresented: Binding<Bool>, section: Section, isForGood: Bool = false) -> some View {
        modifier(ConfirmClean(isPresented: isPresented, section: section, isForGood: isForGood))
    }
}

private struct ConfirmClean: ViewModifier {
    @Binding var isPresented: Bool
    let section: Section, isForGood: Bool
    @Environment(AppModel.self) private var app

    func body(content: Content) -> some View {
        content.sheet(isPresented: $isPresented) {
            ConfirmSheet(section: section, parts: ConfirmSheet.parts(section, in: app), isForGood: isForGood) { _ in
                isPresented = false
                if isForGood { app.makeRoom(section) } else { app.clean(section) }
            } cancel: { isPresented = false }
            .presentationBackground(.dialog)
        }
        #if DEBUG
        .onAppear {
            guard let word = ProcessInfo.processInfo.environment["CUBEAM_CONFIRM"] else { return }
            Task {
                // The assistant has nothing to ask about before its plan is there.
                while section == .assistant, app.pending(section).isEmpty { try? await Task.sleep(for: .milliseconds(200)) }
                if word == "all" { app[section].selection = Set(app[section].items.filter { $0.verdict != .blocked }.map(\.id)) }
                isPresented = true
            }
        }
        #endif
    }
}

/// Shows exactly what will move, by the place it is from, risky things first. A tick can still be taken back here.
struct ConfirmSheet: View {
    struct Part: Identifiable {
        let id: String, title: String, model: SectionModel, items: [CleanItem]
    }
    /// As they were when the question came up: what is unticked here stays in sight.
    @State private var parts: [Part]
    let section: Section, isForGood: Bool
    let confirm: ([Part]) -> Void
    let cancel: () -> Void
    @Environment(AppModel.self) private var app

    init(section: Section, parts: [Part], isForGood: Bool = false, confirm: @escaping ([Part]) -> Void, cancel: @escaping () -> Void) {
        self.section = section
        self.isForGood = isForGood
        _parts = State(initialValue: parts)
        self.confirm = confirm
        self.cancel = cancel
    }

    @MainActor private static func order(_ items: [CleanItem]) -> [CleanItem] { items.sorted { ($0.skipsTrash ? 1 : 0, $0.verdict, $0.size) > ($1.skipsTrash ? 1 : 0, $1.verdict, $1.size) } }
    @MainActor static func parts(_ section: Section, in app: AppModel) -> [Part] { parts(of: app[section].selected, in: app[section]) }
    /// Things of one list, under the names of their groups.
    @MainActor static func parts(of items: [CleanItem], in model: SectionModel) -> [Part] {
        // An app comes with what it left.
        if model.section == .apps {
            let ids = Set(items.map(\.id))
            return model.apps.map { a in Part(id: a.id, title: a.app.name, model: model, items: ([a.app] + a.leftovers).filter { ids.contains($0.id) }) }.filter { !$0.items.isEmpty }
        }
        return Dictionary(grouping: items, by: \.group).map { Part(id: model.section.rawValue + $0.text, title: $0.text, model: model, items: order($1)) }
            .sorted { $0.items.reduce(0) { $0 + $1.size } > $1.items.reduce(0) { $0 + $1.size } }
    }

    private func isOn(_ item: CleanItem, _ part: Part) -> Bool { part.model.isGoing(item) }
    /// An app is spared as a whole, like in its own list.
    private func toggle(_ item: CleanItem, _ part: Part) { part.model.press(item.id, among: Set(parts.flatMap { $0.items.map(\.id) })) }

    var body: some View {
        let items = CleanItem.once(parts.flatMap { p in p.items.filter { isOn($0, p) } })
        let direct = items.count(where: \.skipsTrash), size = Format.size(items.reduce(0) { $0 + $1.size })
        // What goes for good by this one yes. Everything else only comes to the Trash.
        let anew = isForGood ? items.filter(\.comesBack) : [], isAll = !anew.isEmpty && anew.count == items.count
        VStack(alignment: .leading, spacing: 0) {
            Text(title(items, size, direct, anew, isAll)).display(.medium).contentTransition(.numericText())
            if let why = reason(items, direct, anew, isAll) {
                Text(why).font(.ui(.body)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
            }
            // Said beforehand: a password window that nobody expects frightens.
            if items.contains(where: \.asksPassword) {
                Label(tr("Öçiriş uçun macOS paroli kerak"), systemImage: "lock").font(.ui(.body)).foregroundStyle(.soft).padding(.top, 6)
            }
            // Nobody's app disappears from the screen without a word.
            let open = Closing.needed(for: items, running: app.openApps, at: AppModel.runningPlaces())
            if let name = open.values.first {
                Label(open.count == 1 ? tr("\(name) hozir oçiq, avval yopiladi") : tr("\(open.count) ta ilova hozir oçiq, avval yopiladi"), systemImage: "power").font(.ui(.body)).foregroundStyle(.soft).padding(.top, 6)
            }
            ScrollView {
                LazyVStack(spacing: 0, pinnedViews: .sectionHeaders) {
                    ForEach(parts) { part in
                        SwiftUI.Section {
                            ForEach(part.items) { row($0, part) }
                        } header: { header(part) }
                    }
                }
                .padding(.bottom, 6)
            }
            .frame(height: 300)
            .modifier(KeyWalk(rows: { parts.flatMap(\.items).map { KeyRow($0.id) } }, press: { id in
                for p in parts { if let i = p.items.first(where: { $0.id == id }) { return toggle(i, p) } }
            }))
            .background(.primary.opacity(0.04))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.vertical, 18)
            SheetButtons {
                Button(tr("Bekor qiliş"), action: cancel).buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
                Button(isAll ? tr("Butunlay öçiriş") : direct == 0 && anew.isEmpty ? tr("Savatga köçiriş") : tr("Tozalaş")) { confirm(parts) }.buttonStyle(GlazeButtonStyle())
                    // What cannot be brought back needs a deliberate click.
                    .keyboardShortcut(direct == 0 && anew.isEmpty ? .defaultAction : nil)
                    .disabled(items.isEmpty)
            }
        }
        .animation(.snappy(duration: 0.2), value: items.count)
        .padding(28)
        .frame(width: 560)
    }

    private func header(_ part: Part) -> some View {
        let on = part.items.filter { isOn($0, part) }
        return HStack {
            Text(part.title).font(.ui(.note, .semibold)).lineLimit(1).truncationMode(.middle)
            Spacer()
            Text(on.isEmpty ? tr("qoladi") : Format.size(on.reduce(0) { $0 + $1.size })).font(.ui(.note, .semibold, digits: true))
        }
        .foregroundStyle(.soft)
        .padding(.horizontal, 14)
        .frame(height: 32)
        .background { Rectangle().fill(.heading) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func row(_ item: CleanItem, _ part: Part) -> some View {
        let on = isOn(item, part)
        return HStack(spacing: 11) {
            Tick(isOn: on)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.fullName).font(.ui(.body, .medium)).lineLimit(1).truncationMode(.middle)
                // The orange sign stands next to its reason.
                NoteLine(item: item)
            }
            Spacer()
            Text(Format.size(item.size)).font(.ui(.note, digits: true)).foregroundStyle(.soft)
        }
        .opacity(on ? 1 : 0.55)
        .padding(8)
        .modifier(KeyMark(id: item.id))
        .padding(.horizontal, 6)
        .contentShape(Rectangle())
        .onTapGesture { toggle(item, part) }
        .oneRow(item.id)
        .tickRow(on) { toggle(item, part) }
    }

    private func title(_ items: [CleanItem], _ size: String, _ direct: Int, _ anew: [CleanItem], _ isAll: Bool) -> String {
        if items.isEmpty { return tr("Fayllar tanlanmagan") }
        if isAll { return tr("\(size) butunlay öçiriladi") }
        let gone = items.filter { if case .application = $0.kind { true } else { false } }
        if section == .apps, let one = gone.first { return gone.count == 1 ? tr("\(one.name) Savatga köçiriladi") : tr("\(gone.count) ta ilova Savatga köçiriladi") }
        return direct == 0 && anew.isEmpty ? tr("\(size) Savatga köçiriladi") : tr("\(size) tozalanadi")
    }

    /// Only what the list and the button do not say by themselves.
    private func reason(_ items: [CleanItem], _ direct: Int, _ anew: [CleanItem], _ isAll: Bool) -> String? {
        if items.isEmpty { return nil }
        let risky = items.count { $0.verdict == .review }
        if isAll { return tr("Kerakli fayllar keyin qayta yaratiladi") }
        if !anew.isEmpty {
            let size = anew.reduce(0) { $0 + $1.size }
            return tr("\(Format.size(size)) butunlay öçiriladi, \(Format.size(items.reduce(0) { $0 + $1.size } - size)) Savatga köçiriladi")
        }
        if section == .apps { return nil }
        if direct > 0 { return tr("\(direct) tasi butunlay öçiriladi, ularni qayta tiklab bölmaydi") }
        if risky == 0 { return nil }
        if items.allSatisfy({ if case .copy = $0.kind { true } else { false } }) { return tr("Har bir fayldan kamida bitta nusxa saqlanadi") }
        return tr("\(risky) ta fayl qölda tanlangan. Yana bir körib çiqing")
    }
}

extension CleanItem {
    /// An app that is not open, or what it left. Picked by the person, so nothing to warn of.
    var isOfApp: Bool { switch kind { case .application, .trace: verdict != .blocked; default: false } }
    /// A file with something to look at, not a folder.
    var canBeSeen: Bool { switch kind { case .largeFile: Reason.of(self) != .phones; case .copy: true; default: false } }
}

// MARK: Rows

struct Tick: View {
    let isOn: Bool
    /// Some of what it stands for is ticked, some is not.
    var isMixed = false
    var enabled = true
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isByTheCube) private var isByTheCube
    /// In the room of the cube an empty box is a piece of the same white.
    private var empty: Color { isByTheCube && enabled ? .white.opacity(scheme == .dark ? 0.07 : 0.8) : .clear }
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(isOn ? Palette.glaze : empty)
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(isOn ? Palette.mark(scheme).opacity(0.6) : .primary.opacity(enabled ? 0.28 : 0.10), lineWidth: 1.2)
            Image(systemName: !enabled ? "lock.fill" : isMixed ? "minus" : "checkmark")
                .font(.system(size: enabled ? 10 : 8, weight: .bold))
                .foregroundStyle(enabled ? AnyShapeStyle(.white) : AnyShapeStyle(.faint))
                .scaleEffect(isOn || !enabled ? 1 : 0.3)
                .opacity(isOn || !enabled ? 1 : 0)
        }
        .frame(width: 19, height: 19)
        .animation(.spring(duration: 0.28, bounce: 0.35), value: isOn)
    }
}

struct RowBackground: ViewModifier {
    let hovering: Bool
    /// For the arrow keys.
    var id = ""
    func body(content: Content) -> some View {
        content
            .background(.primary.opacity(hovering ? 0.045 : 0), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .modifier(KeyMark(id: id))
            .padding(.horizontal, 8)
    }
}

/// Whoever pressed an app on the cube sees by this light which row is its own.
struct RowLight: ViewModifier {
    let isOn: Bool
    @Environment(\.colorScheme) private var scheme
    func body(content: Content) -> some View {
        content.background {
            let shape = RoundedRectangle(cornerRadius: 10, style: .continuous), color = Palette.mark(scheme)
            shape.fill(color.opacity(0.26)).overlay { shape.strokeBorder(color, lineWidth: 1.5) }.opacity(isOn ? 1 : 0)
        }
    }
}

/// The way to a file in Finder. The pointer over it tells where the file lies, on every page the same.
struct RevealButton: View {
    let url: URL
    static func show(_ url: URL) { NSWorkspace.shared.activateFileViewerSelecting([url]) }
    var body: some View {
        Button { Self.show(url) } label: {
            Image(systemName: "folder").font(.system(size: 12, weight: .medium)).frame(width: 26, height: 26).contentShape(Rectangle())
        }
        .buttonStyle(IconInRow())
        .help(url.path + "\n" + tr("Finderʼda körsatiş"))
        .accessibilityLabel(tr("Finderʼda körsatiş"))
    }
}

/// A file as macOS shows it on the space bar.
struct LookButton: View {
    let model: SectionModel
    let url: URL
    var body: some View {
        Button { model.shown = url } label: { Image(systemName: "eye").font(.system(size: 12, weight: .medium)).frame(width: 26, height: 26).contentShape(Rectangle()) }
            .buttonStyle(IconInRow())
            .help(tr("Oçmasdan köriş (böş joy tugmasi)"))
            .accessibilityLabel(tr("Oçmasdan köriş"))
    }
}

extension EnvironmentValues {
    /// In a long list of one kind the small buttons of a row come with the pointer, and nothing is said that would be said of every row.
    @Entry var isQuiet = false
}

private struct ToolsInRow: ViewModifier {
    let hovering: Bool
    @Environment(\.isQuiet) private var isQuiet
    func body(content: Content) -> some View { content.opacity(isQuiet && !hovering ? 0 : 1) }
}

/// Shows what belongs to a row, and turns with it.
struct UnfoldButton: View {
    let isOpen: Bool
    let action: () -> Void
    static func name(_ isOpen: Bool) -> String { isOpen ? tr("Qoldiqlarni yaşiriş") : tr("Qoldiqlarni körsatiş") }
    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                .rotationEffect(.degrees(isOpen ? 90 : 0)).frame(width: 28, height: 28).contentShape(Rectangle())
        }
        .buttonStyle(.plain).foregroundStyle(.soft).accessibilityLabel(Self.name(isOpen))
    }
}

/// Always there, so nothing has to be found first. It only lights up under the pointer.
private struct IconInRow: ButtonStyle {
    @State private var hovering = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(hovering ? AnyShapeStyle(.primary) : AnyShapeStyle(.soft))
            .background(.primary.opacity(configuration.isPressed ? 0.12 : hovering ? 0.07 : 0), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .onHover { hovering = $0 }
    }
}

/// What the right button offers on a row.
struct RowMenu: View {
    let model: SectionModel
    let item: CleanItem
    var body: some View {
        if item.verdict != .blocked { Button(model.selection.contains(item.id) ? tr("Belgini oliş") : tr("Belgilaş")) { model.press(item.id) } }
        if item.canBeSeen { Button(tr("Oçmasdan köriş")) { model.shown = item.url } }
        if !item.skipsTrash {
            Divider()
            Button(tr("Finderʼda körsatiş")) { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
            Button(tr("Yölini nusxalaş")) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(item.url.path, forType: .string)
            }
        }
    }
}

struct ItemRow: View {
    let model: SectionModel
    let item: CleanItem
    /// False when a cache is listed without its worktree, so its name has to say where it is.
    var nested: Bool?
    @State private var hovering = false

    var body: some View {
        let on = model.selection.contains(item.id)
        let nested = nested ?? (item.parentID != nil)
        HStack(spacing: 13) {
            Tick(isOn: on, enabled: item.verdict != .blocked)
            if item.kind == .junk { OwnerIcon(folder: item.url.lastPathComponent) }
            VStack(alignment: .leading, spacing: 2) {
                Text(nested ? item.name : item.fullName).font(.ui(.body, .medium)).lineLimit(1).truncationMode(.middle)
                NoteLine(item: item)
            }
            Spacer(minLength: 12)
            HStack(spacing: 2) {
                if item.canBeSeen { LookButton(model: model, url: item.url) }
                if !item.skipsTrash { RevealButton(url: item.url) }
            }
            .modifier(ToolsInRow(hovering: hovering))
            .accessibilityHidden(true)
            // Caches are written to all the time, so there every row would only say "today".
            if model.section != .junk, let ago = Format.ago(item.lastUsed) {
                Text(ago).font(.ui(.note)).foregroundStyle(.soft).lineLimit(1).fixedSize().frame(minWidth: 84, alignment: .trailing)
            }
            Text(Format.size(item.size)).font(.ui(.body, .medium, digits: true)).frame(width: 84, alignment: .trailing)
        }
        // Caches sit under the worktree they belong to.
        .padding(.leading, nested ? 44 : 12)
        .padding(.trailing, 12)
        .frame(height: nested ? 48 : 56)
        .contentShape(Rectangle())
        .modifier(RowBackground(hovering: hovering, id: item.id))
        .onHover { hovering = $0 }
        .onTapGesture { model.toggle(item) }
        .contextMenu { RowMenu(model: model, item: item) }
        .oneRow(item.id) {
            if item.canBeSeen { Button(tr("Oçmasdan köriş")) { model.shown = item.url } }
            if !item.skipsTrash { Button(tr("Finderʼda körsatiş")) { RevealButton.show(item.url) } }
        }
        .tickRow(on, enabled: item.verdict != .blocked) { model.toggle(item) }
    }
}

/// The icon of the app a folder in Library belongs to. A folder of an app that is gone gets a plain one.
private struct OwnerIcon: View {
    let folder: String
    var body: some View {
        AppPicture(source: .folder(folder, home: .homeDirectory), size: 28) {
            Image(systemName: "folder").font(.system(size: 12, weight: .medium)).foregroundStyle(.soft)
                .frame(width: 24, height: 24)
                .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
    }
}

struct NoteLine: View {
    let item: CleanItem
    @Environment(\.isQuiet) private var isQuiet
    var body: some View {
        // Large files are always the person's choice, so a warning on every row would say nothing.
        let warns = item.inside != nil || !isQuiet && item.verdict != .safe && item.kind != .largeFile && !item.isOfApp
        HStack(spacing: 5) {
            if warns { Image(systemName: "exclamationmark.circle.fill").font(.system(size: 11)).foregroundStyle(Warn()).accessibilityHidden(true) }
            if case .application = item.kind { Text(tr("Ilovaning özi")) } else { Text([item.inside?.words.text, item.note.text].compactMap { $0 }.joined(separator: ", ")) }
        }
            .font(.ui(.note))
            .foregroundStyle(.soft)
            .lineLimit(1)
            // Of a folder the end says the most, of a sentence the beginning.
            .truncationMode(isQuiet || item.kind == .largeFile ? .middle : .tail)
    }
}

/// Fired-clay tone that stays readable on both rooms.
struct Warn: ShapeStyle {
    func resolve(in e: EnvironmentValues) -> Color {
        e.colorScheme == .dark ? Color(red: 0.95, green: 0.66, blue: 0.42) : Color(red: 0.66, green: 0.29, blue: 0.08)
    }
}

struct GroupHeader: View {
    let model: SectionModel
    let group: RowGroup

    var body: some View {
        let quick = group.quick
        let all = !quick.isEmpty && quick.allSatisfy { model.selection.contains($0.id) }
        HStack(spacing: 10) {
            Text(group.title.text).font(.ui(.body, .semibold))
            Text(tr("\(group.count) ta")).font(.ui(.note)).foregroundStyle(.soft)
            Spacer()
            if !quick.isEmpty {
                Button(all ? tr("Belgini oliş") : !group.sets.isEmpty ? tr("Keraksizlarini tanlaş") : quick.count == group.items.count ? tr("Hammasini tanlaş") : tr("Bexatarlarini tanlaş")) { model.toggleQuick(in: group) }
                    .buttonStyle(.words)
                    .font(.ui(.note))
            }
            Text(Format.size(group.size)).font(.ui(.body, .semibold, digits: true)).frame(minWidth: 84, alignment: .trailing)
        }
        .padding(.horizontal, 20)
        .frame(height: 46)
        .accessibilityElement(children: .contain)
    }
}

struct AppRow: View {
    let model: SectionModel
    let app: InstalledApp
    @Environment(AppModel.self) private var all
    @State private var hovering = false

    /// Whether it is open now goes away by itself as soon as it is closed.
    private var line: String {
        let isOpen = all.isOpen(app)
        if app.isGone { return app.app.mayBeYours ? tr("Ilova öçirilgan, sizniki bölişi mumkin bölgan fayllar qolgan") : app.isOnlyMemory ? tr("Ilova öçirilgan, içki maʼlumotlari qolgan") : tr("Ilova öçirilgan, \(app.places) ta qoldiq aniqlandi") }
        let left = app.places == 0 ? nil : tr("\(app.places) ta qoldiq, \(Format.size(app.total - app.app.size))")
        let what = isOpen ? [tr("Hozir oçiq"), left].compactMap { $0 }.joined(separator: ", ") : left ?? tr("Ilovaning özi")
        return app.stays < Staying.least ? what : what + ", " + tr("\(Format.size(app.stays)) qoladi")
    }

    var body: some View {
        let on = model.selection.contains(app.app.id), open = model.unfolded.contains(app.id), hasMore = !app.leftovers.isEmpty || app.staying?.isEmpty == false
        VStack(spacing: 0) {
            HStack(spacing: 13) {
                Tick(isOn: on)
                // Of one that is gone there is no picture, only the place where it stood.
                if app.isGone { Image(systemName: "app.dashed").font(.system(size: 27, weight: .light)).foregroundStyle(.soft).frame(width: 32, height: 32).accessibilityHidden(true) } else { AppPicture(path: app.app.url.path, size: 32) }
                VStack(alignment: .leading, spacing: 2) {
                    Text(app.app.name).font(.ui(.body, .medium)).lineLimit(1)
                    Text(line).font(.ui(.note)).foregroundStyle(.soft)
                }
                Spacer(minLength: 12)
                RevealButton(url: app.app.url).modifier(ToolsInRow(hovering: hovering)).accessibilityHidden(true)
                if hasMore { UnfoldButton(isOpen: open) { model.unfold(app.id, !open) }.accessibilityHidden(true) }
                // The head of the column says what day it is.
                Text(Format.ago(app.opened) ?? "").font(.ui(.note)).foregroundStyle(.soft).lineLimit(1).fixedSize().frame(minWidth: 84, alignment: .trailing)
                Text(Format.size(app.total)).font(.ui(.body, .medium, digits: true)).frame(width: 84, alignment: .trailing)
            }
            .padding(.horizontal, 12)
            .frame(height: 60)
            .contentShape(Rectangle())
            .modifier(RowLight(isOn: all.inside.lit == app.id))
            .modifier(RowBackground(hovering: hovering, id: app.id))
            .onHover { hovering = $0 }
            .onTapGesture { model.toggle(app) }
            .contextMenu {
                RowMenu(model: model, item: app.app)
                if hasMore {
                    Divider()
                    Button(UnfoldButton.name(open)) { model.unfold(app.id, !open) }
                }
            }
            .oneRow(app.id) {
                Button(tr("Finderʼda körsatiş")) { RevealButton.show(app.app.url) }
                if hasMore { Button(UnfoldButton.name(open)) { model.unfold(app.id, !open) } }
            }
            .tickRow(on) { model.toggle(app) }
            if open {
                ForEach(app.leftovers) { LeftoverRow(model: model, item: $0) }
                StayingRows(app: app)
            }
        }
        .padding(.top, 2)
    }
}

/// One purpose of what an app keeps outside itself.
struct LeftoverRow: View {
    let model: SectionModel
    let item: CleanItem
    /// Under the name of its app.
    var inset: CGFloat = 58
    var body: some View {
        let isFree = model.isFree(item), canTick = item.verdict != .blocked && isFree, on = isFree && model.selection.contains(item.id)
        HStack(spacing: 10) {
            Tick(isOn: on, enabled: canTick)
            Text(item.fullName).font(.ui(.note)).lineLimit(1).truncationMode(.middle)
            Text([item.note.text, item.goesOnlyWith == nil ? nil : tr("faqat ilova bilan"), item.asksPassword ? tr("parol söraladi") : nil].compactMap { $0 }.joined(separator: ", ")).font(.ui(.small)).foregroundStyle(.soft).lineLimit(1)
            Spacer()
            // Whoever ticks their own work looks at it first.
            if item.mayBeYours { RevealButton(url: item.url) }
            Text(Format.size(item.size)).font(.ui(.note, digits: true)).foregroundStyle(.soft)
        }
        .padding(.leading, inset).padding(.trailing, 12)
        .frame(height: 38)
        .modifier(KeyMark(id: item.id))
        .padding(.horizontal, 8)
        .contentShape(Rectangle())
        .onTapGesture { model.toggle(item) }
        .contextMenu { RowMenu(model: model, item: item) }
        .oneRow(item.id)
        .tickRow(on, enabled: canTick) { model.toggle(item) }
    }
}

/// What stays when the app goes, a line for each reason. There is nothing to tick: whoever wants it gone looks at it in Finder.
struct StayingRows: View {
    let app: InstalledApp
    var inset: CGFloat = 58
    var body: some View {
        ForEach(app.staying ?? [], id: \.why) { s in
            HStack(spacing: 10) {
                Tick(isOn: false).hidden()
                Text(s.why.title.text).font(.ui(.note)).lineLimit(1)
                Text(tr("qoladi")).font(.ui(.small)).lineLimit(1)
                Spacer()
                RevealButton(url: URL(filePath: s.path))
                Text(Format.size(s.size)).font(.ui(.note, digits: true))
            }
            .foregroundStyle(.soft)
            .padding(.leading, inset).padding(.trailing, 12)
            .frame(height: 38)
            .padding(.horizontal, 8)
            .accessibilityElement(children: .combine)
        }
    }
}

/// On the page of the result: how much of the apps that went is still here, and why.
struct StayedLine: View {
    let stayed: [Staying]
    var body: some View {
        if let most = stayed.max(by: { $0.size < $1.size }) {
            HStack(spacing: 8) {
                Text(tr("\(stayed.reduce(0) { $0 + ($1.files ?? 1) }) ta fayl qoldi, \(Format.size(stayed.reduce(0) { $0 + $1.size }))") + ". " + most.why.title.text).foregroundStyle(.soft)
                Button(tr("Finderʼda körsatiş")) { NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: most.path)]) }.buttonStyle(.words)
            }
            .font(.ui(.body))
        }
    }
}

/// The room of caches is not won for ever, and whoever cleans should hear it from us first.
struct GrowsBackLine: View {
    let outcome: Outcome
    var body: some View {
        let back = outcome.growsBack
        if back >= max(50_000_000, outcome.cleared / 10) {
            Text(back == outcome.cleared ? tr("Vaqtinça fayllar keyinroq yana yiğiladi") : tr("Şundan \(Format.size(back)) vaqtinça fayl, ular keyinroq yana yiğiladi")).font(.ui(.body)).foregroundStyle(CubeInk.soft)
        }
    }
}

/// Lettering comes in once the tiles under it have nearly stopped.
struct Settled: ViewModifier {
    let after: Double
    @State private var isShown = false
    func body(content: Content) -> some View {
        content
            .opacity(isShown ? 1 : 0)
            .onAppear { withAnimation(.easeOut(duration: 0.35).delay(after)) { isShown = true } }
    }
}
