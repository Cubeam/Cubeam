import CubeamCore
import SwiftUI

/// The page of a new version: who asked for what stands under the cube, and the cube acts out their jokes. The same page shows the download, the check and the last turn before the restart.
struct UpdatePage: View {
    let at: CubeLayout
    @Environment(Updates.self) private var updates
    /// The row under the pointer or the keys.
    @State private var held: Int?
    @State private var isKeyed = false
    @State private var height: CGFloat = 0
    /// "Bekor qiliş" comes up where "Yangilaş" was, and a second press must not reach it.
    @State private var isReady = true
    @FocusState private var hasKeys: Bool

    var body: some View {
        let stage = updates.stage, place = UpdatePlace(at), hasList = hasList
        ZStack {
            VStack(spacing: UpdatePlace.gap) {
                heading(stage).font(.ui(fitting: at.isSmall ? 34 : 40, .light, digits: true)).foregroundStyle(CubeInk.strong)
                    .lineLimit(1).minimumScaleFactor(0.6).frame(height: place.title)
                    .accessibilityAddTraits(.isHeader)
                line(stage).font(.ui(.strong, digits: true)).foregroundStyle(CubeInk.soft)
                    .lineLimit(1).minimumScaleFactor(0.8).frame(height: UpdatePlace.line)
            }
            .id(stage.act)
            .transition(.opacity)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(stage == .downloading ? .updatesFrequently : [])
            .frame(width: at.size.width - 48)
            .position(x: at.middle, y: place.top + place.head / 2)
            if hasList {
                NewsList(lines: updates.lines, lit: updates.news.lit, keyed: isKeyed && hasKeys ? held : nil, room: at.size.width - 48, row: place.row(updates.lines.count),
                         hold: { n, isOver in if isOver { hold(n) } else if held == n, !isKeyed { hold(nil) } }, press: updates.news.press)
                    .frame(maxHeight: place.list)
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, place.bottom)
                    .transition(.opacity)
            }
            ButtonRow { buttons(stage) }.position(x: at.middle, y: at.button)
        }
        .animation(.easeOut(duration: 0.25), value: stage)
        .onChange(of: hasList && height == 0 ? nil : place.cube(list: hasList ? height : 0), initial: true) { if let room = $1 { updates.news.stand(room) } }
        .onChange(of: stage) { _, new in
            (held, isKeyed) = (nil, false)
            guard new == .downloading else { return isReady = true }
            isReady = false
            Task { try? await Task.sleep(for: .seconds(0.5)); isReady = true }
        }
        .showsFocus()
        .focusable()
        .focusEffectDisabled()
        .focused($hasKeys)
        .onKeyPress(keys: [.downArrow, .rightArrow], phases: [.down, .repeat]) { _ in walk(1) }
        .onKeyPress(keys: [.upArrow, .leftArrow], phases: [.down, .repeat]) { _ in walk(-1) }
        .onKeyPress(.space) {
            guard isKeyed, let held else { return .ignored }
            updates.news.press(held)
            return .handled
        }
        .onAppear { hasKeys = true }
        .environment(\.isByTheCube, true)
    }

    /// The news stay to be read until the restart.
    private var hasList: Bool { ![.idle, .checking, .upToDate].contains(updates.stage) && !updates.lines.isEmpty }

    private func hold(_ n: Int?) {
        (held, isKeyed) = (n, false)
        updates.news.hold(n)
    }
    private func walk(_ step: Int) -> KeyPress.Result {
        let count = updates.lines.count { $0.who != nil }
        guard count > 0, updates.stage == .available else { return .ignored }
        let next = (isKeyed ? held : nil).map { ($0 + step + count) % count } ?? (step > 0 ? 0 : count - 1)
        (held, isKeyed) = (next, true)
        updates.news.hold(next)
        Spoken.say(updates.lines[next].spoken)
        return .handled
    }

    // MARK: Words

    @ViewBuilder private func heading(_ stage: Updates.Stage) -> some View {
        switch stage {
        case .idle, .checking: Text(tr("Yangi versiya qidirilmoqda"))
        case .upToDate: Text(tr("Eng yangi versiya örnatilgan"))
        case .available: Text(tr("Cubeam \(updates.version)"))
        // Bytes come without a word, so they are looked at.
        case .downloading: TimelineView(.periodic(from: .now, by: 0.2)) { _ in
            let p = Format.progress(updates.pace.received, of: updates.pace.total)
            Text(p.done + " " + p.rest)
        }
        case .verifying: Text(tr("Fayl tekşirilmoqda"))
        case .waiting: Text(tr("Tozalaş tugaşi kutilmoqda"))
        case .installing: Text(tr("Örnatilmoqda"))
        case .failed(let t): Text(t.title)
        }
    }
    @ViewBuilder private func line(_ stage: Updates.Stage) -> some View {
        switch stage {
        case .idle, .checking, .verifying: Text(" ").accessibilityHidden(true)
        case .upToDate: Text(tr("Cubeam \(Updates.current)"))
        case .available: Text(updates.size > 0 ? tr("Hozirgi versiya \(Updates.current). Hajmi \(Format.size(updates.size))") : tr("Hozirgi versiya \(Updates.current)"))
        case .downloading: TimelineView(.periodic(from: .now, by: 0.2)) { _ in Text(Self.pace(updates.pace, at: Updates.now)) }
        case .waiting: Text(tr("Yangi versiya tozalaşdan keyin avtomatik örnatiladi"))
        case .installing: Text(tr("Dastur avtomatik qayta işga tuşadi"))
        case .failed(let t): Text(t.why)
        }
    }
    /// "Yuklanmoqda, 5,2 MB/s, 3 soniya qoldi"
    static func pace(_ pace: DownloadPace, at now: TimeInterval) -> String {
        if pace.isSilent(at: now) { return tr("Internetdan javob kutilmoqda") }
        if pace.received == 0 { return tr("Ulanmoqda") }
        let rate = pace.speed(at: now).map(Format.rate).map { "\($0.number)\u{00A0}\($0.unit)" }
        let left = pace.secondsLeft(at: now).map { $0 < 60 ? tr("\($0) soniya qoldi") : tr("\(Int((Double($0) / 60).rounded(.up))) daqiqa qoldi") }
        return [tr("Yuklanmoqda"), rate, left].compactMap(\.self).joined(separator: ", ")
    }

    @ViewBuilder private func buttons(_ stage: Updates.Stage) -> some View {
        let quiet = CubeButtonStyle(isQuiet: true)
        switch stage {
        case .available:
            Button(tr("Keyinroq")) { updates.close() }.buttonStyle(quiet).keyboardShortcut(.cancelAction)
            Button(tr("Yangilaş")) { updates.install() }.buttonStyle(CubeButtonStyle()).keyboardShortcut(.defaultAction)
        case .failed(let t) where t.canRetry:
            Button(tr("Keyinroq")) { updates.close() }.buttonStyle(quiet).keyboardShortcut(.cancelAction)
            Button(tr("Qayta uriniş")) { updates.retry() }.buttonStyle(CubeButtonStyle()).keyboardShortcut(.defaultAction)
        case .idle, .checking, .downloading:
            Button(tr("Bekor qiliş")) { updates.cancel() }.buttonStyle(quiet).keyboardShortcut(.cancelAction).allowsHitTesting(isReady)
        case .upToDate, .waiting, .failed:
            Button(tr("Yopiş")) { updates.close() }.buttonStyle(quiet).keyboardShortcut(.cancelAction)
        case .verifying, .installing: EmptyView()
        }
    }
}

/// Where everything stands on the page. The cube takes what the words above it and the list below it leave.
struct UpdatePlace {
    static let gap: CGFloat = 4, line: CGFloat = 22
    let at: CubeLayout
    init(_ at: CubeLayout) { self.at = at }

    var top: CGFloat { at.isSmall ? 32 : 36 }
    var title: CGFloat { at.isSmall ? 39 : 46 }
    var head: CGFloat { title + Self.gap + Self.line }
    /// From the lower edge of the window to the list, past the buttons.
    var bottom: CGFloat { at.isSmall ? 80 : 98 }
    /// The most the list may take. After that it scrolls, and the cube keeps its 150 points.
    var list: CGFloat { max(60, at.size.height - 112 - 150 - bottom) }
    func row(_ count: Int) -> CGFloat { count < 4 ? 40 : at.isSmall ? 31 : 34 }

    func cube(list height: CGFloat) -> CubeNews.Room {
        let high = top + title + Self.gap + 24, low = at.size.height - (height > 0 ? bottom + height : 110), room = max(60, low - high)
        return .init(middle: high + room / 2 + (room > 330 ? 0 : 2), tall: min(room * (room > 330 ? 0.74 : 0.84), 340))
    }
}

/// What has changed at the left, the sign in the middle, and at the right who asked for it. Lines nobody is named in stand below, alone in the middle.
private struct NewsList: View {
    let lines: [NewsLine]
    let lit: Int?, keyed: Int?
    /// How wide it may get, and how high a row is.
    let room: CGFloat, row: CGFloat
    let hold: (Int, Bool) -> Void
    let press: (Int) -> Void

    var body: some View {
        let half = half
        ScrollView {
            VStack(spacing: 0) {
                ForEach(lines.indices, id: \.self) { n in
                    if let who = lines[n].who { named(n, who, half) } else {
                        Text(lines[n].fact).font(.ui(.lead, .medium)).foregroundStyle(CubeInk.strong).multilineTextAlignment(.center)
                            .padding(.horizontal, 24).padding(.vertical, 4).frame(minHeight: row)
                            .padding(.top, n > 0 && lines[n - 1].who != nil ? 6 : 0)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.never)
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: half > 0 ? 2 * half + Self.middle : room)
    }

    private static let middle: CGFloat = 60
    /// Both sides are as wide as the longest words of either, so the signs stand in the middle of the window.
    private var half: CGFloat {
        func width(_ s: String, _ weight: NSFont.Weight) -> CGFloat { (s as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: TextSize.lead.rawValue, weight: weight)]).width }
        let widest = lines.compactMap { l in l.who.map { max(width(l.fact, .medium), width($0.name + " ", .semibold) + width($0.joke, .regular)) } }.max() ?? 0
        return widest > 0 ? min(((room - Self.middle) / 2).rounded(.down), (widest + 24).rounded(.up)) : 0
    }

    private func named(_ n: Int, _ who: NewsLine.Who, _ half: CGFloat) -> some View {
        HStack(spacing: 0) {
            Text(lines[n].fact).font(.ui(.lead, .medium)).foregroundStyle(CubeInk.strong).multilineTextAlignment(.trailing)
                .frame(width: half, alignment: .trailing)
            Image(systemName: who.act.symbol).font(.system(size: 17)).foregroundStyle(CubeInk.mark)
                .scaleEffect(lit == n ? 1.22 : 1)
                .animation(.spring(duration: 0.35, bounce: 0.45), value: lit == n)
                .frame(width: Self.middle)
            (Text(who.name).font(.ui(.lead, .semibold)) + Text(who.joke.isEmpty ? "" : " " + who.joke).font(.ui(.lead))).foregroundStyle(CubeInk.mark).multilineTextAlignment(.leading)
                .frame(width: half, alignment: .leading)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.vertical, 4)
        .frame(minHeight: row)
        .background { RoundedRectangle(cornerRadius: 12, style: .continuous).fill(LitRow()).opacity(lit == n ? 1 : 0) }
        .overlay { if keyed == n { RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(CubeInk.mark, lineWidth: 2) } }
        .animation(.easeOut(duration: 0.2), value: lit == n)
        .contentShape(Rectangle())
        .onHover { hold(n, $0) }
        .onTapGesture { press(n) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lines[n].spoken)
    }
}

private struct LitRow: ShapeStyle {
    func resolve(in e: EnvironmentValues) -> Color { e.colorScheme == .dark ? Color([0.549, 0.686, 1]).opacity(0.13) : .white.opacity(0.42) }
}

private extension NewsAct {
    var symbol: String {
        switch self {
        case .caught: "lifepreserver"
        case .waits: "hourglass"
        case .presses: "hand.tap"
        case .seeks: "location.north.circle"
        case .home: "house"
        case .calls: "megaphone"
        case .finds: "magnifyingglass"
        case .dashes: "bolt"
        case .idea: "lightbulb"
        }
    }
}
