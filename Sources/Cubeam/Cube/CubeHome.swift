import CubeamCore
import SwiftUI

/// The words of "Umumiy": the cube is the menu, the figure above it says what can go, and one button below does the next thing.
struct CubeHome: View {
    let touch: CubeTouch
    let at: CubeLayout
    @Environment(AppModel.self) private var app
    @Environment(Updates.self) private var updates
    @FocusState private var hasKeys: Bool
    /// The sheet with what the button will take. `isAsking` when the button itself has brought it up.
    @State private var plan: (isAsking: Bool, rows: [PlanSheet.Row])?
    @State private var showsFailures = false
    @AppStorage(AccessNote.hidden) private var noteIsHidden = false

    var body: some View {
        let facts = app.cube, stage = app.cubeStage, spots = CubeBody.labels(facts, in: CubeCamera(size: at.size))
        ZStack {
            names(facts, spots, touch.piece)
                .modifier(AfterIntro(turn: 1))
                .opacity(touch.isAway ? 0 : 1)
                .allowsHitTesting(!touch.isAway)
                .animation(.easeOut(duration: 0.25), value: touch.isAway)
            InTurn(1) {
                CubeTitle(stage: stage, lit: touch.piece, showFailures: { showsFailures = true })
                    .frame(width: min(620, at.size.width - 360))
                    .position(x: at.middle, y: at.title)
                    .modifier(AfterIntro(turn: 2))
            }
            // Before the names, which stand around the cube.
            .accessibilitySortPriority(1)
            Group {
                InTurn(2) { CubeFoot(stage: stage, at: at, isBesideNotes: updates.isWaiting || asksForAccess || app.tellsOfBar, look: { plan = (false, app.planned()) }, clean: clean) }
                corners
            }
            .environment(\.isByTheCube, true)
            .modifier(AfterIntro(turn: 3))
        }
        .animation(.easeInOut(duration: 0.3), value: stage)
        .opacity(touch.isAlone ? 0 : 1)
        .allowsHitTesting(!touch.isAlone)
        .accessibilityHidden(true, isEnabled: touch.isAlone)
        .animation(.easeOut(duration: 0.3), value: touch.isAlone)
        .showsFocus()
        .focusable()
        .focusEffectDisabled()
        .focused($hasKeys)
        .onKeyPress(keys: [.downArrow, .rightArrow], phases: [.down, .repeat]) { _ in walk(1) }
        .onKeyPress(keys: [.upArrow, .leftArrow], phases: [.down, .repeat]) { _ in walk(-1) }
        .onKeyPress(keys: [.space, .return], phases: .down) { _ in
            guard case .piece(let p) = touch.key else { return .ignored }
            app.open(p)
            return .handled
        }
        .onKeyPress(.escape) {
            guard touch.key != nil else { return .ignored }
            touch.key = nil
            return .handled
        }
        .onAppear { hasKeys = true }
        .onChange(of: stage) { updates.arrived = nil }
        .onDisappear { updates.arrived = nil }
        .sheet(isPresented: Binding(get: { plan != nil }, set: { if !$0 { plan = nil } })) {
            PlanSheet(section: .home, rows: plan?.rows ?? [], isAsking: plan?.isAsking ?? false) { items in plan = nil; app.cleanUp(.home, only: items) } cancel: { plan = nil }.presentationBackground(.dialog)
        }
        #if DEBUG
        .task {
            guard let word = ProcessInfo.processInfo.environment["CUBEAM_CONFIRM"] else { return }
            while app.pendingSize == 0 { do { try await Task.sleep(for: .milliseconds(300)) } catch { return } }
            if word == "all" { for s in app.parts { app[s].selection = Set(app[s].items.filter { $0.verdict != .blocked }.map(\.id)) } }
            plan = (word == "ask", app.planned())
        }
        #endif
        .sheet(isPresented: $showsFailures) {
            let failures = app[.home].outcome.failures
            FailureSheet(failures: failures, retry: failures.contains(where: \.canRetry) ? { showsFailures = false; app.retry(.home) } : nil) { showsFailures = false }
                .presentationBackground(.dialog)
        }
        #if DEBUG
        .task(id: stage == .found) {
            // `CUBEAM_HOVER=VLC` holds the mouse over that app on the cube.
            guard stage == .found, let word = ProcessInfo.processInfo.environment["CUBEAM_HOVER"] else { return }
            try? await Task.sleep(for: .seconds(2))
            if let one = app[.apps].apps.first(where: { $0.app.name == word }) { touch.name(.app(one.app.url.path), true) }
        }
        #endif
    }

    /// Whoever has checked nothing yet is not asked for anything.
    private var asksForAccess: Bool { app.asksForAccess && !noteIsHidden && app.hasChecked }

    /// The one press. It asks only where the line above it could not say what it does.
    private func clean() {
        if app.asksFirst(app.pending(.home)) { plan = (true, app.planned()) } else { app.cleanUp(.home) }
    }

    private func names(_ facts: CubeFacts, _ spots: [CubePart: CGPoint], _ lit: CubePart?) -> some View {
        ForEach(app.cubeMenu, id: \.self) { p in
            let spot = spots[p] ?? .zero, side = p.nameSide
            Color.clear
                .frame(width: 0, height: 0)
                .overlay(alignment: side.alignment) {
                    InTurn(3 + (app.cubeMenu.firstIndex(of: p) ?? 0) / 2) {
                        CubeName(part: p, figure: app.figure(p), one: p == .apps ? touch.app.flatMap(app.pointed(at:)) : nil, isLit: lit == p, isKeyed: touch.key == .piece(p) && hasKeys, onBlue: p == .disk && facts.full >= 0.4) { app.open(p) }
                            .fixedSize()
                            .onHover { touch.name(.piece(p), $0) }
                    }
                }
                .position(x: spot.x + side.shift.width, y: spot.y + side.shift.height)
                .animation(.spring(duration: 0.6), value: spot)
        }
    }

    private var corners: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                InTurn(7) { CubeWord(title: tr("Qidiruv"), keys: "⌘F") { go(.search); app.search.focus += 1 } }
                Spacer()
                InTurn(7) { CubeWord(title: tr("Yordamçi"), keys: "⌘K") { go(.assistant); app.assistant.focus += 1 } }
                InTurn(8) { if FeedbackModel.address != nil { FeedbackButton() } }
                InTurn(9) { LanguageMenu() }
                InTurn(10) { MusicButton() }
                InTurn(10) { SettingsButton() }
            }
            // Beside the three buttons of the window, and level with them.
            .padding(.leading, 72)
            .padding(.trailing, 10)
            .frame(height: 30)
            Spacer()
            HStack(alignment: .bottom) {
                if asksForAccess { AccessNote().frame(width: 216).transition(.opacity) }
                Spacer()
                if updates.isWaiting { UpdateNote(version: updates.version) { updates.open() }.frame(width: 216).disabled(app.working > 0).transition(.opacity) }
                // That one has the corner first, and this one waits for it.
                else if app.tellsOfBar { BarNote().frame(width: 216).transition(.opacity) }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 8)
        }
        .animation(.spring(duration: 0.5), value: updates.isWaiting)
        .animation(.spring(duration: 0.5), value: asksForAccess)
        .animation(.spring(duration: 0.5), value: app.tellsOfBar)
    }

    private func walk(_ step: Int) -> KeyPress.Result {
        let menu = app.cubeMenu
        guard !menu.isEmpty else { return .ignored }
        let now = if case .piece(let p) = touch.key { menu.firstIndex(of: p) } else { Int?.none }
        touch.key = (now.map { menu[($0 + step + menu.count) % menu.count] } ?? (step > 0 ? menu.first : menu.last)).map(CubeHit.piece)
        if case .piece(let p) = touch.key { Spoken.say([p.section?.rowTitle ?? "", app.figure(p)].filter { !$0.isEmpty }.joined(separator: ", ")) }
        return .handled
    }
    private func go(_ s: Section) { withAnimation(.easeInOut(duration: 0.35)) { app.current = s } }
}

/// Where the words stand, so that every state is the same on the left and on the right.
struct CubeLayout {
    let size: CGSize
    init(_ size: CGSize) { self.size = size }
    var isSmall: Bool { size.height < 700 }
    var middle: CGFloat { size.width / 2 }
    /// The middle of the figure above the cube.
    var title: CGFloat { isSmall ? 64 : 72 }
    /// Between the lowest name and the button.
    var line: CGFloat { size.height - (isSmall ? 78 : 92) }
    var button: CGFloat { size.height - (isSmall ? 38 : 46) }
}

private extension CubePart {
    var nameSide: (alignment: Alignment, shift: CGSize) {
        switch self {
        case .junk, .large: (.trailing, CGSize(width: -14, height: 0))
        case .agents, .developer: (.leading, CGSize(width: 14, height: 0))
        case .ice, .back: (.bottom, CGSize(width: 0, height: 0))
        case .apps: (.top, CGSize(width: 0, height: 6))
        case .disk: (.center, .zero)
        }
    }
}

/// The name of a piece with its figure under it. It is the button of that section for the keys and for VoiceOver.
private struct CubeName: View {
    let part: CubePart
    let figure: String
    /// The app on the cube that is pointed at. Its name and its day stand here as long as that lasts.
    let one: (name: String, line: String)?
    let isLit: Bool
    let isKeyed: Bool
    let onBlue: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let side: HorizontalAlignment = switch part { case .junk, .large: .trailing; case .agents, .developer: .leading; default: .center }
        Button(action: action) {
            VStack(alignment: side, spacing: 1) {
                Text(one?.name ?? part.section?.rowTitle ?? "").font(.ui(.body, .medium))
                    .foregroundStyle(onBlue ? AnyShapeStyle(.white) : isLit ? AnyShapeStyle(CubeInk.mark) : AnyShapeStyle(CubeInk.strong))
                if let line = one?.line ?? (figure.isEmpty ? nil : figure) {
                    Text(line).font(.ui(.note, digits: true)).contentTransition(.numericText())
                        .foregroundStyle(onBlue ? AnyShapeStyle(.white.opacity(0.92)) : AnyShapeStyle(CubeInk.soft))
                }
            }
            .padding(8)
            .overlay { if isKeyed { RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(CubeInk.mark, lineWidth: 2) } }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .animation(.easeOut(duration: 0.18), value: isLit)
        .accessibilityLabel(part.section?.rowTitle ?? "")
        .accessibilityValue(figure)
    }
}

/// The figure above the cube and one line under it.
private struct CubeTitle: View {
    let stage: CubeStage
    let lit: CubePart?
    let showFailures: () -> Void
    @Environment(AppModel.self) private var app
    @Environment(Watch.self) private var watch

    var body: some View {
        let m = app[.home]
        VStack(spacing: 5) {
            CubeFigure(title(m)).animation(.snappy(duration: 0.3), value: app.pendingSize)
            under(m)
                .font(.ui(.body))
                .foregroundStyle(CubeInk.soft)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                // Always there, so that nothing moves when the line has nothing to say.
                .frame(height: 20)
        }
        .onChange(of: stage) { old, new in if old.isWork, !new.isWork { Spoken.say(title(m)) } }
        // The button can be pressed from here on, long before the reading is over.
        .onChange(of: stage == .scanning && app.pendingSize > 0) { _, isReady in if isReady { Spoken.say(Spoken.joined([title(m), tr("Tekşirilmoqda")]), waits: true) } }
    }

    private func title(_ m: SectionModel) -> String {
        let pending = app.pendingSize
        switch stage {
        case .start:
            return app.hasChecked ? app.lookedWhen(.home) : tr("Diskni keraksiz fayllardan tozalaş")
        // Still growing, and whoever presses now should know it.
        case .scanning: return pending > 0 ? tr("Hozirça \(Format.size(pending)) keraksiz fayl") : tr("Tekşirilmoqda")
        case .found:
            if pending > 0 { return tr("\(Format.size(pending)) keraksiz fayl") }
            guard app.unlooked.isEmpty else { return tr("Tekşiruv yakunlanmagan") }
            // What only the person can judge is still there, so this is no moment to call it clean.
            return app.undecidedSize > 0 ? tr("\(Format.size(app.undecidedSize)) fayl aniqlandi") : tr("Keraksiz fayllar aniqlanmadi")
        case .cleaning, .erasing: return CubeWords.amount(m.meter, isErasing: stage == .erasing)
        case .trash, .asking, .free: return CubeWords.result(m.outcome)
        }
    }

    @ViewBuilder private func under(_ m: SectionModel) -> some View {
        if let lit {
            Text(app.detail(lit))
        } else {
            switch stage {
            case .start:
                // Said once, on the first page after the restart.
                let arrived = app.updates.arrived.map { tr("Cubeam \($0) örnatildi") }
                // Whoever has had Cubeam for longer has never seen how it begins.
                if m.notice == nil, let arrived, !Intro.shared.wasSeen, Intro.shared.canPlay {
                    HStack(spacing: 10) {
                        Text(arrived)
                        Button(tr("Cubeam bilan tanişiş")) { Intro.shared.play(app) }.buttonStyle(CubeLinkStyle())
                    }
                } else {
                    let line = m.notice?.text ?? arrived ?? (app.history.forecast.isNear ? String(HistoryText.story(app.history.forecast).dropLast()) : nil)
                    Text(line ?? " ").accessibilityHidden(true, isEnabled: line == nil)
                }
            case .scanning where app.pendingSize > 0:
                // The line above the button tells what the button does.
                Text(app.survey?.line ?? " ").transaction { $0.animation = nil }
            case .scanning:
                Text(m.progress.path.isEmpty ? " " : m.progress.path.replacingOccurrences(of: app.workspace.home.path, with: "~")).truncationMode(.middle)
            case .found:
                if let notice = m.notice { Text(notice.text) }
                else if app.pendingSize == 0, app.unlooked.isEmpty, app.undecidedSize > 0 { Text(tr("Öçiriladigan fayllarni tanlaş kerak")) }
                // The line above the button says what the button does, so what waits in the Trash is told of here.
                else if app.pendingSize > 0, !app.waiting.isEmpty { TrashLine(size: app.waitingSize) { app.trashSheet = .home } }
                else if app.parts.contains(where: { app[$0].isPartial }) {
                    HStack(spacing: 12) {
                        Text(tr("Tekşiruv yakunlanmagan"))
                        if app.pendingSize > 0 { Button(tr("Qayta tekşiriş")) { app.scan(.home) }.buttonStyle(CubeLinkStyle()) }
                    }
                } else {
                    CubeLooked(isLooking: app.isLooking(.home), at: app.lookedAt(.home), canAsk: app.pendingSize > 0) { app.scan(.home) }
                }
            case .cleaning, .erasing:
                if let meter = m.meter { Text(CubeWords.count(meter, isErasing: stage == .erasing)) }
            case .trash, .asking, .free: ResultLines(app: app, watch: watch, model: m).under(CubeWords.under(m.outcome), showFailures: showFailures)
            }
        }
    }
}

/// The foot of a page: the button that does the next thing, at most one quiet one on each side of it, all of one size.
struct CubeButtons<Left: View, Main: View, Right: View>: View {
    let at: CubeLayout
    var isBesideNotes = false
    @ViewBuilder let left: Left
    @ViewBuilder let main: Main
    @ViewBuilder let right: Right
    var body: some View {
        ButtonRow {
            left.buttonStyle(CubeButtonStyle(isQuiet: true))
            main.buttonStyle(CubeButtonStyle())
            right.buttonStyle(CubeButtonStyle(isQuiet: true))
        }
        .frame(maxWidth: Self.room(at.size.width, besideNotes: isBesideNotes))
        .position(x: at.middle, y: at.button)
    }
    /// The notes in the lower corners of the first page keep their places in the smallest window too.
    static func room(_ window: CGFloat, besideNotes: Bool) -> CGFloat { window - 2 * (besideNotes ? 20 + 216 + 12 : 24) }
}

/// The one button, and a line above it for what it will do or what is on its way.
private struct CubeFoot: View {
    let stage: CubeStage
    let at: CubeLayout
    let isBesideNotes: Bool
    let look: () -> Void
    let clean: @MainActor @Sendable () -> Void
    @Environment(AppModel.self) private var app
    @Environment(Watch.self) private var watch

    var body: some View {
        let m = app[.home]
        ZStack {
            line(m).frame(width: 640).position(x: at.middle, y: at.line)
            CubeButtons(at: at, isBesideNotes: isBesideNotes) {
                if stage == .start, app.lookedAt(.home) != nil { Button(tr("Oxirgi natija")) { app.showLastLook() } }
                // Beside the other from the first moment on, so that neither ever comes up under a hand that meant the other.
                if stage == .scanning { Button(tr("Töxtatiş")) { app.cancel(.home) }.keyboardShortcut(.cancelAction) }
            } main: { main(m) } right: { EmptyView() }
            UndoKey(isOn: stage == .trash && !m.outcome.trashed.isEmpty) { app.putBack(.home) }
        }
        .disabled(m.isReturning)
    }

    @ViewBuilder private func main(_ m: SectionModel) -> some View {
        Group {
            switch stage {
            case .start: Button(tr("Tekşiriş")) { app.scan(.home) }.keyboardShortcut(.defaultAction).disabled(app.isLooking(.home))
            case .scanning, .found:
                if stage == .scanning || app.pendingSize > 0 {
                    CleanButton(isReady: app.pendingSize > 0, isLooking: stage == .scanning, id: Self.command, clean: clean)
                } else { Button(tr("Qayta tekşiriş")) { app.scan(.home) } }
            case .cleaning, .erasing: Button(tr("Töxtatiş")) { m.meter?.stop() }.keyboardShortcut(.cancelAction).disabled(m.meter.map { $0.wasStopped || $0.progress.isOver } ?? true)
            case .trash, .asking, .free: Button(tr("Tayyor")) { app.finish(.home) }.keyboardShortcut(.defaultAction)
            }
        }
    }
    private static let command = UUID()

    @ViewBuilder private func line(_ m: SectionModel) -> some View {
        switch stage {
        case .cleaning, .erasing:
            if let p = m.meter?.progress {
                CubeProgress(name: p.name, done: p.done)
            }
        case .scanning where app.pendingSize > 0:
            VStack(spacing: 6) {
                PlanLine(plan: app.homePlan, look: look)
                if let survey = app.survey { SurveyBar(survey: survey).accessibilityHidden(true) }
            }
            .padding(.bottom, CubeProgress.lift)
        case .scanning: if let survey = app.survey { CubeSurvey(survey: survey) }
        case .found where app.pendingSize > 0: PlanLine(plan: app.homePlan, look: look)
        // What earlier clean-ups left still takes up room.
        case .start, .found:
            if !app.waiting.isEmpty { TrashLine(size: app.waitingSize) { app.trashSheet = .home } }
            else if stage == .start, !app.hasChecked { Text(tr("Fayllar mazmuni heç qayerga yuborilmaydi")).font(.ui(.body)).foregroundStyle(CubeInk.soft) }
        case .trash, .asking, .free: ResultLines(app: app, watch: watch, model: m).line
        }
    }
}

/// It is there while the Mac is read, and can be pressed as soon as there is something to clean.
private struct CleanButton: View {
    let isReady: Bool, isLooking: Bool, id: UUID
    let clean: @MainActor @Sendable () -> Void
    @State private var isOn: Bool
    @State private var isStill = true
    init(isReady: Bool, isLooking: Bool, id: UUID, clean: @escaping @MainActor @Sendable () -> Void) {
        (self.isReady, self.isLooking, self.id, self.clean) = (isReady, isLooking, id, clean)
        _isOn = State(initialValue: isReady && !isLooking)
    }
    var body: some View {
        // With ⌘: Return alone must not take anything away.
        Button(tr("Tozalaş"), action: clean).keyboardShortcut(.return, modifiers: .command)
            .disabled(!isOn || !isReady)
            .allowsHitTesting(isStill)
            .preference(key: CleanCommand.Key.self, value: isOn && isReady ? CleanCommand(title: tr("Tozalaş"), id: id, run: clean) : nil)
            // The second click on "Tekşiriş" must not clean what the first one found.
            .task(id: isReady) {
                guard isReady else { isOn = false; return }
                guard !isOn else { return }
                try? await Task.sleep(for: .seconds(0.8))
                if !Task.isCancelled { isOn = true }
            }
            // The other button goes and this one moves to where it was. Whoever was about to stop does not clean.
            .onChange(of: isLooking) { _, now in
                guard !now else { return }
                isStill = false
                Task { try? await Task.sleep(for: .seconds(0.7)); isStill = true }
            }
    }
}

// MARK: Looks

/// Words that lie upon the room of the cube, which is blue, not grey.
struct CubeInk: ShapeStyle {
    let light: SIMD3<Float>, dark: SIMD3<Float>, contrast: SIMD3<Float>, contrastDark: SIMD3<Float>
    func resolve(in e: EnvironmentValues) -> Color {
        let isStrong = e.colorSchemeContrast == .increased
        return Color(e.colorScheme == .dark ? (isStrong ? contrastDark : dark) : (isStrong ? contrast : light))
    }
    static let strong = CubeInk(light: [0.059, 0.110, 0.247], dark: [0.949, 0.965, 1], contrast: [0, 0.02, 0.10], contrastDark: [1, 1, 1])
    static let soft = CubeInk(light: [0.180, 0.240, 0.400], dark: [0.706, 0.769, 0.918], contrast: [0.08, 0.12, 0.25], contrastDark: [0.88, 0.92, 1])
    /// For what can be pressed.
    static let mark = CubeInk(light: [0.090, 0.270, 0.750], dark: [0.640, 0.800, 1], contrast: [0.04, 0.16, 0.55], contrastDark: [0.80, 0.90, 1])
}

/// The button that is meant to be pressed, and with `isQuiet` the one beside it: as large, only its fill is quieter.
struct CubeButtonStyle: ButtonStyle {
    static let width: CGFloat = 176
    var isQuiet = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.isInButtonRow) private var isInRow
    @Environment(\.colorScheme) private var scheme
    @State private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        let isDark = scheme == .dark
        configuration.label
            .font(.ui(.lead, .semibold))
            .foregroundStyle(!isEnabled ? AnyShapeStyle(CubeInk.soft) : isQuiet ? AnyShapeStyle(CubeInk.strong) : isDark ? AnyShapeStyle(Color([0.059, 0.110, 0.247])) : AnyShapeStyle(.white))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 14)
            .frame(maxWidth: isInRow ? .infinity : Self.width)
            .frame(width: isInRow ? nil : Self.width, height: 46)
            .background {
                if isQuiet {
                    Capsule().fill(isDark ? Color([0.588, 0.686, 0.922]).opacity(!isEnabled ? 0.08 : hovering ? 0.28 : 0.16) : .white.opacity(!isEnabled ? 0.30 : hovering ? 0.80 : 0.55))
                } else { Capsule().fill(!isEnabled ? AnyShapeStyle(.white.opacity(isDark ? 0.10 : 0.35)) : isDark ? AnyShapeStyle(Color([0.949, 0.965, 1])) : AnyShapeStyle(Color([0.110, 0.310, 0.839])))
                    .overlay { Capsule().fill(.white.opacity(hovering && isEnabled && !isDark ? 0.12 : 0)) }
                    .opacity(isDark && hovering && isEnabled ? 0.9 : 1) }
            }
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
            .animation(.easeOut(duration: 0.2), value: hovering)
            .onHover { hovering = $0 }
            .contentShape(Capsule())
    }
}

struct CubeSideStyle: ButtonStyle {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.isEnabled) private var isEnabled
    @State private var hovering = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.ui(.strong, .medium))
            .foregroundStyle(isEnabled ? CubeInk.strong : CubeInk.soft)
            .lineLimit(1)
            .padding(.horizontal, 18)
            .frame(height: 38)
            .background(.white.opacity((scheme == .dark ? 0.10 : 0.38) + (hovering || configuration.isPressed ? 0.10 : 0)), in: Capsule())
            .animation(.easeOut(duration: 0.15), value: hovering)
            .onHover { hovering = $0 }
            .contentShape(Capsule())
    }
}

struct CubeLinkStyle: ButtonStyle {
    @State private var hovering = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.fontWeight(.medium).foregroundStyle(CubeInk.mark).underline(hovering).opacity(configuration.isPressed ? 0.6 : 1).contentShape(Rectangle()).pointed($hovering)
    }
}

/// A way to somewhere else, in a corner of the window.
struct CubeWord: View {
    let title: String
    var keys = ""
    let action: () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Text(title).font(.ui(.body, .medium)).foregroundStyle(hovering ? CubeInk.strong : CubeInk.soft)
                if !keys.isEmpty { Text(keys).font(.ui(.small)).foregroundStyle(CubeInk.soft).opacity(0.75).accessibilityHidden(true) }
            }
            .padding(.horizontal, 10)
            .frame(height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
