import CubeamCore
import Observation
import SwiftUI

/// The page about finished worktrees in the settings of the main app. What is chosen here the menu bar acts upon.
@MainActor @Observable
final class FinishedChoice {
    /// Those that had gathered before all this was switched on, offered once and by project.
    struct Pile: Equatable {
        struct Project: Equatable, Identifiable { let path: String, works: [FinishedWork]; var id: String { path }; var name: String { (path as NSString).lastPathComponent } }
        var projects: [Project], sizes: TogetherSize, chosen: Set<String>
        /// How many are not finished, and how many small files will be laid aside.
        let unfinished: Int
        var outcome: FinishedOutcome?
        var isBusy = false
        var going: [FinishedWork] { projects.filter { chosen.contains($0.path) }.flatMap(\.works) }
        var freed: Int64 { sizes.freed(going.map(\.path)) }
    }

    @ObservationIgnored private let store = FinishedStore()
    /// Knows whether the app may quit.
    @ObservationIgnored weak var app: AppModel?
    var isOn: Bool { didSet { if oldValue != isOn { store.isOn = isOn; BarControl.tellChanged(); if isOn { begin() } } } }
    var tellsRoom: Bool { didSet { if oldValue != tellsRoom { store.tellsRoom = tellsRoom; BarControl.tellChanged() } } }
    var asks: Bool { didSet { if oldValue != asks { store.asks = asks; BarControl.tellChanged() } } }
    var goesWhenMerged: Bool { didSet { if oldValue != goesWhenMerged { store.goesWhenMerged = goesWhenMerged; BarControl.tellChanged() } } }
    var limit: Int { didSet { if oldValue != limit { store.limit = limit; tellSoon() } } }
    var always: [String] { didSet { if oldValue != always { store.always = always; BarControl.tellChanged() } } }
    var limitBytes: Int64 { Int64(limit) * 1_000_000_000 }

    private(set) var link = GitHub.Link.ready
    private(set) var gone: [GoneWorktree] = []
    /// Names of the projects GitHub said nothing about.
    private(set) var silent: [String] = []
    private(set) var isLooking = false
    var pile: Pile?
    /// Being opened again, and what went wrong with it.
    private(set) var returning: Set<UUID> = []
    private(set) var trouble: [UUID: String] = [:]

    init() {
        (isOn, tellsRoom, asks, goesWhenMerged, limit, always) = (store.isOn, store.tellsRoom, store.asks, store.goesWhenMerged, store.limit, store.always)
    }

    /// What the menu bar or another window has changed meanwhile.
    func read() {
        #if DEBUG
        if isPretended { return }
        #endif
        if isOn != store.isOn { isOn = store.isOn }
        always = store.always
        silent = store.silent.map { ($0 as NSString).lastPathComponent }
        // Switched on, and closed before the answer about the heap.
        if isOn, pile == nil { begin() }
        let workspace = FinishedWords.workspace()
        gone = WorktreeShelf(in: workspace, id: BarControl.mainID).all().filter { $0.state != .keeping }
        Task {
            let now = await Task.detached { GitHub.link(in: workspace) }.value
            guard link != now else { return }
            link = now
            // GitHub was connected or lost: the menu bar looks anew at once.
            if isOn { BarControl.tellChanged() }
        }
    }

    @ObservationIgnored private var telling: Task<Void, Never>?
    /// The slider passes many figures on its way.
    private func tellSoon() {
        telling?.cancel()
        telling = Task { try? await Task.sleep(for: .milliseconds(400)); if !Task.isCancelled { BarControl.tellChanged() } }
    }

    // MARK: The first time

    /// Looks for the projects and offers once what has gathered.
    private func begin() {
        guard !store.hasOffered, !isLooking else { return }
        isLooking = true
        let store = store
        Task {
            defer { isLooking = false }
            let found = await Task.detached(priority: .utility) { () -> Pile? in
                guard let desk = FinishedWords.desk() else { return nil }
                let repositories = await desk.repositories()
                store.repositories = repositories.map(\.path)
                let look = await desk.look(repositories, known: store.pulls)
                store.note(look, of: repositories.map(\.path))
                let judged = await desk.judged(look.works.filter { $0.stage != nil }), ready = judged.filter { FinishedWay.listed.allows($0) }
                let sizes = (try? await TogetherSize.measure(ready.map(\.url))) ?? .init()
                let projects = Dictionary(grouping: ready, by: \.repository).map { Pile.Project(path: $0.key, works: $0.value) }.sorted { sizes.freed($0.works.map(\.path)) > sizes.freed($1.works.map(\.path)) }
                return Pile(projects: projects, sizes: sizes, chosen: Set(projects.map(\.path)), unfinished: look.works.count - ready.count)
            }.value
            guard isOn, let found else { return }
            // It counts as offered with the answer, not before: the window may be closed over it.
            if found.projects.isEmpty { store.hasOffered = true } else { pile = found }
            read()
        }
    }

    func cleanPile() {
        guard let p = pile, !p.isBusy, !p.going.isEmpty else { return }
        pile?.isBusy = true
        store.hasOffered = true
        refuse(p.projects.filter { !p.chosen.contains($0.path) })
        let app = app, order = FinishedOrder(p.going, .listed)
        let work = Task.detached(priority: .userInitiated) { await FinishedWords.desk()?.erase(order) }
        app?.beginWork()
        app?.stopFinished = { work.cancel() }
        Task {
            defer { app?.stopFinished = nil; app?.endWork() }
            let out = await work.value
            if let out { Sharing.note(out, in: FinishedWords.workspace()) }
            read()
            BarControl.tellChanged()
            pile?.isBusy = false
            if let out { pile?.outcome = out } else { pile = nil }
        }
    }
    /// They were seen here once. Later each of them would only be the same question again.
    func leavePile() {
        guard let p = pile, !p.isBusy else { return }
        store.hasOffered = true
        if p.outcome == nil { refuse(p.projects, forNow: true) }
        pile = nil
    }
    /// "Later" is no "no": such a one is only not asked about by itself.
    private func refuse(_ projects: [Pile.Project], forNow: Bool = false) {
        guard !projects.isEmpty else { return }
        var book = store.book
        for w in projects.flatMap(\.works) { if forNow { book.passed(w) } else { book.refused(w) } }
        store.book = book
        BarControl.tellChanged()
    }

    // MARK: Those that are gone

    func bringBack(_ g: GoneWorktree) {
        guard returning.insert(g.id).inserted else { return }
        trouble[g.id] = nil
        // Before it stands there again, so that nobody can take it for finished work in between.
        var book = store.book
        book.cameBack(g)
        store.book = book
        let app = app
        app?.beginWork()
        Task {
            defer { app?.endWork() }
            let answer = await Task.detached(priority: .userInitiated) { FinishedWords.desk()?.bringBack([g.id]) }.value
            returning.remove(g.id)
            if let why = answer.map({ $0.failed[g.id] }) ?? tr("Öqib bölmadi") { trouble[g.id] = why }
            read()
            BarControl.tellChanged()
        }
    }
    var hasFiles: Bool { gone.contains { !$0.files.isEmpty } }
    func forgetFiles() {
        Task {
            await Task.detached { WorktreeShelf(in: FinishedWords.workspace(), id: BarControl.mainID).forgetFiles() }.value
            read()
        }
    }

    #if DEBUG
    @ObservationIgnored private var isPretended = false
    func pretend(isOn: Bool, asks: Bool, merged: Bool, limit: Int, always: [String], gone: [GoneWorktree], link: GitHub.Link, pile: Pile? = nil, silent: [String] = []) {
        (store.hasOffered, isPretended, self.silent) = (true, true, silent)
        (self.isOn, self.asks, self.goesWhenMerged, self.limit, self.always, self.gone, self.link, self.pile) = (isOn, asks, merged, limit, always, gone, link, pile)
    }
    #endif
}

// MARK: Pieces of the page

/// Two lines for the Terminal, so that nobody has to look for them.
struct ConnectingGitHub: View {
    let link: GitHub.Link
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(tr("GitHubʼga ulaş")).font(.ui(.lead, .semibold)).accessibilityAddTraits(.isHeader)
            Text(tr("Cubeam PR va mergeʼni GitHubʼning öz dasturi gh orqali biladi. Parol yoki kalit Cubeamʼga berilmaydi.")).font(.ui(.note)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true)
            if link == .missing { step(1, tr("Terminalda ghʼni örnating"), "brew install gh") }
            step(link == .missing ? 2 : 1, tr("GitHub hisobingizga kiring"), "gh auth login")
            Text(tr("Keyin şu oynaga qayting. Ulaniş avtomatik aniqlanadi.")).font(.ui(.note)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true)
            if link == .missing { Link(tr("Homebrew bölmasa: cli.github.com"), destination: URL(string: "https://cli.github.com")!).font(.ui(.note)).buttonStyle(.words) }
        }
        .padding(18)
        .frame(width: 340, alignment: .leading)
    }
    private func step(_ n: Int, _ title: String, _ command: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(verbatim: "\(n). \(title)").font(.ui(.body, .medium))
            HStack {
                Text(verbatim: command).font(.system(size: 13, design: .monospaced)).textSelection(.enabled)
                Spacer(minLength: 8)
                CopyWords(text: command)
            }
            .padding(.horizontal, 10).frame(height: 32)
            .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
    }
}
private struct CopyWords: View {
    let text: String
    @State private var isDone = false
    var body: some View {
        Button(isDone ? tr("Nusxalandi") : tr("Nusxalaş")) {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            isDone = true
            Task { try? await Task.sleep(for: .seconds(2)); isDone = false }
        }
        .font(.ui(.note)).buttonStyle(.words)
    }
}

/// Goes on in the next line where the row ends.
struct Wrapping: Layout {
    var spacing: CGFloat = 6
    private func places(_ width: CGFloat, _ all: Subviews) -> (points: [CGPoint], size: CGSize) {
        var points: [CGPoint] = [], x: CGFloat = 0, y: CGFloat = 0, high: CGFloat = 0, wide: CGFloat = 0
        for v in all {
            let s = v.sizeThatFits(.init(width: width, height: nil))
            if x > 0, x + s.width > width { x = 0; y += high + spacing; high = 0 }
            points.append(CGPoint(x: x, y: y))
            x += s.width + spacing; high = max(high, s.height); wide = max(wide, x - spacing)
        }
        return (points, CGSize(width: wide, height: y + high))
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { places(proposal.width ?? .infinity, subviews).size }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (v, p) in zip(subviews, places(bounds.width, subviews).points) { v.place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: .init(width: min(bounds.width, v.sizeThatFits(.unspecified).width), height: nil)) }
    }
}

// MARK: Sheets

/// What had gathered before, once.
struct PileSheet: View {
    @Environment(FinishedChoice.self) private var finished

    var body: some View {
        if let p = finished.pile {
            VStack(alignment: .leading, spacing: 0) {
                if let out = p.outcome { after(out) } else { offer(p) }
            }
            .padding(26)
            .frame(width: 520, alignment: .leading)
            .interactiveDismissDisabled(p.isBusy)
        }
    }

    @ViewBuilder private func offer(_ p: FinishedChoice.Pile) -> some View {
        let all = p.projects.flatMap(\.works), kept = p.going.reduce(0) { $0 + $1.small }, room = Format.size(p.freed)
        Text(tr("\(all.count) ta tugagan worktree yiğilib qolgan")).display(.medium).accessibilityAddTraits(.isHeader)
        Text(tr("Öçirilsa, \(room) böşaydi. Keyingilari avtomatik kuzatiladi.")).font(.ui(.body)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
        SheetList(count: p.projects.count) {
            ForEach(p.projects) { project in
                let isOn = p.chosen.contains(project.path)
                Button {
                    if isOn { finished.pile?.chosen.remove(project.path) } else { finished.pile?.chosen.insert(project.path) }
                } label: {
                    SheetRow(name: project.name, detail: Self.state(project.works), size: p.sizes.freed(project.works.map(\.path))) { SquareTick(isOn: isOn) } end: {}
                }
                .buttonStyle(.plain).accessibilityElement(children: .combine).tickRow(isOn) { if isOn { finished.pile?.chosen.remove(project.path) } else { finished.pile?.chosen.insert(project.path) } }.help(project.path)
            }
        }
        .disabled(p.isBusy)
        Text([p.unfinished > 0 ? tr("Yana \(p.unfinished) tasining işi tugamagan, ularga tegilmaydi.") : nil, tr("Butunlay öçadi, Savatga tuşmaydi."), kept > 0 ? tr("\(kept) ta .env kabi fayl 30 kun saqlanadi.") : nil].compactMap(\.self).joined(separator: " "))
            .font(.ui(.note)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true)
        HStack(spacing: 12) {
            Spacer()
            if p.isBusy { ProgressView().controlSize(.small) }
            ButtonRow(least: 112) {
                Button(tr("Keyinroq")) { finished.leavePile() }.buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
                Button(tr("Tozalaş · \(room)")) { finished.cleanPile() }.buttonStyle(GlazeButtonStyle()).disabled(p.going.isEmpty)
            }
        }
        .disabled(p.isBusy)
        .padding(.top, 20)
    }
    @ViewBuilder private func after(_ out: FinishedOutcome) -> some View {
        let w = FinishedText.done(out)
        Text(w.title).display(.medium).accessibilityAddTraits(.isHeader)
        Text(w.line).font(.ui(.body)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
        HStack { Spacer(); Button(tr("Yopiş")) { finished.leavePile() }.buttonStyle(QuietButtonStyle()).keyboardShortcut(.defaultAction) }.padding(.top, 20)
    }

    private static func state(_ works: [FinishedWork]) -> String {
        let n = works.count, merged = works.count { $0.stage == .merged }
        return merged == n ? (n == 1 ? tr("1 ta, merge bölgan") : tr("\(n) ta, hammasi merge bölgan")) : merged == 0 ? tr("\(n) ta, PR yuborilgan") : tr("\(n) ta, \(merged) tasi merge bölgan")
    }
}

/// Everything that has gone in the last thirty days, each with a way back.
struct GoneSheet: View {
    @Environment(FinishedChoice.self) private var finished
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var isAsking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(tr("Öçirilgan worktreeʼlar")).display(.medium).accessibilityAddTraits(.isHeader)
            Text(tr("Qaytarsangiz, git uni öşa joyda yana oçadi va .env kabi fayllar joyiga qöyiladi. node_modules kabilar qayta yuklanadi.")).font(.ui(.body)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
            SheetList(count: finished.gone.count) { ForEach(finished.gone) { row($0) } }
            HStack(spacing: 12) {
                if finished.hasFiles { Button(tr("Saqlangan fayllarni hozir öçiriş…")) { isAsking = true }.buttonStyle(.words) }
                Spacer()
                Button(tr("Yopiş")) { dismiss() }.buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
            }
        }
        .padding(26)
        .frame(width: 520, alignment: .leading)
        .confirmationDialog(tr("Saqlangan fayllar butunlay öçiriladi"), isPresented: $isAsking) {
            Button(tr("Butunlay öçiriş"), role: .destructive) { finished.forgetFiles() }
            Button(tr("Bekor qiliş"), role: .cancel) {}
        } message: { Text(tr("Worktreeʼni keyin ham qaytarsa böladi, faqat .env kabi fayllarisiz.")) }
    }

    private func row(_ g: GoneWorktree) -> some View {
        SheetRow(name: g.name, detail: finished.trouble[g.id] ?? "\(g.project) · \(Self.when(g.at)) · \(tr("\(g.daysLeft()) kun qoldi"))", warns: finished.trouble[g.id] != nil, size: g.size) {} end: {
            Group {
                if g.state == .back, !g.owesFiles {
                    HStack(spacing: 5) { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(Palette.mark(scheme)); Text(tr("Qaytdi")).font(.ui(.body, .medium)) }
                } else if finished.returning.contains(g.id) { ProgressView().controlSize(.small) } else {
                    Button(tr("Qaytariş")) { finished.bringBack(g) }.buttonStyle(.words)
                }
            }
            .frame(minWidth: 74, alignment: .trailing)
        }
        .help(g.path)
    }

    /// "bugun 14:20", "keça 18:05", "23-dekabr"
    static func when(_ date: Date, now: Date = .now) -> String {
        let time = date.formatted(.dateTime.hour(.twoDigits(amPM: .abbreviated)).minute(.twoDigits).locale(Format.locale))
        switch Format.days(since: date, now: now) {
        case 0: return tr("bugun \(time)")
        case 1: return tr("keça \(time)")
        default: return date.formatted(.dateTime.day().month(.wide).locale(Format.locale))
        }
    }
}

private struct SheetList<Rows: View>: View {
    let count: Int
    @ViewBuilder let rows: Rows
    var body: some View {
        Group {
            if count > 7 { ScrollView { VStack(spacing: 0) { rows } }.frame(height: 400) } else { VStack(spacing: 0) { rows } }
        }
        .padding(.vertical, 5)
        .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.vertical, 18)
    }
}
private struct SheetRow<Start: View, End: View>: View {
    let name: String, detail: String
    var warns = false
    let size: Int64
    @ViewBuilder let start: Start
    @ViewBuilder let end: End
    var body: some View {
        HStack(spacing: 12) {
            start
            VStack(alignment: .leading, spacing: 0) {
                Text(name).font(.ui(.body, .medium)).truncationMode(.middle).lineLimit(1)
                Text(detail).font(.ui(.note)).foregroundStyle(warns ? AnyShapeStyle(Warn()) : AnyShapeStyle(.soft)).lineLimit(warns ? 3 : 1)
            }
            Spacer(minLength: 8)
            Text(Format.size(size)).font(.ui(.note, digits: true)).foregroundStyle(.soft).fixedSize()
            end
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .contentShape(Rectangle())
    }
}
