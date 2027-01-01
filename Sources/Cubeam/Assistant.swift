import CubeamCore
import SwiftUI

struct AssistantView: View {
    let model: SectionModel
    let at: CubeLayout
    @Environment(AppModel.self) private var app
    @State private var asking = false
    @State private var isText = false

    var body: some View {
        let a = app.assistant, work = app.work(of: model)
        ZStack {
            Group {
                if let work { CubeWork(model: model, stage: work, at: at) } else {
                    switch a.stage {
                    case .connect: words { ConnectView(width: at.size.width) }
                    // One view, so the question stays where it was written while it is being answered.
                    case .ask, .gather, .waiting: words { AskView(model: model, width: at.size.width) }
                    case .review: ReviewView(at: at, isText: isText)
                    case .plan: if a.hasList { PlanView(model: model, at: at) { asking = true } } else { words { AnswerView(model: model, width: at.size.width) } }
                    }
                }
            }
            .transition(.opacity)
            CubeBar(page: .assistant) {
                if work == nil {
                    if a.stage == .review {
                        if !a.scope.load { CubeWord(title: tr("Mac holatini qöşiş")) { a.widen(load: true) } }
                        if !a.scope.space { CubeWord(title: tr("Disk röyxatlarini qöşiş")) { a.widen(space: true) } }
                        CubeWord(title: isText ? tr("Röyxat bilan köriş") : tr("Aynan matnini köriş")) { isText.toggle() }
                    }
                    if a.stage == .plan { CubeWord(title: tr("Yangi savol")) { a.startOver() } }
                }
            }
        }
        .foregroundStyle(CubeInk.strong)
        .environment(\.isByTheCube, true)
        .animation(.easeInOut(duration: 0.35), value: a.stage)
        .animation(.easeInOut(duration: 0.3), value: work)
        .confirmClean(isPresented: $asking, section: .assistant, isForGood: a.plan?.isForGood ?? false)
        // A folder is shown more easily than written.
        .dropDestination(for: URL.self) { urls, _ in
            guard work == nil, a.stage == .ask || a.stage == .plan, let url = urls.first, url.isFileURL else { return false }
            a.ask(about: url)
            return true
        }
        .onChange(of: a.stage) { isText = false }
        #if DEBUG
        .onChange(of: a.stage) { if a.stage == .review, ProcessInfo.processInfo.environment["CUBEAM_TEXT"] != nil { isText = true } }
        #endif
    }

    /// Beside the cube.
    private func words(@ViewBuilder _ content: () -> some View) -> some View {
        content()
            .frame(width: at.words.width, alignment: .leading)
            .padding(.leading, at.words.left)
            .padding(.top, 34)
            .frame(width: at.size.width, height: at.size.height, alignment: .leading)
    }
}

/// A line under the words instead of a box around them.
struct Underline: View {
    let isOn: Bool
    var body: some View {
        Rectangle().fill(CubeInk.mark).opacity(isOn ? 0.75 : 0.25).frame(height: 1.5)
            .animation(.easeOut(duration: 0.2), value: isOn)
    }
}

struct Trouble: View {
    let text: Phrase
    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            Image(systemName: "exclamationmark.circle").font(.system(size: 12, weight: .semibold))
            Text(text.text).font(.ui(.body, .medium)).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Warn())
        .accessibilityElement(children: .combine)
    }
}

/// Words that do something, with an arrow that comes out under the pointer.
struct ArrowRow: View {
    let text: String
    var symbol = "arrow.right"
    let action: () -> Void
    @State private var hovering = false
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(text).font(.ui(.body, .medium)).lineLimit(1)
                Image(systemName: symbol).font(.system(size: 10, weight: .semibold))
                    .opacity(hovering ? 1 : 0).offset(x: hovering ? 0 : -5)
            }
            .frame(height: 32)
        }
        .buttonStyle(.words)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
    }
}

// MARK: The key

private struct ConnectView: View {
    let width: CGFloat
    @Environment(AppModel.self) private var app
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var a = app.assistant
        VStack(alignment: .leading, spacing: 0) {
            Headline(text: tr("AI kalitini\nulaş"), size: min(42, width * 0.037))
            Text(tr("Murakkab savollar uçun kerak")).font(.ui(.strong)).foregroundStyle(.soft).padding(.top, 10)
            // Known before there is a key, not only before the first question goes out.
            // The same as the privacy page says. Names of files never go.
            Text(tr("AIʼga savol, papka va ilova nomi, hajmi, sanasi va Mac yuklamasi boradi")).font(.ui(.body)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 4)
            HStack(alignment: .firstTextBaseline) {
                Step(number: 1, title: tr("Kalit oliş"), isDone: a.pastedOwner != nil)
                Spacer(minLength: 8)
                Text(tr("bir savol narxi")).font(.ui(.small)).foregroundStyle(.soft)
            }
            .padding(.top, 26)
            VStack(spacing: 0) {
                ForEach(AIProvider.offered) { p in
                    if p != AIProvider.offered.first { Rectangle().fill(CubeInk.soft).opacity(0.18).frame(height: 1).padding(.leading, 46) }
                    ProviderRow(provider: p, isMatch: a.pastedOwner == p)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .modifier(Pane())
            .padding(.top, 10)
            Step(number: 2, title: tr("Kalitni kiritiş")).padding(.top, 24)
            HStack(spacing: 10) {
                Image(systemName: "key").font(.system(size: 13, weight: .medium)).accessibilityHidden(true).foregroundStyle(focused ? AnyShapeStyle(CubeInk.mark) : AnyShapeStyle(.soft)).frame(width: 26)
                SecureField(tr("API kalit"), text: $a.pasted, prompt: .noPrompt)
                    .textFieldStyle(.plain).hint(tr("API kalit"), isShown: a.pasted.isEmpty).font(.ui(.lead)).focused($focused)
                    .disabled(a.isChecking)
                    .onSubmit { a.connect() }
            }
            .padding(.horizontal, 12)
            .frame(height: 44)
            .modifier(Pane())
            .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(CubeInk.mark, lineWidth: 1.5).opacity(focused ? 0.75 : 0) }
            .animation(.easeOut(duration: 0.2), value: focused)
            .padding(.top, 10)
            verdict.padding(.top, 10)
            ButtonRow {
                Button(tr("Bekor qiliş")) { a.leaveConnecting() }.buttonStyle(CubeButtonStyle(isQuiet: true)).keyboardShortcut(.cancelAction)
                Button(a.isChecking ? tr("Tekşirilmoqda") : tr("Ulaş")) { a.connect() }
                    .buttonStyle(CubeButtonStyle())
                    .disabled(a.pastedOwner == nil || a.isChecking)
            }
            .padding(.top, 14)
        }
        .onAppear { focused = true }
        .onChange(of: a.focus) { focused = true }
        // The field gives the keyboard away while the key is checked, and a refused key is replaced right there.
        .onChange(of: a.isChecking) { if !a.isChecking { focused = true } }
        .onDisappear { a.leaveConnecting() }
    }

    /// Says at once whose key it is, before anything leaves the Mac.
    @ViewBuilder private var verdict: some View {
        let a = app.assistant
        Group {
            if let trouble = a.trouble { Trouble(text: trouble) } else {
                switch a.pastedKind {
                case .empty: note(tr("Kalit faqat şu Macʼda saqlanadi"), symbol: "lock")
                case .key(let p) where !p.isOffered, .admin(let p) where !p.isOffered: onlyThese
                case .unknown where AIProvider.offered.count == 1: onlyThese
                case .key(let p):
                    // What it costs and what becomes of the words is said in full before anything is sent.
                    VStack(alignment: .leading, spacing: 4) {
                        note(tr("\(p.name) kaliti aniqlandi."), symbol: "checkmark", isGood: true)
                        note(ProviderRow.terms(p))
                    }
                case .unknown:
                    VStack(alignment: .leading, spacing: 8) {
                        note(tr("Kalit xizmatini tanlang"), symbol: "questionmark.circle")
                        HStack(spacing: 6) {
                            ForEach(AIProvider.offered) { p in
                                Button(p.name) { a.owner = p }
                                    .buttonStyle(QuietButtonStyle())
                                    .overlay { Capsule().strokeBorder(CubeInk.mark, lineWidth: 1.5).opacity(a.owner == p ? 1 : 0) }
                                    .fixedSize()
                            }
                        }
                    }
                case .admin(let p): Trouble(text: "Bu \(p.name) admin kaliti. Savollar uçun oddiy API kalit kerak.")
                case .subscription: Trouble(text: "Bu obuna tokeni. Savollar uçun API kalit kerak.")
                case .broken: note(tr("Kalit tanilmadi. Uni böş joysiz, töliq kiritiş kerak."))
                }
            }
        }
        .frame(minHeight: 34, alignment: .topLeading)
        .animation(.easeOut(duration: 0.2), value: a.pastedKind)
    }
    private var onlyThese: some View {
        let names = AIProvider.offered.map(\.name).joined(separator: ", ")
        return Trouble(text: "Hozirça faqat \(names) kaliti qabul qilinadi.")
    }
    private func note(_ s: String, symbol: String? = nil, isGood: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if let symbol { Image(systemName: symbol).font(.system(size: 11, weight: isGood ? .bold : .medium)) }
            Text(s).font(.ui(.note, isGood ? .semibold : .regular)).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(isGood ? AnyShapeStyle(.primary) : AnyShapeStyle(.soft))
    }
}

private struct Step: View {
    let number: Int, title: String
    var isDone = false
    var body: some View {
        HStack(spacing: 8) {
            Group { if isDone { Image(systemName: "checkmark").font(.system(size: 10, weight: .bold)) } else { Text(verbatim: "\(number)").font(.ui(.small, .semibold)) } }
                .foregroundStyle(.white).frame(width: 20, height: 20).background(Palette.glaze.gradient, in: Circle())
            Text(title).font(.ui(.strong, .semibold))
        }
        .accessibilityElement(children: .combine)
    }
}

/// Opens the page where that company gives out keys.
struct ProviderRow: View {
    let provider: AIProvider
    let isMatch: Bool
    @State private var hovering = false

    var body: some View {
        Button { NSWorkspace.shared.open(provider.keysPage) } label: {
            HStack(spacing: 8) {
                SettingTile(symbol: isMatch ? "key.fill" : "key", isOn: isMatch, size: 26)
                VStack(alignment: .leading, spacing: 1) {
                    Text(provider.name).font(.ui(.body, .semibold))
                    Text(Self.short(provider)).font(.ui(.small)).foregroundStyle(.soft)
                }
                .lineLimit(1).fixedSize()
                Spacer(minLength: 0)
                Text(price).font(.ui(.small, digits: true)).foregroundStyle(.soft).lineLimit(1).fixedSize()
                Image(systemName: "arrow.up.right").font(.system(size: 10, weight: .bold)).foregroundStyle(CubeInk.mark)
                    .offset(x: hovering ? 1 : 0, y: hovering ? -1 : 0)
            }
            .padding(.horizontal, 12)
            .frame(height: 50)
            .background(.primary.opacity(hovering ? 0.045 : 0))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .help(Self.terms(provider))
        .accessibilityLabel("\(provider.name), \(tr("Kalit oliş"))")
        .accessibilityHint(Self.terms(provider))
    }

    private var price: String {
        let all = provider.models.map(\.usual)
        return Format.money(all.min()!, to: all.max()!)
    }
    /// Who pays for a key, in two words.
    static func short(_ p: AIProvider) -> String {
        switch p {
        case .claude: tr("Max obunasida bor")
        case .openai: tr("Alohida tölanadi")
        case .gemini: tr("Bepul tarifi bor")
        }
    }
    static func terms(_ p: AIProvider) -> String {
        switch p {
        case .claude: tr("Max, Ultra va Team obunasida oylik API mablaği bor. Uni claude.ai sozlamalarida yoqiş kerak.")
        case .openai: tr("ChatGPT obunasi API uçun amal qilmaydi. API hisobi alohida töldiriladi.")
        case .gemini: tr("Bepul tarifi bor. Unda yuborilgan maʼlumotdan Google modellarini yaxşilaş uçun foydalaniladi.")
        }
    }
}

// MARK: The question

private struct AskView: View {
    let model: SectionModel
    let width: CGFloat
    @Environment(AppModel.self) private var app
    @FocusState private var focused: Bool

    var body: some View {
        @Bindable var a = app.assistant
        let blank = a.question.allSatisfy(\.isWhitespace), working = a.stage != .ask
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 20)
            if working {
                Text(a.asked).display(.large).lineLimit(5).fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                AnswerComing(model: model).padding(.top, 20)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    TextField(tr("Savol"), text: $a.question, prompt: .noPrompt, axis: .vertical)
                        .textFieldStyle(.plain)
                        .hint(tr("Savolingizni yozing"), isShown: a.question.isEmpty)
                        .display(fitting: blank ? min(42, width * 0.037) : 28)
                        .lineLimit(1...5)
                        .focused($focused)
                        .tint(CubeInk.mark)
                        .onSubmit { a.start() }
                    Underline(isOn: focused)
                }
                if let trouble = a.trouble {
                    Trouble(text: trouble).padding(.top, 14)
                    if a.troubleIsKey { Button(tr("Boşqa kalit kiritiş")) { a.addKey() }.buttonStyle(QuietButtonStyle()).padding(.top, 10) }
                }
                if blank {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Finding.examples, id: \.self) { e in ArrowRow(text: e.text) { a.start(e.text) } }
                    }
                    .padding(.top, 16)
                    .transition(.opacity.animation(.easeOut(duration: 0.2)))
                } else {
                    Button(a.trouble == nil ? tr("Söraş") : tr("Qayta söraş")) { a.start() }
                        .buttonStyle(CubeButtonStyle())
                        .keyboardShortcut(.defaultAction)
                        .padding(.top, 22)
                        .transition(.opacity.animation(.easeOut(duration: 0.2)))
                }
                Group { if a.provider == nil { ConnectLine() } else { ModelLine() } }.padding(.top, 24)
                ForEach(a.resting) { p in RestingLine(provider: p) }
            }
            Spacer(minLength: 20)
        }
        .animation(.spring(duration: 0.45, bounce: 0.06), value: blank)
        .animation(.easeOut(duration: 0.3), value: working)
        .animation(.easeOut(duration: 0.25), value: a.draft)
        .onAppear { focused = true }
        .onChange(of: a.focus) { focused = true }
    }
}

/// Asked before a key leaves the Keychain.
struct PartingKey: ViewModifier {
    @Binding var provider: AIProvider?
    @Environment(AppModel.self) private var app
    func body(content: Content) -> some View {
        content.confirmationDialog(tr("\(provider?.name ?? "") kaliti Keychainʼdan öçiriladi"), isPresented: Binding(get: { provider != nil }, set: { if !$0 { provider = nil } })) {
            Button(tr("Kalitni öçiriş"), role: .destructive) { if let p = provider { app.assistant.forget(p) } }
            Button(tr("Bekor qiliş"), role: .cancel) {}
        } message: { Text(tr("Kalit \(provider?.company ?? "") hisobida amal qilişda davom etadi. Uni bekor qiliş hisob sahifasida bajariladi.")) }
    }
}

/// Without a key almost everything works, so it is only a word at the foot.
private struct ConnectLine: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        HStack(spacing: 6) {
            Text(tr("Murakkab savollar uçun")).font(.ui(.note)).foregroundStyle(.soft)
            Button(tr("AI ulaş")) { app.assistant.addKey() }.buttonStyle(.words).font(.ui(.note, .medium))
        }
        .lineLimit(1)
    }
}

/// A key given before, of an AI that is not used for now. Nothing of theirs stops without a word.
private struct RestingLine: View {
    let provider: AIProvider
    @State private var parting: AIProvider?
    var body: some View {
        HStack(spacing: 6) {
            Text(tr("\(provider.name) vaqtinça işlatilmaydi")).font(.ui(.note)).foregroundStyle(.soft)
            Button(tr("Kalitni öçiriş…")) { parting = provider }.buttonStyle(.words).font(.ui(.note, .medium))
        }
        .lineLimit(1)
        .padding(.top, 8)
        .modifier(PartingKey(provider: $parting))
    }
}

/// Which AI, and what it costs. Everything about the connection is behind it.
private struct ModelLine: View {
    /// The price of this very question, once it is known what goes with it.
    var price: Double?
    @Environment(AppModel.self) private var app
    @State private var hovering = false
    @State private var parting: AIProvider?

    var body: some View {
        let a = app.assistant
        HStack(spacing: 6) {
            Menu {
                ForEach(a.connected) { p in
                    SwiftUI.Section(p.name) {
                        ForEach(p.models) { m in
                            Toggle(isOn: Binding(get: { a.provider == p && a.model == m }, set: { if $0 { a.use(p, m) } })) {
                                Text(tr("\(m.name), bir savol ≈ \(Format.money(m.usual))"))
                            }
                        }
                    }
                }
                Divider()
                Toggle(tr("Keyingi savollarni tasdiqsiz yuboriş"), isOn: Binding(get: { a.goesUnasked }, set: { a.goesUnasked = $0 }))
                Button(tr("Kalit qöşiş…")) { a.addKey() }
                ForEach(a.connected) { p in Button(tr("\(p.name) kalitini öçiriş…"), role: .destructive) { parting = p } }
            } label: {
                HStack(spacing: 5) {
                    Text([a.provider?.name, a.model.name].compactMap(\.self).joined(separator: " ")).font(.ui(.note, .medium))
                    Image(systemName: "chevron.down").font(.system(size: 8, weight: .bold))
                }
                .foregroundStyle(hovering ? AnyShapeStyle(.primary) : AnyShapeStyle(.soft))
                .contentShape(Rectangle())
            }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
            .onHover { hovering = $0 }
            Text(cost).font(.ui(.note, digits: true)).foregroundStyle(.soft).lineLimit(1)
        }
        .modifier(PartingKey(provider: $parting))
    }

    private var cost: String {
        let a = app.assistant, spent = a.spending.total(), one = Format.money(price ?? a.model.usual)
        return spent > 0 ? tr("≈ \(one) · bu oy \(Format.money(spent))") : tr("bir savol ≈ \(one)")
    }
}

/// From sending to the last word: the answer grows where the examples were.
private struct AnswerComing: View {
    let model: SectionModel
    @Environment(AppModel.self) private var app

    var body: some View {
        let a = app.assistant, d = a.draft
        VStack(alignment: .leading, spacing: 0) {
            // By arithmetic alone it is known at once what this will take.
            if let aim = a.aim { RoomLine(goal: aim, free: app.disk?.free ?? 0).frame(maxWidth: 440).padding(.bottom, 24) }
            if a.stage == .gather {
                status(model.phase == .scanning ? app.survey?.line ?? (a.aim == nil ? tr("Mac tekşirilmoqda") : tr("Keraksiz fayllar izlanmoqda")) : tr("Ölçanmoqda"))
                if model.phase == .scanning {
                    CubeFigure(Format.size(model.progress.bytesFound)).padding(.top, 8)
                }
            } else if d.answer.isEmpty, d.headline.isEmpty {
                TimelineView(.periodic(from: a.began, by: 1)) { t in
                    let s = Int(t.date.timeIntervalSince(a.began))
                    status(s < 4 ? tr("\(a.provider?.name ?? "") javob tayyorlamoqda") : tr("\(a.provider?.name ?? "") javob tayyorlamoqda, \(s) soniya"))
                }
                .transition(.asymmetric(insertion: .opacity, removal: .identity))
            } else {
                // New words just appear. Faded in, each piece would show the old and the new text on top of each other.
                if !d.headline.isEmpty { Text(d.headline).display(.medium).fixedSize(horizontal: false, vertical: true).transaction { $0.animation = nil }.geometryGroup().padding(.bottom, 10) }
                Text(d.answer).font(.ui(.lead)).lineSpacing(5).fixedSize(horizontal: false, vertical: true)
                    .transaction { $0.animation = nil }
                    .geometryGroup()
                VStack(alignment: .leading, spacing: 9) {
                    ForEach(Array(d.titles.enumerated()), id: \.offset) { _, title in
                        HStack(alignment: .firstTextBaseline, spacing: 10) {
                            RoundedRectangle(cornerRadius: 1).fill(CubeInk.mark).frame(width: 10, height: 2).offset(y: -4)
                            Text(title).font(.ui(.body, .medium)).lineLimit(2).transaction { $0.animation = nil }.geometryGroup()
                        }
                        .transition(.opacity.combined(with: .offset(y: 8)))
                    }
                }
                .padding(.top, 18)
            }
            Button(tr("Töxtatiş")) { a.stop() }
                .buttonStyle(CubeSideStyle()).keyboardShortcut(.cancelAction).padding(.top, 24)
        }
        .animation(.easeOut(duration: 0.25), value: d)
    }
    private func status(_ s: String) -> some View {
        Text(s).font(.ui(.strong, digits: true)).foregroundStyle(.soft).contentTransition(.numericText())
            .transition(.asymmetric(insertion: .opacity, removal: .identity))
    }
}

// MARK: What will be sent

private struct ReviewView: View {
    let at: CubeLayout
    let isText: Bool
    @Environment(AppModel.self) private var app

    var body: some View {
        let a = app.assistant, going = a.going.count, list = at.list, top = at.title + 48
        // Words stand on both sides of the button here, so the rows end above it.
        let bottom = at.button - 66
        return ZStack {
            CubeHeading(text: tr("\(a.provider?.name ?? "") xizmatiga \(going) ta qator yuboriladi")) {
                Text(a.fresh > 0 ? tr("\(a.fresh) ta yangi qator qöşildi. Yuborilmaydiganlarini belgidan çiqaring.")
                     : tr("Papka va ilovalarning nomi, hajmi va sanasi yuboriladi. Fayl nomlari va mazmuni yuborilmaydi."))
            }
            .animation(.snappy(duration: 0.25), value: going)
            .frame(width: at.size.width - 150)
            .position(x: at.middle, y: at.title)
            ScrollView {
                Group {
                    if isText { ExactText() } else {
                        LazyVStack(spacing: 0) {
                            ForEach(a.topics, id: \.topic) { t in
                                TopicHeader(topic: t.topic, rows: t.rows)
                                ForEach(t.rows) { FactRow(row: $0) }.padding(.leading, 20)
                            }
                        }
                    }
                }
                .padding(.bottom, 30)
            }
            .mask(ListFade(foot: 30))
            .frame(width: at.size.width - list.left - list.right, height: bottom - top)
            .position(x: (at.size.width + list.left - list.right) / 2, y: (bottom + top) / 2)
            StandingYes().position(x: at.middle, y: at.button - 44)
            CubeButtons(at: at) { Button(tr("Bekor qiliş")) { a.stop() }.keyboardShortcut(.cancelAction) } main: { Button(tr("Yuboriş")) { a.send() }.keyboardShortcut(.defaultAction) } right: {}
            // The model stands left of both, where the row can be no wider than the two at their widest.
            ModelLine(price: a.estimate).frame(width: max(0, at.middle - CubeButtonStyle.width - 40), alignment: .trailing)
                .position(x: (at.middle - CubeButtonStyle.width - 40) / 2 + 12, y: at.button)
        }
    }
}

/// Off until they turn it on. Then the next questions go straight to the AI, without what was taken out here.
private struct StandingYes: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let a = app.assistant
        Button { a.goesUnasked.toggle() } label: {
            HStack(spacing: 9) {
                Tick(isOn: a.goesUnasked)
                Text(tr("Keyingi savollarni tasdiqsiz yuboriş")).font(.ui(.body)).foregroundStyle(.soft)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .tickBox(tr("Keyingi savollarni tasdiqsiz yuboriş"), isOn: a.goesUnasked) { a.goesUnasked.toggle() }
    }
}

private struct TopicHeader: View {
    let topic: MacFacts.Topic
    let rows: [MacFacts.Row]
    @Environment(AppModel.self) private var app
    var body: some View {
        let on = rows.count(where: app.assistant.goes)
        Button { app.assistant.toggle(rows) } label: {
            HStack(spacing: 13) {
                Tick(isOn: on > 0, isMixed: on < rows.count)
                Text(Self.title(topic)).font(.ui(.body, .semibold))
                Text(on == rows.count ? tr("\(on) ta") : tr("\(rows.count) tadan \(on) tasi")).font(.ui(.note, digits: true)).foregroundStyle(.soft)
                Spacer()
            }
            .padding(.horizontal, 20)
            .frame(height: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .tickRow(on == 0 ? false : on == rows.count ? true : nil) { app.assistant.toggle(rows) }
    }
    static func title(_ t: MacFacts.Topic) -> String {
        switch t {
        case .disk: tr("Disk")
        case .asked: tr("Savolda tilga olingan")
        case .holders: tr("Diskda egallangan joy")
        case .agents: Section.agents.title
        case .developer: Section.developer.title
        case .junk: Section.junk.title
        case .large: Section.large.title
        case .apps: Section.apps.title
        case .copies: Section.copies.title
        case .map: tr("Papkalar hajmi")
        case .load: tr("Mac holati")
        }
    }
}

private struct FactRow: View {
    let row: MacFacts.Row
    @Environment(AppModel.self) private var app
    @State private var hovering = false
    var body: some View {
        let on = app.assistant.goes(row)
        HStack(spacing: 13) {
            Tick(isOn: on)
            Text(row.label.text).font(.ui(.body, .medium)).lineLimit(1).truncationMode(.middle)
            if let place = row.place { Text(place).font(.ui(.note)).foregroundStyle(.soft).lineLimit(1).truncationMode(.middle) }
            Spacer(minLength: 12)
            if let ago = Format.ago(row.used) { Text(ago).font(.ui(.note)).foregroundStyle(.soft).fixedSize() }
            if let size = row.size {
                Text(row.isMemory ? Format.memory(size) : Format.size(size)).font(.ui(.note, .medium, digits: true)).frame(width: 72, alignment: .trailing)
            }
        }
        .opacity(on ? 1 : 0.45)
        .padding(.horizontal, 12)
        .frame(height: 34)
        .contentShape(Rectangle())
        .modifier(RowBackground(hovering: hovering))
        .onHover { hovering = $0 }
        .onTapGesture { app.assistant.toggle([row]) }
        .accessibilityElement(children: .combine)
        .tickRow(on) { app.assistant.toggle([row]) }
    }
}

/// Letter for letter what goes out, the standing instructions included.
private struct ExactText: View {
    @Environment(AppModel.self) private var app
    var body: some View {
        let ask = app.assistant.ask
        VStack(alignment: .leading, spacing: 10) {
            Text(ask.message).textSelection(.enabled)
            Rectangle().fill(CubeInk.soft).opacity(0.18).frame(height: 1).padding(.vertical, 8)
            Text(tr("Har savolga qöşiladigan yöriqnoma")).font(.ui(.note, .semibold))
            Text(ask.rules).textSelection(.enabled).foregroundStyle(.soft)
        }
        .font(.ui(.note)).lineSpacing(4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
    }
}
