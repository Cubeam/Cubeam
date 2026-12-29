import CubeamCore
import SwiftUI

struct PlanView: View {
    let model: SectionModel
    let at: CubeLayout
    let confirm: @MainActor @Sendable () -> Void
    @Environment(AppModel.self) private var app

    var body: some View {
        let a = app.assistant, plan = a.plan, list = at.list, hasItems = !model.items.isEmpty, now = plan?.now(model, app.disk)
        ZStack {
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 7) {
                    Text(a.asked).font(.ui(.body)).foregroundStyle(.soft).lineLimit(1).truncationMode(.tail)
                    Text(now?.answer ?? "").display(plan?.isOwn == true || now?.detail.isEmpty == false ? .medium : .small).lineSpacing(3).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                    if let detail = now?.detail, !detail.isEmpty { Text(detail).font(.ui(.body)).lineSpacing(3).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true) }
                    if let goal = plan?.goal { RoomLine(goal: goal, free: app.disk?.free ?? 0, picked: model.selectedSize, offered: now?.reach ?? 0).padding(.top, 13) }
                }
                .frame(maxWidth: 640, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 50)
                .padding(.bottom, 14)
                if let plan, !plan.steps.isEmpty {
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(plan.steps) { step in
                                StepRow(model: model, step: step)
                                if step.id != plan.steps.last?.id || plan.eater != nil { Rectangle().fill(CubeInk.soft).opacity(0.18).frame(height: 1).padding(.horizontal, 20) }
                            }
                            if let eater = plan.eater { EaterRow(eater: eater).padding(.horizontal, 8).padding(.vertical, 4) }
                            if plan.ignored > 0 {
                                Text(tr("Röyxatda yöq \(plan.ignored) ta element rejadan olib taşlandi."))
                                    .font(.ui(.note)).foregroundStyle(.soft).padding(.horizontal, 20).padding(.vertical, 12)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        .padding(.top, 6)
                        .padding(.bottom, 22)
                    }
                    .mask(ListFade(foot: 22))
                } else { Spacer(minLength: 0) }
                VStack(alignment: .leading, spacing: 10) { FollowUp(); SourceLine() }.padding(.horizontal, 20).padding(.top, 8)
            }
            .frame(width: at.size.width - list.left - list.right)
            // Above the button, or in its place where there is nothing to press.
            .padding(.bottom, hasItems ? at.size.height - at.button + 40 : at.size.height - at.button - 18)
            .position(x: (at.size.width + list.left - list.right) / 2, y: at.size.height / 2)
            if hasItems {
                CleanFoot(model: model, at: at, isForGood: plan?.isForGood ?? false, confirm: confirm)
            }
        }
        .frame(width: at.size.width, height: at.size.height)
    }
}

@MainActor private extension Plan {
    /// Its words as the ticks stand, and how much would go with everything it proposes, ticked or not.
    func now(_ model: SectionModel, _ disk: DiskSpace?) -> (answer: String, detail: String, reach: Int64) {
        let here = Set(model.items.map(\.id)), ticked = model.selectedSize, free = disk?.free ?? 0
        let reach = ticked + Finding.sum(steps.filter { !$0.isExtra }.flatMap(\.items).filter { here.contains($0.id) && !model.selection.contains($0.id) })
        return (head(free, ticked: ticked, of: reach), ground(free, ticked: ticked, of: reach), reach)
    }
}

/// What will be free in the end, in two shares: what they are about to fill, and what the Mac keeps for itself. It fills with every tick,
/// and a pale trace shows how far the whole plan would reach.
struct RoomLine: View {
    let goal: RoomGoal, free: Int64
    var picked: Int64 = 0, offered: Int64 = 0

    var body: some View {
        let isEnough = goal.isMet(free, adding: picked), then = free + picked
        VStack(spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(tr("Hozir \(Format.size(free)) böş")).font(.ui(.body, digits: true)).foregroundStyle(.soft)
                Spacer(minLength: 12)
                if picked > 0 || isEnough {
                    if isEnough { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(CubeInk.mark) }
                    Text(picked > 0 ? tr("\(Format.size(then)) böladi") : tr("Yetarli")).font(.ui(.strong, .semibold, digits: true)).foregroundStyle(isEnough ? CubeInk.mark : CubeInk.strong)
                }
                if !isEnough { Text(tr("yana \(Format.size(goal.whole - then)) kerak")).font(.ui(.body, digits: true)).foregroundStyle(.soft) }
            }
            GeometryReader { geo in
                let gap: CGFloat = goal.want > 0 && goal.reserve > 0 ? 4 : 0, room = geo.size.width - gap, first = room * share(goal.want)
                HStack(spacing: gap) {
                    if goal.want > 0 { part(first, from: 0, goal.want) }
                    if goal.reserve > 0 { part(room - first, from: goal.want, goal.reserve) }
                }
            }
            .frame(height: 12)
            HStack(spacing: 12) {
                if goal.want > 0 { legend(tr("Siz uçun"), goal.want) }
                Spacer(minLength: 0)
                if goal.reserve > 0 { legend(tr("macOS uçun"), goal.reserve) }
            }
        }
        .lineLimit(1)
        .contentTransition(.numericText())
        .animation(.spring(duration: 0.6, bounce: 0.08), value: picked)
        .animation(.spring(duration: 0.6, bounce: 0.08), value: free)
        .accessibilityElement(children: .combine)
    }

    private func share(_ b: Int64) -> CGFloat { CGFloat(Double(b) / Double(max(1, goal.whole))) }
    private func part(_ width: CGFloat, from start: Int64, _ size: Int64) -> some View {
        func filled(_ to: Int64) -> CGFloat { width * CGFloat(min(1, max(0, Double(to - start) / Double(max(1, size))))) }
        // Within a hair of the goal it is reached, and then it looks reached.
        func reached(_ more: Int64) -> CGFloat { goal.isMet(free, adding: more) ? width : filled(free + more) }
        return ZStack(alignment: .leading) {
            Rectangle().fill(CubeInk.soft).opacity(0.2)
            Rectangle().fill(CubeInk.mark).opacity(0.16).frame(width: reached(max(offered, picked)))
            Rectangle().fill(CubeInk.mark).opacity(0.55).frame(width: reached(picked))
            Rectangle().fill(CubeInk.mark).frame(width: filled(free))
        }
        .frame(width: max(0, width))
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
    private func legend(_ whose: String, _ size: Int64) -> some View {
        HStack(spacing: 5) {
            Text(whose).foregroundStyle(.soft)
            Text(Format.size(size)).fontWeight(.semibold)
        }
        .font(.ui(.note, digits: true)).fixedSize()
    }
}

/// Room that is opened today is full again soon while this goes on.
private struct EaterRow: View {
    let eater: Plan.Bar
    @Environment(AppModel.self) private var app
    var body: some View {
        HStack(alignment: .center, spacing: 13) {
            Image(systemName: "chart.line.uptrend.xyaxis").font(.system(size: 13, weight: .medium)).foregroundStyle(.soft).frame(width: 19)
            VStack(alignment: .leading, spacing: 3) {
                Text(tr("Eng köp joyni «\(eater.name)» egallamoqda")).font(.ui(.strong, .semibold)).lineLimit(2)
                Text(tr("Oxirgi 7 kunda \(eater.figure)")).font(.ui(.note, digits: true)).foregroundStyle(.soft)
            }
            Spacer(minLength: 12)
            Button(tr("Tarixni köriş")) { app.open(.history) }.buttonStyle(QuietButtonStyle())
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
    }
}

private struct StepRow: View {
    let model: SectionModel
    let step: Plan.Step
    @State private var isOpen: Bool
    @State private var hovering = false

    /// What the row can hold: a file or folder of its own, or an app together with what it left around.
    private enum Unit: Identifiable {
        case item(CleanItem), app(InstalledApp)
        var id: String { switch self { case .item(let i): i.id; case .app(let a): a.app.id } }
        var size: Int64 { switch self { case .item(let i): i.size; case .app(let a): a.total } }
        var isSafe: Bool { if case .item(let i) = self { i.verdict == .safe } else { false } }
    }

    init(model: SectionModel, step: Plan.Step) {
        self.model = model
        self.step = step
        // Whatever needs the person's own eyes is laid open from the start.
        let look = step.items.count { $0.verdict == .review }
        _isOpen = State(initialValue: !step.isExtra && look > 0 && look <= 8 && step.items.count > 1)
    }

    private var units: [Unit] {
        let here = Set(model.items.map(\.id)), own = step.items.filter { here.contains($0.id) }
        let apps = model.apps.filter { a in own.contains { $0.id == a.app.id } }
        let inApps = Set(apps.flatMap { [$0.app.id] + $0.leftovers.map(\.id) })
        return apps.map(Unit.app) + own.filter { !inApps.contains($0.id) }.map(Unit.item)
    }

    var body: some View {
        VStack(spacing: 0) {
            switch step.kind {
            case .clean: cleaning
            // The same edge as the rows that light up under the pointer.
            case .quit(let programs): head(size: nil) { EmptyView() }.padding(.horizontal, 8); ForEach(programs) { ProgramRow(program: $0) }
            case .stop(let servers): head(size: nil) { EmptyView() }.padding(.horizontal, 8); ForEach(servers) { ServerRow(server: $0) }
            case .open(let place): head(size: nil) { if let s = Section(rawValue: place) { OpenButton(section: s) } }.padding(.horizontal, 8)
            case .advice, .pick: head(size: nil) { EmptyView() }.padding(.horizontal, 8)
            }
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder private var cleaning: some View {
        let units = units, isDone = units.isEmpty
        // The tick of a group never touches what needs a look of its own.
        let quick = units.count == 1 ? units : units.filter(\.isSafe)
        let on = quick.count { model.selection.contains($0.id) }
        head(size: units.reduce(0) { $0 + $1.size }, tick: isDone ? .done : quick.isEmpty ? .none : .box(on: on > 0, isMixed: on < quick.count)) {
            if units.count > 1 || (units.first.map { if case .item = $0 { false } else { true } } ?? false) {
                Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(.soft)
                    .rotationEffect(.degrees(isOpen ? 90 : 0)).frame(width: 24, height: 24)
            }
        }
        .contentShape(Rectangle())
        .modifier(RowBackground(hovering: hovering && !isDone))
        .onHover { hovering = $0 }
        .onTapGesture { if units.count == 1, case .item = units[0] { flip(units) } else if !isDone { withAnimation(.snappy(duration: 0.28)) { isOpen.toggle() } } }
        .overlay(alignment: .leading) {
            // The tick has its own touch, larger than it looks.
            if !quick.isEmpty { Color.clear.frame(width: 50).contentShape(Rectangle()).onTapGesture { flip(quick) } }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(on > 0 ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { flip(quick) }
        if units.count == 1, case .item(let only) = units[0] {
            ItemName(item: only, isNamed: step.title == only.fullName)
        } else if isOpen {
            ForEach(units) { u in
                switch u {
                case .item(let i): ItemRow(model: model, item: i, nested: false).padding(.leading, 32)
                case .app(let a): AppRow(model: model, app: a).padding(.leading, 32)
                }
            }
        }
    }

    private func flip(_ units: [Unit]) {
        let all = units.allSatisfy { model.selection.contains($0.id) }
        for u in units where model.selection.contains(u.id) == all {
            switch u { case .item(let i): model.toggle(i); case .app(let a): model.toggle(a) }
        }
    }

    private enum Mark { case none, done, box(on: Bool, isMixed: Bool) }
    private func head(size: Int64?, tick: Mark = .none, @ViewBuilder trailing: () -> some View) -> some View {
        HStack(alignment: .center, spacing: 13) {
            Group {
                switch tick {
                case .box(let on, let isMixed): Tick(isOn: on, isMixed: isMixed)
                case .done: Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.soft)
                case .none: Image(systemName: symbol).font(.system(size: 13, weight: .medium)).foregroundStyle(.soft)
                }
            }
            .frame(width: 19)
            VStack(alignment: .leading, spacing: 3) {
                Text(step.title).font(.ui(.strong, .semibold)).lineLimit(2)
                if !step.why.isEmpty { Text(step.why).font(.ui(.note)).lineSpacing(2).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true) }
            }
            Spacer(minLength: 12)
            if case .done = tick { Text(tr("Bajarildi")).font(.ui(.note, .medium)).foregroundStyle(.soft) }
            else if let size { Text(Format.size(size)).font(.ui(.strong, .semibold, digits: true)).fixedSize() }
            trailing()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }
    private var symbol: String {
        switch step.kind { case .clean: "eye"; case .open: "arrow.right"; case .quit: "macwindow"; case .stop: "stop"; case .pick: "folder"; case .advice: "text.alignleft" }
    }
}

/// For a step about a single thing: its real name, which the AI never saw if it is a file.
private struct ItemName: View {
    let item: CleanItem
    /// The step is called by it already.
    let isNamed: Bool
    var body: some View {
        HStack(spacing: 8) {
            if !isNamed { Text(item.fullName).font(.ui(.note, .medium)).lineLimit(1).truncationMode(.middle) }
            NoteLine(item: item)
            Spacer(minLength: 8)
            if let ago = Format.ago(item.lastUsed) { Text(ago).font(.ui(.note)).foregroundStyle(.soft).fixedSize() }
            if !item.skipsTrash { RevealButton(url: item.url) }
        }
        .padding(.leading, 52).padding(.trailing, 16).padding(.bottom, 6)
        .padding(.top, -6)
    }
}

extension AppModel {
    /// Where an answer leads.
    func open(_ section: Section) { withAnimation(.easeInOut(duration: 0.35)) { if section == .history { showHistory() } else { current = section } } }
}

private struct OpenButton: View {
    let section: Section
    @Environment(AppModel.self) private var app
    var body: some View {
        Button(section.title) { app.open(section) }.buttonStyle(QuietButtonStyle())
    }
}

private struct ProgramRow: View {
    let program: Program
    @Environment(AppModel.self) private var app
    var body: some View {
        ActRow(id: program.id, name: BarText.name(program), detail: nil, memory: program.memory, question: BarText.ask(program), verb: tr("Yopiş"), done: tr("Yopildi")) {
            app.assistant.quit(program)
        } icon: { ProgramIcon(program: program, size: 24) }
    }
}
private struct ServerRow: View {
    let server: Listener
    @Environment(AppModel.self) private var app
    var body: some View {
        ActRow(id: server.process, name: [BarText.name(server), server.project].compactMap(\.self).joined(separator: ", "), detail: BarText.detail(server), memory: server.memory,
               question: BarText.ask([server]), verb: tr("Töxtatiş"), done: tr("Töxtadi")) {
            app.assistant.end(server)
        } icon: { Image(systemName: "bolt.horizontal").font(.system(size: 13, weight: .medium)).foregroundStyle(.soft).frame(width: 24) }
    }
}

/// Something that is running. It is asked to end only after the person says yes to a question that names it.
private struct ActRow<Icon: View>: View {
    let id: Running.ID
    let name: String, detail: String?, memory: Int64, question: String, verb: String, done: String
    let action: () -> Void
    @ViewBuilder let icon: Icon
    @Environment(AppModel.self) private var app
    @State private var asking = false

    var body: some View {
        let act = app.assistant.acts[id]
        HStack(spacing: 11) {
            icon
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.ui(.body, .medium)).lineLimit(1)
                if case .said(let p) = act { Text(p.text).font(.ui(.note)).foregroundStyle(Warn()).lineLimit(2) }
                else if let detail { Text(detail).font(.ui(.note)).foregroundStyle(.soft).lineLimit(1) }
            }
            Spacer(minLength: 12)
            Text(Format.memory(memory)).font(.ui(.note, .medium, digits: true)).foregroundStyle(.soft)
            Group {
                switch act {
                case .done: Label(done, systemImage: "checkmark").font(.ui(.note, .medium)).foregroundStyle(.soft)
                case .busy: ProgressView().controlSize(.small)
                case nil, .said: Button(verb) { asking = true }.buttonStyle(QuietButtonStyle())
                }
            }
            .frame(minWidth: 84, alignment: .trailing)
        }
        .padding(.leading, 52).padding(.trailing, 20)
        .frame(minHeight: 44)
        .animation(.easeOut(duration: 0.2), value: act)
        .confirmationDialog(question, isPresented: $asking) {
            Button(verb, role: .destructive, action: action)
            Button(tr("Bekor qiliş"), role: .cancel) {}
        }
    }
}

/// Who answered and what it cost, said every time. Whoever wants to hear more can ask the AI the same.
private struct SourceLine: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let a = app.assistant, isOwn = a.plan?.isOwn ?? true
        HStack(spacing: 8) {
            Text(isOwn ? tr("Cubeam javobi, bepul") : tr("\(a.model.name) javobi, \(Format.money(a.paid ?? 0))")).foregroundStyle(.soft)
            if isOwn, a.canAskAI { Button(a.askLabel) { a.askAI() }.buttonStyle(.words).fontWeight(.medium) }
        }
        .font(.ui(.note, digits: true)).lineLimit(1)
    }
}

/// An answer in words, beside the large cube: the answer itself, what it rests on, at most four lines, and one thing to press.
struct AnswerView: View {
    let model: SectionModel
    let width: CGFloat
    @Environment(AppModel.self) private var app

    var body: some View {
        let a = app.assistant
        if let plan = a.plan {
            let asks = plan.isUnsure && plan.steps.isEmpty && a.canAskAI, now = plan.now(model, app.disk)
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 20)
                Text(a.asked).font(.ui(.strong)).foregroundStyle(.soft).lineLimit(2)
                // An answer without a headline is a sentence or two, and that is none.
                Text(now.answer).display(plan.isOwn || !now.detail.isEmpty ? .large : .medium).lineSpacing(3).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                    .accessibilityAddTraits(.isHeader).padding(.top, 8)
                if !now.detail.isEmpty {
                    Text(now.detail).font(.ui(.strong)).lineSpacing(4).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true).textSelection(.enabled).padding(.top, 10)
                }
                if let goal = plan.goal { RoomLine(goal: goal, free: app.disk?.free ?? 0).frame(maxWidth: 440).padding(.top, 22) }
                if !plan.bars.isEmpty { Bars(title: plan.barsTitle, bars: plan.bars).padding(.top, 22) }
                if let eater = plan.eater { EaterRow(eater: eater).padding(.horizontal, -12).frame(maxWidth: 480).padding(.top, 14) }
                if plan.isOwn {
                    if let step = plan.steps.first { MainAct(step: step).padding(.top, 24) }
                    else if asks { Button(a.askLabel) { a.askAI() }.buttonStyle(CubeButtonStyle()).padding(.top, 24) }
                } else if !plan.steps.isEmpty {
                    VStack(spacing: 0) { ForEach(plan.steps) { StepRow(model: model, step: $0) } }.padding(.horizontal, -20).padding(.top, 14)
                }
                if !plan.followups.isEmpty {
                    VStack(alignment: .leading, spacing: 0) { ForEach(plan.followups, id: \.self) { q in ArrowRow(text: q) { a.start(q) } } }.padding(.top, 16)
                }
                FollowUp(hasIdeas: false).padding(.top, 14)
                // Where nobody has answered yet, the button above asks.
                if !asks { SourceLine().padding(.top, 12) }
                Spacer(minLength: 20)
            }
            .id(a.asked + plan.answer)
            .transition(.opacity)
        }
    }
}

/// Thin lines, the longest one the most.
private struct Bars: View {
    let title: String, bars: [Plan.Bar]
    @State private var isGrown = false
    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            if !title.isEmpty { Text(title).font(.ui(.note)).foregroundStyle(.soft) }
            ForEach(Array(bars.enumerated()), id: \.offset) { n, b in
                VStack(spacing: 5) {
                    HStack(spacing: 10) {
                        Text(b.name).font(.ui(.body, n == 0 ? .semibold : .medium)).lineLimit(1).truncationMode(.middle)
                        Spacer(minLength: 8)
                        Text(b.figure).font(.ui(.body, n == 0 ? .semibold : .medium, digits: true)).foregroundStyle(n == 0 ? AnyShapeStyle(CubeInk.strong) : AnyShapeStyle(.soft)).fixedSize()
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(CubeInk.soft).opacity(0.16)
                            Capsule().fill(CubeInk.mark).opacity(n == 0 ? 1 : 0.55).frame(width: isGrown ? max(3, geo.size.width * b.share) : 3)
                        }
                    }
                    .frame(height: 3)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .frame(maxWidth: 380)
        .onAppear { withAnimation(.spring(duration: 0.7, bounce: 0.05).delay(0.1)) { isGrown = true } }
    }
}

/// The one thing to press after an answer. What is running is asked to end only after a yes to a question that names it.
private struct MainAct: View {
    let step: Plan.Step
    @Environment(AppModel.self) private var app
    @State private var asking = false

    var body: some View {
        let a = app.assistant
        switch step.kind {
        case .open(let place): if let s = Section(rawValue: place) { Button(step.title) { app.open(s) }.buttonStyle(CubeButtonStyle()) }
        case .pick: Button(step.title) { a.pick() }.buttonStyle(CubeButtonStyle())
        case .quit(let all): if let p = all.first { ending([p.id], BarText.ask(p), tr("Yopiş"), tr("Yopildi")) { a.quit(p) } }
        case .stop(let all): ending(all.map(\.process), BarText.ask(all), tr("Töxtatiş"), tr("Töxtadi")) { all.forEach(a.end) }
        case .clean, .advice: EmptyView()
        }
    }

    private func ending(_ ids: [Running.ID], _ question: String, _ verb: String, _ done: String, _ action: @escaping () -> Void) -> some View {
        let acts = ids.map { app.assistant.acts[$0] }
        return VStack(alignment: .leading, spacing: 8) {
            if acts.allSatisfy({ $0 == .done }) {
                Label(done, systemImage: "checkmark").font(.ui(.strong, .semibold)).foregroundStyle(CubeInk.mark).frame(height: 46)
            } else {
                HStack(spacing: 12) {
                    Button(step.title) { asking = true }.buttonStyle(CubeButtonStyle()).disabled(acts.contains(.busy))
                    if acts.contains(.busy) { ProgressView().controlSize(.small) }
                }
            }
            ForEach(acts.indices, id: \.self) { i in if case .said(let p) = acts[i] { Text(p.text).font(.ui(.note, .medium)).foregroundStyle(Warn()) } }
        }
        .animation(.easeOut(duration: 0.2), value: acts)
        .confirmationDialog(question, isPresented: $asking) {
            Button(verb, role: .destructive, action: action)
            Button(tr("Bekor qiliş"), role: .cancel) {}
        }
    }
}

private struct FollowUp: View {
    /// The next questions stand beside the field. Where there is no room for them, they stand above it.
    var hasIdeas = true
    @Environment(AppModel.self) private var app
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var a = app.assistant
        VStack(alignment: .leading, spacing: 9) {
            if let trouble = a.trouble { Text(trouble.text).font(.ui(.note, .medium)).foregroundStyle(Warn()) }
            HStack(spacing: 10) {
                VStack(spacing: 5) {
                    TextField(tr("Savol"), text: $a.question, prompt: .noPrompt)
                        .textFieldStyle(.plain).hint(tr("Keyingi savol"), isShown: a.question.isEmpty).font(.ui(.strong)).focused($focused).tint(CubeInk.mark)
                        .onSubmit { a.start() }
                    Underline(isOn: focused)
                }
                .frame(minWidth: 200)
                // Beside the field while it is empty; the field takes their room once something is written.
                if a.question.isEmpty, hasIdeas, let ideas = a.plan?.followups, !ideas.isEmpty {
                    // Whole questions only: a cut one says nothing.
                    ViewThatFits(in: .horizontal) { chips(ideas.prefix(2)); chips(ideas.prefix(1)); Color.clear.frame(width: 0, height: 0) }
                        .layoutPriority(1).transition(.opacity)
                }
                Button { a.start() } label: {
                    Image(systemName: "arrow.up").font(.system(size: 13, weight: .bold)).foregroundStyle(CubeInk.mark).frame(width: 30, height: 30)
                        .modifier(Pane(radius: 15))
                }
                .buttonStyle(.plain)
                .opacity(a.question.isEmpty ? 0.6 : 1).disabled(a.question.isEmpty)
                .accessibilityLabel(tr("Yuboriş"))
            }
        }
        .animation(.easeOut(duration: 0.2), value: a.question.isEmpty)
        .onChange(of: a.focus) { focused = true }
    }
    private func chips(_ ideas: ArraySlice<String>) -> some View {
        HStack(spacing: 10) {
            ForEach(ideas, id: \.self) { idea in Button { app.assistant.start(idea) } label: { Text(idea).lineLimit(1).fixedSize() }.buttonStyle(QuietButtonStyle()) }
        }
    }
}
