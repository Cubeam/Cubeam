import CubeamCore
import SwiftUI

/// Everything that can be set, in one window (⌘,). A picture shows what a setting does and a blue square that it is on; the words are only names.
/// The longer explanation is under the pointer, and beside the same switches elsewhere in the app.
struct SettingsView: View {
    enum Room: String, CaseIterable { case general, bar, notices, worktrees, assistant }
    @Environment(AppModel.self) private var app
    @Environment(Watch.self) private var watch
    @Environment(\.colorScheme) private var scheme
    @State private var room = Room.first
    @State private var finished = FinishedChoice()

    var body: some View {
        TabView(selection: $room) {
            Tab(tr("Asosiy"), systemImage: "gearshape", value: Room.general) { page { General() } }
            Tab(tr("Menyu qatori"), systemImage: "menubar.rectangle", value: Room.bar) { page { MenuBar() } }
            Tab(tr("Ogohlantiriş"), systemImage: "bell", value: Room.notices) { page { Notices() } }
            if app.showsDeveloper { Tab("Worktree", systemImage: "arrow.triangle.branch", value: Room.worktrees) { page { Worktrees() } } }
            Tab(tr("Yordamçi"), systemImage: Section.assistant.symbol, value: Room.assistant) { page { Keys() } }
        }
        .environment(finished)
        .onAppear { finished.app = app; BarControl.readLogin() }
        // Back from System Settings, perhaps with the main window closed.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in app.lookAtAccess(); watch.refresh(); BarControl.readLogin() }
        .font(.ui(.body))
        .toggleStyle(.switch)
        .tint(Palette.mark(scheme))
        .containerBackground(Ground(light: 0.957, dark: 0.088), for: .window)
        .navigationTitle(tr("Sozlamalar"))
        // Everything is worded anew.
        .id(app.language)
        .environment(\.locale, app.language.locale)
    }

    #if DEBUG
    /// For pictures.
    static var generalPage: some View { VStack(spacing: 14) { General() }.padding(20).frame(width: 520).fixedSize(horizontal: false, vertical: true) }
    static var menuBarPage: some View { VStack(spacing: 14) { MenuBar() }.padding(20).frame(width: 520).fixedSize(horizontal: false, vertical: true) }
    static var worktreesPage: some View { VStack(spacing: 14) { Worktrees() }.padding(20).frame(width: 520).fixedSize(horizontal: false, vertical: true) }
    #endif

    private func page(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(spacing: 14, content: content)
            .padding(20)
            .frame(width: 520)
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension SettingsView.Room {
    fileprivate static var first: Self {
        #if DEBUG
        ProcessInfo.processInfo.environment["CUBEAM_SETTINGS"].flatMap(Self.init) ?? .general
        #else
        .general
        #endif
    }
}

// MARK: Parts

/// Blue while the setting is on.
struct SettingTile: View {
    let symbol: String
    var isOn = true
    var size: CGFloat = 30
    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.47, weight: .medium))
            .foregroundStyle(isOn ? AnyShapeStyle(.white) : AnyShapeStyle(.soft))
            .frame(width: size, height: size)
            .background(isOn ? AnyShapeStyle(Palette.glaze.gradient) : AnyShapeStyle(.primary.opacity(0.08)), in: RoundedRectangle(cornerRadius: size * 0.27, style: .continuous))
            .animation(.easeOut(duration: 0.2), value: isOn)
            .accessibilityHidden(true)
    }
}

private struct Card<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 0) {
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    if row.id != rows.first?.id { Divider().padding(.leading, 56) }
                    row
                }
            }
        }
        .modifier(Panel())
    }
}

private struct Row<End: View>: View {
    let symbol: String, title: String
    var isOn = true
    /// The whole explanation, for whoever waits over the row.
    var help = ""
    /// A second line, only where the name alone would leave a doubt.
    var note = ""
    /// How much brighter its tile is than usual, up to 1.
    var glow = 0.0
    /// The switch at its end has the same name: read twice, it would be two stops for one thing.
    var isNamed = false
    @ViewBuilder let end: End
    var body: some View {
        HStack(spacing: 12) {
            SettingTile(symbol: symbol, isOn: isOn)
                .brightness(glow * 0.3)
                .animation(.easeOut(duration: 0.15), value: glow)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.ui(.body, .medium)).lineLimit(1).accessibilityHidden(true, isEnabled: isNamed)
                if !note.isEmpty { Text(note).font(.ui(.note)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: note.isEmpty ? 8 : 0)
            end
        }
        .padding(.horizontal, 14).padding(.vertical, note.isEmpty ? 0 : 10)
        .frame(minHeight: 54)
        .contentShape(Rectangle())
        .help(help)
    }
}

private struct SwitchRow: View {
    let symbol: String, title: String
    @Binding var isOn: Bool
    var help = ""
    var body: some View {
        Row(symbol: symbol, title: title, isOn: isOn, help: help, isNamed: true) { Toggle(title, isOn: $isOn).labelsHidden() }
    }
}

private struct Given: View {
    let text: String
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.mark(scheme)).accessibilityHidden(true)
            Text(text)
        }
        .font(.ui(.body, .medium))
    }
}

/// The desktop that a picture of a setting stands on.
private struct Scene<Content: View>: View {
    var height: CGFloat = 132
    @ViewBuilder let content: Content
    var body: some View {
        ZStack(alignment: .top) {
            LinearGradient(colors: [Color(.sRGB, red: 0.36, green: 0.54, blue: 0.84), Color(.sRGB, red: 0.68, green: 0.80, blue: 0.95)], startPoint: .topLeading, endPoint: .bottomTrailing)
            content
        }
        .frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        // Always the same daylight, whatever the look of the app.
        .environment(\.colorScheme, .light)
        .accessibilityHidden(true)
    }
}

// MARK: The five pages

private struct General: View {
    @Environment(AppModel.self) private var app
    @Environment(Updates.self) private var updates
    @Environment(\.openWindow) private var openWindow
    @Environment(\.colorScheme) private var scheme
    @AppStorage(DiaryWork.off) private var isOff = false
    @State private var music = Music.shared
    @AppStorage(Sharing.on) private var sharesOn = false
    @AppStorage(Sharing.answered) private var sharesTerms = 0
    /// Off as well when the terms have changed since the yes: nothing is sent then.
    private var shares: Bool { ShareConsent(isOn: sharesOn, answered: sharesTerms).holds(for: Sharing.terms) }
    @State private var sharing: ShareSheet.Page?
    @State private var showsJournal = false
    var body: some View {
        Card {
            LookPicker(chosen: app.look) { app.wear($0) }.padding(12)
            Row(symbol: "globe", title: tr("Til")) { Capsules(items: Language.allCases, chosen: app.language, title: \.name) { app.speak($0) } }
            VStack(spacing: 0) {
                Row(symbol: music.isOn ? "speaker.wave.2" : "speaker.slash", title: tr("Tozalaş musiqasi"), isOn: music.isOn, isNamed: true) {
                    Slider(value: $music.level, in: 0.2...1).controlSize(.small).frame(width: 130).disabled(!music.isOn && !music.isListening).accessibilityLabel(tr("Musiqa balandligi"))
                    Toggle(tr("Tozalaş musiqasi"), isOn: $music.isOn).labelsHidden()
                }
                Button { music.listen() } label: { Label(music.isListening ? tr("Töxtatiş") : tr("Musiqani eşitiş"), systemImage: music.isListening ? "stop.fill" : "play.fill") }
                    .disabled(app.working > 0)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 56).padding(.bottom, 14)
            }
        }
        Card {
            VStack(spacing: 0) {
                SwitchRow(symbol: "chevron.left.forwardslash.chevron.right", title: tr("Dasturçilar uçun bölimlar"), isOn: Binding(get: { app.showsDeveloper }, set: { app.showDeveloper($0) }))
                HStack(spacing: 8) {
                    ForEach([Section.agents, .developer, .freezer], id: \.self) { s in
                        Label(s.title, systemImage: s.symbol).font(.ui(.note, .medium)).lineLimit(1).fixedSize()
                            .padding(.horizontal, 10).frame(height: 26)
                            .background(.primary.opacity(0.055), in: Capsule())
                    }
                    Spacer(minLength: 0)
                }
                .padding(.leading, 56).padding(.bottom, 14)
                .opacity(app.showsDeveloper ? 1 : 0.4)
            }
            Row(symbol: Section.history.symbol, title: tr("Disk tarixi"), isOn: !isOff,
                help: tr("Disk hajmi kuniga bir marta ölçanadi. Maʼlumot faqat şu Macʼda saqlanadi"), isNamed: true) {
                HStack(alignment: .bottom, spacing: 3) {
                    ForEach([8, 5, 12, 7, 16, 10, 22], id: \.self) { Capsule().fill(isOff ? AnyShapeStyle(.primary.opacity(0.15)) : AnyShapeStyle(Palette.mark(scheme).opacity(0.75))).frame(width: 5, height: $0) }
                }
                .padding(.trailing, 10)
                .accessibilityHidden(true)
                Toggle(tr("Disk tarixi"), isOn: Binding(get: { !isOff }, set: { isOff = !$0 })).labelsHidden()
            }
            Row(symbol: "list.bullet.rectangle", title: tr("Işlar jurnali"), help: tr("Bajarilgan işlar va xatolar. 90 kun şu Macʼda saqlanadi.")) { Button(tr("Körsatiş…")) { showsJournal = true }.accessibilityLabel(tr("Işlar jurnali") + ", " + tr("Körsatiş…")) }
                .sheet(isPresented: $showsJournal) { JournalSheet { showsJournal = false }.font(.ui(.body)).presentationBackground(.dialog) }
        }
        Card {
            // Where macOS does not say, there is nothing to show.
            if app.fullAccess || app.asksForAccess {
                Row(symbol: "key", title: tr("Töliq disk ruxsati"), isOn: app.fullAccess, help: tr("Tozalaş samarali bölişi uçun diskka töliq ruxsat kerak")) {
                    if app.fullAccess { Given(text: tr("Berilgan")) } else { Button(tr("Ruxsat beriş")) { AccessNote.openSettings() } }
                }
            }
            if Sharing.address != nil {
                VStack(spacing: 0) {
                    Row(symbol: "chart.bar", title: tr("Anonim maʼlumot yuboriş"), isOn: shares, help: tr("Öçirilsa, yangi maʼlumot yuborilmaydi. Avval yuborilgani saqlanib qoladi")) {
                        Button(tr("Körsatiş…")) { sharing = .data }.accessibilityLabel(tr("Anonim maʼlumot yuboriş") + ", " + tr("Körsatiş…"))
                        // Whoever turns it on reads first what it means.
                        Toggle(tr("Anonim maʼlumot yuboriş"), isOn: Binding(get: { shares }, set: { on in if on { sharing = .question } else { Sharing.answer(false, in: app.workspace) } })).labelsHidden()
                    }
                    PrivacyLink().font(.ui(.note)).frame(maxWidth: .infinity, alignment: .leading).padding(.leading, 56).padding(.bottom, 14)
                }
                .sheet(isPresented: Binding(get: { sharing != nil }, set: { if !$0 { sharing = nil } })) {
                    if let page = sharing { ShareSheet(page) { sharing = nil }.font(.ui(.body)).presentationBackground(.dialog) }
                }
            }
            VersionRow()
            RemovalRow()
        }
    }
}

private struct RemovalRow: View {
    @Environment(AppModel.self) private var app
    @Environment(Updates.self) private var updates
    @Environment(Watch.self) private var watch
    @State private var traces: OwnTraces?
    @State private var isLooking = false
    @State private var isGoing = false
    /// What the removal that has begun waits for.
    @State private var step: SelfRemoval.Wait?
    @State private var problem: String?
    private var wait: SelfRemoval.Wait? { isGoing ? step : SelfRemoval.wait(app) }
    var body: some View {
        Row(symbol: "trash", title: tr("Cubeamʼni Macʼdan öçiriş"), isOn: false, note: isGoing ? "" : wait?.words ?? "") {
            Button(tr("Öçiriş…"), action: look).accessibilityLabel(tr("Cubeamʼni Macʼdan öçiriş")).disabled(!SelfRemoval.isPossible || isLooking || app.working > 0 || updates.stage.isHolding)
        }
        .sheet(isPresented: Binding(get: { traces != nil }, set: { if !$0 { traces = nil } })) {
            if let traces {
                SelfRemovalSheet(traces: traces, isGoing: isGoing, wait: wait, problem: problem, remove: remove) { self.traces = nil }.font(.ui(.body)).presentationBackground(.dialog)
            }
        }
        // A clean-up that went on beside the open sheet has changed what goes and what stays.
        .onChange(of: app.working == 0) {
            guard app.working == 0, traces != nil, !isGoing else { return }
            Task { let now = await SelfRemoval.look(app); if traces != nil { traces = now } }
        }
    }
    private func look() {
        isLooking = true
        problem = nil
        Task { traces = await SelfRemoval.look(app); isLooking = false }
    }
    private func remove() {
        guard app.working == 0 else { return }
        isGoing = true
        step = nil
        problem = nil
        Task {
            do { try await SelfRemoval.begin(app, watch) { step = $0 } } catch { problem = SafetyError.words(error) }
            isGoing = false
        }
    }
}

private struct VersionRow: View {
    @Environment(AppModel.self) private var app
    @Environment(Updates.self) private var updates
    @Environment(\.openWindow) private var openWindow
    @Environment(\.dismiss) private var dismiss
    @State private var presses = QuickPresses()
    @State private var count = 0
    var body: some View {
        Row(symbol: "arrow.down.circle", title: "Cubeam \(Updates.current)", glow: Double(count) / Double(DawnCall.presses)) {
            Button(tr("Yangilanişni tekşiriş")) {
                openWindow(id: "main")
                updates.check()
            }
            .disabled(!updates.canCheck || app.working > 0 || updates.stage.isHolding)
        }
        .onTapGesture(perform: press)
        .task(id: count) {
            guard count > 0 else { return }
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            count = 0
            DawnCall.shared.forget()
        }
    }
    private func press() {
        guard app.isCalm else {
            presses.forget()
            return count = 0
        }
        count = presses.press(at: ProcessInfo.processInfo.systemUptime)
        if count == DawnCall.early {
            DawnCall.shared.prepare(app.language)
            Music.shared.dawnIsNear(true)
        }
        guard count >= DawnCall.presses else { return }
        presses.forget()
        count = 0
        DawnCall.shared.ask(app.language)
        dismiss()
        openWindow(id: "main")
        if app.current != .home { app.goHome() }
    }
}

private struct MenuBar: View {
    @Environment(AppModel.self) private var app
    // Not `@AppStorage`: the panel is another program, and what it writes there goes unnoticed.
    @State private var isWanted = BarStore().wanted
    @State private var startsAtLogin = BarStore().startsAtLogin
    @State private var beside = BarStore().beside
    @State private var offersLeft = LeftStore().isOn
    @State private var isRefused = false
    private func look() {
        let store = BarStore()
        (isWanted, startsAtLogin, beside) = (store.wanted, store.startsAtLogin, store.beside)
        offersLeft = LeftStore().isOn
    }

    var body: some View {
        Scene { desk }
        Card {
            SwitchRow(symbol: "menubar.rectangle", title: tr("Menyu qatorida körsatiş"), isOn: Binding(get: { isWanted }, set: { BarControl.set($0); look() }))
            if isWanted {
                BesidePicker(chosen: beside, free: app.disk?.free) { BarStore().beside = $0; look(); BarControl.tellChanged() }.padding(14)
                SwitchRow(symbol: "power", title: tr("Mac yonganda işga tuşiriş"), isOn: Binding(get: { startsAtLogin }, set: { on in
                    startsAtLogin = on
                    Task { isRefused = await !BarControl.setLoginHere(on); look() }
                }))
                if isRefused { Text(tr("macOS ruxsat bermadi. Tizim sozlamalarida Kiriş obyektlari bölimidan yoqiş kerak")).font(.ui(.note)).foregroundStyle(Warn()).padding(14) }
                SwitchRow(symbol: "trash", title: tr("Öçirilgan ilova qoldiğini taklif qiliş"), isOn: Binding(get: { offersLeft }, set: { LeftStore().isOn = $0; look(); BarControl.tellChanged() }),
                          help: tr("Ilova Savatga taşlanganda undan qolgan fayllarni ham Savatga köçiriş taklif qilinadi"))
            }
        }
        .animation(.snappy(duration: 0.25), value: isWanted)
        .onAppear(perform: look)
        .onReceive(DistributedNotificationCenter.default().publisher(for: BarControl.changed).receive(on: DispatchQueue.main)) { _ in look() }
    }

    /// The right end of the menu bar, with the icon as it will look there and the panel it opens.
    private var desk: some View {
        VStack(alignment: .trailing, spacing: 7) {
            HStack(spacing: 12) {
                Spacer()
                if isWanted {
                    BesidePicker.sample(beside, free: app.disk?.free)
                        .padding(.horizontal, 8).frame(height: 22)
                        .background(.white.opacity(0.32), in: Capsule())
                        .transition(.scale(scale: 0.6).combined(with: .opacity))
                }
                Image(systemName: "wifi")
                Image(systemName: "battery.75percent")
                Text(verbatim: "14:20").monospacedDigit()
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(height: 30)
            .background(.black.opacity(0.22))
            if isWanted {
                // The panel in small: the sentence, the cube, the button.
                VStack(spacing: 7) {
                    Capsule().fill(CubeInk.strong.opacity(0.75)).frame(width: 58, height: 5)
                    Image(nsImage: BarGlyph.image(isApart: true)).resizable().frame(width: 40, height: 40).foregroundStyle(Color(hex: 0x1c4fd6))
                    Capsule().fill(Color(hex: 0x1c4fd6)).frame(width: 44, height: 11)
                }
                .frame(width: 104, height: 92)
                .background(LinearGradient(colors: [Color(hex: 0xdfe8fb), Color(hex: 0xa9bfec)], startPoint: .top, endPoint: .bottom), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .environment(\.colorScheme, .light)
                .padding(.trailing, 92)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(.snappy(duration: 0.3), value: isWanted)
        .animation(.snappy(duration: 0.3), value: beside)
    }
}

/// What stands beside the icon, chosen from pictures of it.
struct BesidePicker: View {
    let chosen: BarModel.Beside
    var free: Int64?
    /// Two by two there, and within reach of its arrow keys.
    var isInPanel = false
    let choose: @MainActor (BarModel.Beside) -> Void

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: isInPanel ? 2 : 4), spacing: 8) {
            ForEach(BarModel.Beside.allCases, id: \.self) { b in One(beside: b, free: free, isOn: b == chosen, isInPanel: isInPanel) { choose(b) } }
        }
    }

    /// As in the menu bar. Only the free space is known here, the other two are examples.
    static func sample(_ b: BarModel.Beside, free: Int64?) -> some View {
        HStack(spacing: 4) {
            Image(nsImage: BarGlyph.image())
            switch b {
            case .space: Text(Format.size(free ?? 55_000_000_000))
            case .load: Text(BarText.percent(0.12))
            case .heat: Text(BarText.degrees(48))
            case .none: EmptyView()
            }
        }
        .font(.system(size: 13, weight: .medium).monospacedDigit())
        .lineLimit(1).fixedSize()
    }

    private struct One: View {
        let beside: BarModel.Beside, free: Int64?, isOn: Bool, isInPanel: Bool
        let action: @MainActor () -> Void
        @Environment(\.colorScheme) private var scheme
        @State private var hovering = false
        var body: some View {
            Button(action: action) {
                VStack(spacing: 5) {
                    BesidePicker.sample(beside, free: free).frame(height: 20)
                    Text(BarText.short(beside)).font(.ui(.small, isOn ? .semibold : .regular)).foregroundStyle(isOn ? AnyShapeStyle(.primary) : AnyShapeStyle(.soft)).lineLimit(1)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 62)
                .background(isInPanel ? AnyShapeStyle(isOn || hovering ? BarInk.lit : BarInk.cell) : isOn ? AnyShapeStyle(Palette.mark(scheme).opacity(0.10)) : AnyShapeStyle(.primary.opacity(hovering ? 0.07 : 0.04)), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                .overlay { if isOn { RoundedRectangle(cornerRadius: 11, style: .continuous).strokeBorder(Palette.mark(scheme), lineWidth: 2) } }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .modifier(Reachable(id: isInPanel ? "beside-" + beside.rawValue : nil, action: action))
            .onHover { hovering = $0 }
            .accessibilityElement()
            .accessibilityLabel(BarText.title(beside))
            .accessibilityAddTraits(isOn ? [.isButton, .isSelected] : .isButton)
        }
    }
}

private struct Reachable: ViewModifier {
    let id: String?
    let action: @MainActor () -> Void
    func body(content: Content) -> some View {
        // The arrow keys' mark goes around the picture: on its edge it would look like the chosen one.
        if let id { content.place(id, corner: 14, run: action) } else { content }
    }
}

private struct Notices: View {
    @Environment(AppModel.self) private var app
    @Environment(Watch.self) private var watch

    var body: some View {
        // Both notices as they will look; one that is off is only a shadow of itself.
        Scene(height: app.showsDeveloper ? 164 : 100) {
            VStack(spacing: 8) {
                banner(.filling, isOn: watch.warns)
                if app.showsDeveloper { banner(.piles, isOn: watch.isOn) }
            }
            .frame(maxHeight: .infinity)
        }
        Card {
            SwitchRow(symbol: "internaldrive", title: tr("Disk tölişi haqida xabar"), isOn: Binding(get: { watch.warns }, set: { watch.set($0, .filling) }),
                      help: tr("Disk tölişiga ikki hafta qolganda yuboriladi"))
            if app.showsDeveloper {
                SwitchRow(symbol: Section.agents.symbol, title: tr("Keraksiz loyiha nusxalari haqida xabar"), isOn: Binding(get: { watch.isOn }, set: { watch.set($0) }),
                          help: tr("Diskda böş joy kamayganda yuboriladi"))
            }
            if let trouble = watch.trouble {
                HStack(spacing: 12) {
                    Text(trouble).font(.ui(.note)).foregroundStyle(Warn()).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    if watch.problem != .place { Button(tr("Sozlamani oçiş")) { watch.openSettings() } }
                }
                .padding(14)
            }
        }
    }

    private func banner(_ topic: Watch.Topic, isOn: Bool) -> some View {
        HStack(spacing: 10) {
            Image(nsImage: BarGlyph.image()).resizable().frame(width: 22, height: 22).foregroundStyle(.white)
                .frame(width: 34, height: 34).background(Palette.glaze.gradient, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: "Cubeam").font(.ui(.small)).foregroundStyle(.black.opacity(0.6))
                Text(Watch.example(topic)).font(.ui(.note, .semibold)).foregroundStyle(.black).minimumScaleFactor(0.85)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            Image(systemName: isOn ? "bell.fill" : "bell.slash").font(.system(size: 13, weight: .medium)).foregroundStyle(isOn ? Palette.glaze : .black.opacity(0.6))
                .contentTransition(.symbolEffect(.replace))
        }
        .padding(.horizontal, 12)
        .frame(width: 380, height: 56)
        .background(.white.opacity(isOn ? 0.92 : 0.6), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .shadow(color: .black.opacity(isOn ? 0.14 : 0), radius: 8, y: 3)
        .opacity(isOn ? 1 : 0.62)
        .scaleEffect(isOn ? 1 : 0.97)
        .animation(.snappy(duration: 0.3), value: isOn)
    }
}

/// Worktrees whose work is on GitHub. Three modes that do not depend on each other, and one switch over them all.
private struct Worktrees: View {
    @Environment(AppModel.self) private var app
    @Environment(FinishedChoice.self) private var finished
    @Environment(\.colorScheme) private var scheme
    @State private var isBarOn = BarStore().wanted
    @State private var startsAtLogin = BarStore().startsAtLogin
    @State private var explains = false
    @State private var showsGone = false
    /// Without the menu bar there is nobody to ask, and one that is not opened at login is gone after a restart.
    private var needsBar: Bool { !isBarOn || finished.isOn && !startsAtLogin }
    /// Where GitHub says nothing, neither a question nor a merge can come.
    private var silent: String? {
        let all = finished.silent, some = all.prefix(3).joined(separator: ", ")
        return all.isEmpty ? nil : tr("GitHub javob bermadi: \(all.count > 3 ? tr("\(some) va yana \(all.count - 3) ta") : some). Ular haqida faqat joy kam qolganda xabar beriladi")
    }
    private func look() { let store = BarStore(); (isBarOn, startsAtLogin) = (store.wanted, store.startsAtLogin) }

    var body: some View {
        @Bindable var finished = finished
        let knows = finished.link == .ready
        Card {
            Row(symbol: "arrow.triangle.branch", title: tr("Tugagan worktreeʼlarni öçiriş"), isOn: finished.isOn, note: tr("Claude Code, Codex va Cursor oçganlari, işi GitHubʼga yetib borgan bölsa")) {
                if finished.isLooking { ProgressView().controlSize(.small) }
                Toggle(tr("Tugagan worktreeʼlarni öçiriş"), isOn: $finished.isOn).labelsHidden()
            }
            mode($finished.tellsRoom, tr("Joy kam qolganda xabar beriş"), tr("Böş joy çegaradan kamaysa, öçiriş mumkin bölganlar körsatiladi")) {
                HStack(spacing: 12) {
                    Text(verbatim: "5").font(.ui(.note)).foregroundStyle(.soft).accessibilityHidden(true)
                    Slider(value: Binding(get: { Double(finished.limit) }, set: { finished.limit = Int($0.rounded()) }), in: 5...50).controlSize(.small).accessibilityLabel(tr("Çegara")).accessibilityValue(Format.size(finished.limitBytes))
                    Text(verbatim: "50").font(.ui(.note)).foregroundStyle(.soft).accessibilityHidden(true)
                    Text(Format.size(finished.limitBytes)).font(.ui(.strong, .semibold, digits: true)).frame(minWidth: 52, alignment: .trailing)
                }
                .disabled(!finished.tellsRoom)
                .padding(.top, 9)
                if let free = app.disk?.free {
                    Text(tr("Hozir \(Format.size(free)) böş. Finder köproq körsatadi: u tozalanadigan joyni ham qöşadi.")).font(.ui(.small)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 5)
                }
            }
            mode($finished.asks, tr("PR yuborilganda söraş"), tr("Hamma commit GitHubʼda bölişi bilan bitta savol çiqadi"), isPossible: knows) {}
            mode($finished.goesWhenMerged, tr("Merge bölganini söramasdan öçiriş"), tr("Bir soat davomida tegilmagan bölsa, xabarsiz öçiriladi"), isPossible: knows) {}
        }
        Card {
            Row(symbol: "key", title: "GitHub", isOn: knows, note: knows ? silent ?? tr("PR va mergeʼni gh dasturi orqali biladi") : finished.link == .missing ? tr("gh topilmadi. Usiz faqat joy kam qolganda xabar beriladi") : tr("gh hisobga kirmagan. Usiz faqat joy kam qolganda xabar beriladi")) {
                if knows { Given(text: tr("Ulangan")) } else {
                    Button(tr("Qanday ulanadi?")) { explains = true }
                        .popover(isPresented: $explains, arrowEdge: .bottom) { ConnectingGitHub(link: finished.link) }
                }
            }
            if needsBar {
                Row(symbol: "menubar.rectangle", title: tr("Menyu qatori"), isOn: false, note: tr("Savollar şu yerdan çiqadi. Mac bilan birga oçiladi")) {
                    Button(tr("Yoqiş")) {
                        if !isBarOn { BarControl.set(true) }
                        Task { _ = await BarControl.setLoginHere(true); look() }
                    }
                }
            }
            if !finished.always.isEmpty {
                HStack(spacing: 12) {
                    SettingTile(symbol: "folder")
                    VStack(alignment: .leading, spacing: 6) {
                        Text(tr("Söramay öçiriladigan loyihalar")).font(.ui(.body, .medium))
                        Wrapping(spacing: 6) { ForEach(finished.always, id: \.self) { p in chip(p) } }
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14).padding(.vertical, 12)
                // They only count while the question is asked at all.
                .opacity(finished.isOn && finished.asks && knows ? 1 : 0.4)
            }
            Row(symbol: "clock.arrow.circlepath", title: tr("Öçirilganlar"), isOn: !finished.gone.isEmpty, note: finished.gone.isEmpty ? tr("Hali heç narsa öçmagan") : tr("\(finished.gone.count) ta, 30 kun içida qaytarsa böladi")) {
                if !finished.gone.isEmpty { Button(tr("Körsatiş…")) { showsGone = true }.accessibilityLabel(tr("Öçirilganlar") + ", " + tr("Körsatiş…")) }
            }
        }
        .animation(.snappy(duration: 0.25), value: finished.always)
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Image(systemName: "lock").font(.system(size: 12, weight: .medium)).accessibilityHidden(true)
            Text(tr("Butunlay öçadi, Savatga tuşmaydi. .env kabi fayllar 30 kun şu Macʼda saqlanadi.")).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .font(.ui(.note)).foregroundStyle(.soft).padding(.horizontal, 4)
        .onAppear { look(); finished.read() }
        // The person may come back from the Terminal with GitHub connected.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in finished.read() }
        .onReceive(DistributedNotificationCenter.default().publisher(for: BarControl.changed).receive(on: DispatchQueue.main)) { _ in look(); finished.read() }
        .sheet(isPresented: $showsGone) { GoneSheet().environment(finished).presentationBackground(.dialog) }
        .sheet(isPresented: Binding(get: { finished.pile != nil }, set: { if !$0 { finished.leavePile() } })) { PileSheet().environment(finished).presentationBackground(.dialog) }
    }

    private func mode(_ isOn: Binding<Bool>, _ title: String, _ note: String, isPossible: Bool = true, @ViewBuilder more: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 17) {
            Button { isOn.wrappedValue.toggle() } label: { SquareTick(isOn: isOn.wrappedValue) }.buttonStyle(.plain)
                .tickBox(title, isOn: isOn.wrappedValue) { isOn.wrappedValue.toggle() }.accessibilityHint(note)
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.ui(.body, .medium))
                    Text(note).font(.ui(.note)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { isOn.wrappedValue.toggle() }
                .accessibilityHidden(true)
                more()
            }
        }
        .padding(EdgeInsets(top: 13, leading: 19, bottom: 13, trailing: 14))
        .opacity(finished.isOn && isPossible ? 1 : 0.42)
        .disabled(!finished.isOn || !isPossible)
    }

    private func chip(_ path: String) -> some View {
        let name = (path as NSString).lastPathComponent
        return HStack(spacing: 7) {
            Text(name).font(.ui(.note, .medium)).lineLimit(1)
            Button { finished.always.removeAll { $0 == path } } label: { Image(systemName: "xmark").font(.system(size: 9, weight: .semibold)).foregroundStyle(.soft).contentShape(Rectangle().inset(by: -6)) }
                .buttonStyle(.plain).help(tr("Bu loyihada yana söralsin")).accessibilityLabel(tr("\(name): yana söralsin"))
        }
        .padding(.horizontal, 10).frame(height: 26)
        .background(.primary.opacity(0.055), in: Capsule())
        .help(path)
    }
}

private struct Keys: View {
    @Environment(AppModel.self) private var app
    @Environment(\.openWindow) private var openWindow
    @State private var parting: AIProvider?
    var body: some View {
        // A question in plain words, and what comes back: things to clean, each with its size.
        Scene(height: 148) {
            VStack(spacing: 8) {
                Text(tr("Disk nega töldi?")).font(.ui(.note, .medium)).foregroundStyle(.white)
                    .padding(.horizontal, 14).frame(height: 32)
                    .background(Palette.glaze, in: UnevenRoundedRectangle(topLeadingRadius: 16, bottomLeadingRadius: 16, bottomTrailingRadius: 5, topTrailingRadius: 16, style: .continuous))
                    .frame(maxWidth: .infinity, alignment: .trailing)
                VStack(spacing: 7) {
                    answer(.large, 1)
                    answer(.copies, 0.62)
                    answer(.apps, 0.34)
                }
                .padding(12)
                .frame(width: 230)
                .background(.white.opacity(0.92), in: UnevenRoundedRectangle(topLeadingRadius: 16, bottomLeadingRadius: 5, bottomTrailingRadius: 16, topTrailingRadius: 16, style: .continuous))
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(width: 360)
            .frame(maxHeight: .infinity)
        }
        Card {
            ForEach(AIProvider.offered + app.assistant.resting) { p in
                let isOn = app.assistant.connected.contains(p), rests = app.assistant.resting.contains(p)
                Row(symbol: isOn ? "key.fill" : "key", title: p.name, isOn: isOn, help: rests ? tr("Kalit Macʼda qoladi, savollar yuborilmaydi") : tr("Murakkab savollar uçun \(p.name) kaliti kerak"), note: isOn ? "" : rests ? tr("Vaqtinça işlatilmaydi") : ProviderRow.short(p)) {
                    if isOn || rests {
                        if isOn { Given(text: tr("Ulangan")) }
                        Button { parting = p } label: { Image(systemName: "trash") }.help(tr("Kalitni öçiriş…")).accessibilityLabel("\(p.name), \(tr("Kalitni öçiriş…"))").accessibilityHint(Text(verbatim: ""))
                    } else {
                        // Whoever has no key yet cannot connect anything.
                        Button { NSWorkspace.shared.open(p.keysPage) } label: {
                            HStack(spacing: 4) { Text(tr("Kalit oliş")); Image(systemName: "arrow.up.right").font(.system(size: 9, weight: .bold)) }
                        }
                        .buttonStyle(.words).font(.ui(.body)).help(ProviderRow.terms(p)).accessibilityLabel("\(p.name), \(tr("Kalit oliş"))").accessibilityHint(ProviderRow.terms(p))
                        Button(tr("Ulaş")) {
                            app.current = .assistant
                            app.assistant.addKey()
                            openWindow(id: "main")
                        }
                        .accessibilityLabel("\(p.name), \(tr("Ulaş"))")
                    }
                }
            }
        }
        .modifier(PartingKey(provider: $parting))
        Grid(alignment: .leading, horizontalSpacing: 7, verticalSpacing: 5) {
            GridRow { Image(systemName: "creditcard").accessibilityHidden(true).gridColumnAlignment(.center); Text(tr("Kalit uçun haq provayderning özida tölanadi")) }
            GridRow { Image(systemName: "lock").accessibilityHidden(true); Text(tr("Kalitlar faqat şu Macʼda saqlanadi")) }
        }
        .font(.ui(.note)).foregroundStyle(.soft)
    }

    private func answer(_ section: Section, _ share: CGFloat) -> some View {
        HStack(spacing: 8) {
            Image(systemName: section.symbol).font(.system(size: 12, weight: .medium)).frame(width: 18)
            Capsule().fill(Palette.glaze.opacity(0.75)).frame(width: 150 * share, height: 6)
            Spacer(minLength: 0)
            Image(systemName: "checkmark").font(.system(size: 9, weight: .bold))
        }
        .foregroundStyle(Palette.glaze)
        .frame(height: 14)
    }
}

/// The way in from the main window, for whoever does not know ⌘, or the menu.
struct SettingsButton: View {
    @State private var hovering = false
    var body: some View {
        SettingsLink {
            Image(systemName: "gearshape")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(hovering ? AnyShapeStyle(.primary) : AnyShapeStyle(.soft))
                .frame(width: 26, height: 22)
                .background(.primary.opacity(hovering ? 0.09 : 0.05), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help(tr("Sozlamalar"))
        .accessibilityLabel(tr("Sozlamalar")).accessibilityHint(Text(verbatim: ""))
    }
}
