import AppKit
import CubeamCore
import SwiftUI

/// Anonymous data about the Mac for whoever makes Cubeam better. Nothing is gathered or sent before a yes.
enum Sharing {
    /// The person's own yes. Without it nothing happens at all.
    static let on = "share.on"
    /// Which terms have been answered.
    static let answered = "share.answered"
    /// The number of the terms as `ShareQuestion` and `PrivacyPage` state them. One more whenever anything in them changes: a new kind of data, another purpose, somebody else who gets it.
    /// Then nothing is sent until the new ones are agreed to. The server has to know the number first (`TERMS` in share/rules.js).
    static let terms: Int = {
        #if DEBUG
        if let test = ProcessInfo.processInfo.environment["CUBEAM_SHARE_TERMS"].flatMap(Int.init) { return test }
        #endif
        return 1
    }()

    /// The server's address in Info.plist. Empty until there is one, and then nothing about this is shown.
    static let address: URL? = {
        #if DEBUG
        if let test = ProcessInfo.processInfo.environment["CUBEAM_SHARE_URL"] { return Feedback.address(test) }
        #endif
        return Feedback.address(Bundle.main.object(forInfoDictionaryKey: "CubeamShare") as? String)
    }()

    private static var consent: ShareConsent { ShareConsent(isOn: UserDefaults.standard.bool(forKey: on), answered: UserDefaults.standard.integer(forKey: answered)) }
    static var isOn: Bool { address != nil && consent.holds(for: terms) }
    static var isDue: Bool { address != nil && consent.isAskedAgain(for: terms) }

    static func keeper(in w: Workspace) -> ShareKeeper { ShareKeeper(ShareKeeper.file(in: w, id: BarControl.mainID), terms: terms) }

    static func answer(_ yes: Bool, in w: Workspace) {
        UserDefaults.standard.set(yes, forKey: on)
        UserDefaults.standard.set(terms, forKey: answered)
        let keeper = keeper(in: w)
        Task.detached(priority: .utility) { if yes { await sendIfDue(in: w) } else { keeper.forget() } }
    }

    // MARK: What happened

    static func note(freed: [CleanItem] = [], failed: [RemovalFailure] = [], in w: Workspace) {
        guard isOn, !freed.isEmpty || !failed.isEmpty else { return }
        let keeper = keeper(in: w)
        Task.detached(priority: .utility) { keeper.note(freed: freed, failed: failed, mayGo: { isOn }) }
    }
    /// For a program that quits right after.
    static func noteNow(freed: [CleanItem] = [], failed: [RemovalFailure] = [], in w: Workspace) {
        if isOn { keeper(in: w).note(freed: freed, failed: failed, mayGo: { isOn }) }
    }
    static func note(_ out: FinishedOutcome, in w: Workspace) {
        guard isOn else { return }
        var new: [ShareFact] = []
        if out.erased > 0 { new.append(ShareFact(.freed, "agents", sum: out.erased)) }
        if !out.failed.isEmpty { new.append(ShareFact(.failed, "agents", "other", count: out.failed.count)) }
        keeper(in: w).note(new, mayGo: { isOn })
    }

    // MARK: Sending

    static func gather(in w: Workspace, isWaitedFor: Bool, isTold: @escaping @Sendable (String) -> Bool = { _ in false }) async -> [ShareFact] {
        let access = w.trashOverride != nil || AppModel.hasFullAccess()
        let memory = access ? try? await OriginKeeper.shared.facts(in: w, file: OriginKeeper.file(in: w, id: BarControl.mainID), isWaitedFor: isWaitedFor) : nil
        let gather = ShareGather(w, version: await Updates.current, looks: LastLook.folder(in: w, id: BarControl.mainID), fullAccess: access)
        return await Task.detached(priority: isWaitedFor ? .userInitiated : .utility) { gather.facts(memory: memory, isTold: isTold) }.value
    }
    /// Once a day at most, from wherever Cubeam happens to be at work.
    @discardableResult static func sendIfDue(in w: Workspace) async -> ShareKeeper.End {
        guard isOn, let address else { return .nothing }
        return await keeper(in: w).send(to: address, mayGo: { isOn }) { isTold in await gather(in: w, isWaitedFor: false, isTold: isTold) }
    }
}

/// The question, or the data itself for whoever wants to see it in Settings.
struct ShareSheet: View {
    enum Page { case question, data }
    let page: Page, close: () -> Void
    @Environment(AppModel.self) private var app
    init(_ page: Page, close: @escaping () -> Void) { self.page = page; self.close = close }

    var body: some View {
        switch page {
        case .question: ShareQuestion { yes in Sharing.answer(yes, in: app.workspace); close() }
        case .data: ShareData(close: close)
        }
    }
}

/// What a yes needs to know, and no more: what goes, what does not, and that it cannot be taken back. All the rest stands on the page.
struct ShareQuestion: View {
    let answer: (Bool) -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(tr("Anonim maʼlumot yuboriş")).display(.medium).accessibilityAddTraits(.isHeader)
            Text(tr("Cubeamʼni yaxşilaş uçun kuniga bir marta ommaviy ilovalar va ularning papkalari, Mac holati va tozalaş natijasi haqida maʼlumot yuboriladi. Ismingiz, fayl va loyiha nomlari yuborilmaydi."))
                .font(.ui(.body)).lineSpacing(3).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
            HStack(spacing: 6) {
                Text(tr("Yuborilgani öçirilmaydi.")).foregroundStyle(.soft)
                PrivacyLink()
            }
            .font(.ui(.body)).padding(.top, 12)
            // No key answers this: a yes given by mistake cannot be taken back.
            SheetButtons {
                Button(tr("Rad etiş")) { answer(false) }.buttonStyle(QuietButtonStyle())
                Button(tr("Ruxsat beriş")) { answer(true) }.buttonStyle(GlazeButtonStyle())
            }
            .padding(.top, 26)
        }
        .padding(28)
        .frame(width: 480, alignment: .leading)
        .interactiveDismissDisabled()
    }
}

/// The facts sorted for reading. Nothing is said here that is not in them.
struct ShareTable: Equatable {
    struct App: Equatable, Identifiable {
        let id: String
        var version = "", folders: [ShareFact] = []
        var name: String { PublicApps.known.app(id)?.name ?? id }
        var size: Int64 { folders.reduce(0) { $0 + $1.sum } }
    }
    var mac: [ShareFact] = [], apps: [App] = [], others: [ShareFact] = [], found: [ShareFact] = [], happened: [ShareFact] = []
    /// `waiting`: what has not arrived yet. Of what a packet on its way says about the Mac, the newer figure is shown.
    init(_ facts: [ShareFact], waiting: [ShareFact] = []) {
        var apps: [String: App] = [:]
        let here = Set(facts.compactMap(\.once))
        for f in facts + waiting.filter({ $0.once.map(here.contains) != true }) {
            switch f.kind {
            case .app: apps[f.a, default: App(id: f.a)].version += ""
            case .version: apps[f.a, default: App(id: f.a)].version = f.b
            case .folder: apps[f.a, default: App(id: f.a)].folders.append(f)
            case .others: others.append(f)
            case .found: found.append(f)
            case .freed, .failed, .stuck:
                if let n = happened.firstIndex(where: { ($0.kind, $0.a, $0.b) == (f.kind, f.a, f.b) }) { happened[n].count += f.count; happened[n].sum += f.sum } else { happened.append(f) }
            default: mac.append(f)
            }
        }
        found.sort { $0.sum > $1.sum }
        self.apps = apps.values.map { var a = $0; a.folders.sort { ($1.sum, $0.b) < ($0.sum, $1.b) }; return a }.sorted { ($1.size, $0.id) < ($0.size, $1.id) }
    }
}

/// Exactly what goes, gathered at this moment.
struct ShareData: View {
    let close: () -> Void
    @Environment(AppModel.self) private var app
    @State private var table: ShareTable?
    var body: some View {
        ShareList(table: table, close: close).task {
            let w = app.workspace, facts = await Sharing.gather(in: w, isWaitedFor: true)
            table = ShareTable(facts, waiting: Sharing.keeper(in: w).waiting)
        }
    }
}

struct ShareList: View {
    let table: ShareTable?, close: () -> Void
    /// The apps whose folders are shown, and whether all apps are.
    @State var opened: Set<String> = []
    @State var showsAll = false
    @Environment(\.colorScheme) private var scheme
    private static let few = 6

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(tr("Yuboriladigan maʼlumot")).display(.medium).accessibilityAddTraits(.isHeader)
            Text(tr("Şu Macʼdan. Bundan boşqa heç narsa yuborilmaydi.")).font(.ui(.body)).foregroundStyle(.soft).padding(.top, 6)
            Group {
                if let table {
                    ScrollView { all(table) }.scrollBounceBehavior(.basedOnSize)
                } else {
                    HStack(spacing: 10) { ProgressView().controlSize(.small); Text(tr("Hisoblanmoqda")).font(.ui(.body)).foregroundStyle(.soft) }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(height: 460)
            .padding(.top, 18)
            SheetButtons { Button(tr("Yopiş"), action: close).buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction) }.padding(.top, 20)
        }
        .padding(28)
        .frame(width: 600, alignment: .leading)
    }

    private func all(_ t: ShareTable) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            card {
                heading(tr("Mac holati"))
                ForEach(t.mac, id: \.self) { f in if let (name, value) = Self.words(f) { pair(name, value) } }
            }
            card {
                heading(tr("Ilovalar"), "\(t.apps.count)")
                ForEach(showsAll ? t.apps : Array(t.apps.prefix(Self.few))) { row($0) }
                if !showsAll, t.apps.count > Self.few {
                    Button(tr("Yana \(t.apps.count - Self.few) ta ilova")) { showsAll = true }.font(.ui(.body)).buttonStyle(.words).padding(.leading, 54).frame(height: 38)
                }
            }
            card {
                heading(tr("Faqat soni yuboriladi"))
                ForEach(t.others, id: \.self) { f in pair(f.a == "apps" ? tr("Ommaviy röyxatda yöq ilovalar") : tr("Egasi yoki nomi noaniq papkalar"), tr("\(Int(f.sum)) ta")) }
            }
            if !t.found.isEmpty {
                card {
                    heading(tr("Cubeam topgan joy"))
                    ForEach(t.found, id: \.self) { pair(Self.list($0.a), Format.size($0.sum)) }
                }
            }
            let freed = t.happened.filter { $0.kind == .freed }, left = t.happened.filter { $0.kind != .freed }
            if t.happened.isEmpty {
                card {
                    heading(tr("Tozalaşdan keyin"))
                    pair(tr("Böşagan joy"), "—")
                    pair(tr("Öçmay qolgani va sababi"), "—")
                }
            }
            if !freed.isEmpty {
                card {
                    heading(tr("Böşagan joy"))
                    ForEach(freed, id: \.self) { pair(Self.list($0.a), Format.size($0.sum)) }
                }
            }
            if !left.isEmpty {
                card {
                    heading(tr("Öçmay qolgani va sababi"))
                    // An app that stayed is told by its name, and once more among those of its list.
                    ForEach(left, id: \.self) { f in pair(f.kind == .stuck ? PublicApps.known.app(f.a)?.name ?? f.a : Self.list(f.a), "\(Self.reason(f.b)), \(tr("\(f.count) ta"))\(f.kind == .stuck ? "" : ", \(Format.size(f.sum))")") }
                }
            }
        }
    }
    static func list(_ id: String) -> String { Section(rawValue: id)?.title ?? id }
    /// `RemovalFailure.code` in words, short enough for a line.
    static func reason(_ code: String) -> String {
        switch code {
        case "outside": tr("Ruxsat etilgan joydan taşqarida")
        case "protected": tr("Himoyalangan joy")
        case "missing": tr("Allaqaçon öçirilgan")
        case "notWorktree": tr("Bu loyiha nusxasi emas")
        case "changed": tr("Tekşiruvdan keyin özgargan")
        case "running": tr("Ilova oçiq")
        case "notClosed": tr("Ilova yopilmadi")
        case "permission": tr("macOS ruxsat bermadi")
        case "password": tr("Parol kiritilmadi")
        case "tool": tr("Tegişli dastur öçira olmadi")
        case "inUse": tr("Hozir işlatilmoqda")
        case "taken": tr("Örnida yangi fayl bor")
        case "locked": tr("Himoyalangan joydan olingan")
        default: tr("Boşqa sabab")
        }
    }
    static func words(_ f: ShareFact) -> (String, String)? {
        switch f.kind {
        case .model: (tr("Model"), f.a)
        case .chip: (tr("Çip"), f.a)
        case .memory: (tr("Xotira"), "\(f.a) GB")
        case .macos: ("macOS", f.a)
        case .disk: (tr("Diskda böş"), tr("\(Format.size(f.sum)), jami \(Format.size((Int64(f.a) ?? 0) * 1_000_000_000))"))
        case .cubeam: ("Cubeam", f.a)
        // The tenth it is full to is in the line above already, and the Mac itself is only counted.
        default: nil
        }
    }

    private func card(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 0, content: content)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
    private func heading(_ s: String, _ count: String = "") -> some View {
        HStack(spacing: 7) {
            Text(s).font(.ui(.note, .semibold)).foregroundStyle(Palette.mark(scheme)).accessibilityAddTraits(.isHeader)
            Text(count).font(.ui(.note, digits: true)).foregroundStyle(.soft)
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 4)
    }
    private func pair(_ name: String, _ value: String) -> some View {
        HStack { Text(name); Spacer(minLength: 12); Text(value).font(.ui(.body, digits: true)).foregroundStyle(.soft) }
            .font(.ui(.body)).lineLimit(1).padding(.horizontal, 16).frame(height: 27)
            .accessibilityElement(children: .combine)
    }
    private func row(_ a: ShareTable.App) -> some View {
        let isOpen = opened.contains(a.id)
        return VStack(alignment: .leading, spacing: 0) {
            Button { withAnimation(.easeOut(duration: 0.2)) { if isOpen { opened.remove(a.id) } else { opened.insert(a.id) } } } label: {
                HStack(spacing: 10) {
                    AppIcon(id: a.id)
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 6) { Text(a.name).font(.ui(.body, .medium)); Text(a.version).font(.ui(.note)).foregroundStyle(.soft) }
                        Text(tr("\(a.folders.count) ta papka")).font(.ui(.note)).foregroundStyle(.soft)
                    }
                    .lineLimit(1)
                    Spacer(minLength: 8)
                    Text(a.folders.isEmpty ? "" : Format.size(a.size)).font(.ui(.body, digits: true)).foregroundStyle(.soft)
                    Image(systemName: isOpen ? "chevron.down" : "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.faint).frame(width: 12).opacity(a.folders.isEmpty ? 0 : 1)
                }
                .frame(height: 46).contentShape(Rectangle())
            }
            .buttonStyle(.plain).disabled(a.folders.isEmpty)
            if isOpen {
                VStack(spacing: 0) {
                    ForEach(a.folders, id: \.b) { f in
                        HStack { Text(f.b).truncationMode(.middle); Spacer(minLength: 12); Text(Format.size(f.sum)).monospacedDigit() }
                            .font(.ui(.small)).foregroundStyle(.soft).lineLimit(1).frame(height: 22)
                    }
                }
                .padding(.leading, 38).padding(.trailing, 22).padding(.bottom, 8)
            }
        }
        .padding(.horizontal, 16)
    }
    private struct AppIcon: View {
        let id: String
        @State private var icon: NSImage?
        var body: some View {
            Group { if let icon { Image(nsImage: icon).resizable() } else { Image(systemName: "app.dashed").font(.system(size: 20)).foregroundStyle(.faint) } }
                .frame(width: 28, height: 28).accessibilityHidden(true)
                .onAppear { icon = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id).map { NSWorkspace.shared.icon(forFile: $0.path) } }
        }
    }
}
