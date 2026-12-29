import AppKit
import CubeamCore
import SwiftUI

/// The second half of the page of projects: what goes on without anybody, or comes back by itself. What needs a look stands first, and an empty part has no heading.
struct BackgroundPage: View {
    @Environment(BarModel.self) private var model
    var body: some View {
        let b = model.background, lost = b.rows(.lost), failing = b.rows(.failing), own = b.rows(.own)
        let open = b.now.open
        VStack(alignment: .leading, spacing: 0) {
            if !lost.isEmpty {
                BackHead(tr("Skripti topilmadi"), isFirst: true)
                LaunchRows(rows: lost, part: .lost)
                LostButton(files: b.now.lost)
            }
            if !failing.isEmpty {
                BackHead(tr("Xato bilan tugayapti"), isFirst: lost.isEmpty)
                LaunchRows(rows: failing, part: .failing)
            }
            if !open.isEmpty {
                BackHead(tr("Oçiq qolgan"), isFirst: lost.isEmpty && failing.isEmpty)
                ForEach(open) { OpenRow(open: $0) }
            }
            if !own.isEmpty {
                BackHead(tr("Özi işga tuşadi"), isFirst: lost.isEmpty && failing.isEmpty && open.isEmpty)
                LaunchRows(rows: own, part: .own)
            }
        }
        // Rows are a little wider than the page's text, so that the ground of an open one has air around it.
        .padding(.horizontal, -8)
    }
}

/// What one line of a list stands for.
enum BackLine: Identifiable {
    case one(Launcher), many(LaunchGroup), gone(BackgroundModel.Gone)
    var id: String { switch self { case .one(let l): l.id; case .many(let g): g.id; case .gone(let g): g.id } }
}
extension BackgroundModel {
    func rows(_ part: Part) -> [BackLine] {
        let own: [BackLine] = switch part {
        case .lost: now.lost.map { .one($0) }
        case .failing: now.failing.map { .one($0) }
        case .own: now.own.map { row -> BackLine in switch row { case .one(let l): .one(l); case .many(let g): .many(g) } }
        }
        let groups = Set(now.own.map(\.id))
        return Self.with(gone.filter { g in g.part == part && !(g.group.map(groups.contains) ?? false) }, own)
    }
    func rows(of g: LaunchGroup) -> [BackLine] { Self.with(gone.filter { $0.group == g.id }, g.members.map { .one($0) }) }
    /// What was taken away stands where it stood.
    private static func with(_ gone: [Gone], _ rows: [BackLine]) -> [BackLine] {
        var out = rows
        for g in gone.sorted(by: { $0.at < $1.at }) { out.insert(.gone(g), at: min(g.at, out.count)) }
        return out
    }
}

// MARK: Parts

private struct BackHead: View {
    let title: String, isFirst: Bool
    init(_ title: String, isFirst: Bool) { self.title = title; self.isFirst = isFirst }
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !isFirst { Rule() }
            Text(title).font(.panelText).paint(.soft).line().padding(.horizontal, 8).accessibilityAddTraits(.isHeader)
        }
        .padding(.top, isFirst ? 12 : 8).padding(.bottom, 4)
    }
}

/// A row that opens in place. Its name, what it is, a figure at the right, and a cross that asks first.
private struct BackRow<Icon: View, More: View>: View {
    let row: String, name: String, line: String
    var port = "", value = "", age = "", cross = ""
    @ViewBuilder let icon: () -> Icon
    @ViewBuilder let more: () -> More
    @Environment(BarModel.self) private var model
    @State private var hovering = false
    var body: some View {
        let isOpen = model.background.opened == row
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                Button { model.background.toggle(row) } label: {
                    HStack(spacing: 10) {
                        icon().frame(width: 20, height: 20)
                        VStack(alignment: .leading, spacing: 0) {
                            HStack(spacing: 4) {
                                Text(name).font(.panelStrong).paint(.text).truncationMode(.middle).line()
                                if !port.isEmpty { Text(port).font(.panelText).paint(.soft).fixedSize() }
                            }
                            Text(line).font(.panelText).paint(.soft).truncationMode(.middle).line()
                        }
                        Spacer(minLength: 0)
                        if !value.isEmpty {
                            VStack(alignment: .trailing, spacing: 0) {
                                Text(value).font(.panelStrong).paint(.text).line()
                                Text(age).font(.panelText).paint(.soft).line()
                            }
                            .fixedSize()
                        }
                    }
                    .frame(height: 46).contentShape(Rectangle())
                }
                .buttonStyle(.plain).accessibilityValue(isOpen ? tr("oçiq") : "")
                .place("open-row-" + row, corner: 10, gap: 1) { model.background.toggle(row) }
                if !cross.isEmpty { SignButton(sign: "xmark", title: cross, id: row) { model.asked = row } }
            }
            .padding(.leading, 8).padding(.trailing, 4)
            if isOpen { more() }
        }
        .background(isOpen || hovering ? AnyShapeStyle(Ink.cell) : AnyShapeStyle(.clear), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .pointed($hovering)
    }
}

/// The question in the place of the row, with two buttons of one size.
private struct BackQuestion: View {
    let title: String, line: String, yes: String
    let run: @MainActor () -> Void
    @Environment(BarModel.self) private var model
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.panelStrong).paint(.text).minimumScaleFactor(0.8).truncationMode(.middle).line()
                Text(line).font(.panelText).paint(.soft).minimumScaleFactor(0.8).line()
            }
            HStack(spacing: 6) {
                button(tr("Qoldiriş"), "ask-no", isQuiet: true) { model.asked = nil }
                button(yes, "ask-yes") { model.asked = nil; run() }
            }
        }
        .padding(.horizontal, 12).padding(.top, 10).padding(.bottom, 12)
        .background(Ink.cell, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.vertical, 4)
    }
    private func button(_ title: String, _ id: String, isQuiet: Bool = false, _ run: @escaping @MainActor () -> Void) -> some View {
        Button(title, action: run).buttonStyle(PanelButton(isQuiet: isQuiet)).place(id, corner: 11, gap: 1, run: run)
    }
}

/// "Papkasi  …/vr-preview  ⌸": what is known of a row, one fact a line.
private struct BackFacts: View {
    struct Fact: Identifiable {
        var id: String { name }
        let name: String, value: String
        var isLow = false, sign = "", word = "", hint = ""
        var run: (@MainActor () -> Void)?
    }
    let row: String, all: [Fact]
    var body: some View {
        VStack(spacing: 2) {
            ForEach(all) { f in
                HStack(spacing: 4) {
                    Text(f.name).font(.panelText).paint(.soft).minimumScaleFactor(0.8).line().frame(width: 76, alignment: .leading)
                    Text(f.value).font(.panelText).paint(f.isLow ? .lowText : .text).minimumScaleFactor(0.9).truncationMode(.head).line()
                    Spacer(minLength: 0)
                    if let run = f.run {
                        if f.word.isEmpty { SignButton(sign: f.sign, title: f.hint, id: row + "-" + f.sign, box: 26, run: run).padding(.trailing, -4) } else { WordButton(title: f.word, id: row + "-" + f.word, run: run) }
                    }
                }
                .frame(height: 26)
            }
        }
        .padding(.leading, 38).padding(.trailing, 8).padding(.top, 2).padding(.bottom, 10)
    }

    @MainActor static func folder(_ path: String?) -> [Fact] {
        guard let path else { return [] }
        let show: @MainActor () -> Void = { NSWorkspace.shared.activateFileViewerSelecting([URL(filePath: path)]) }
        return [Fact(name: tr("Papkasi"), value: BackText.tail(path), sign: "folder", hint: tr("Finderʼda körsatiş"), run: FileManager.default.fileExists(atPath: path) ? show : nil)]
    }
}

// MARK: What macOS starts

private struct LaunchRows: View {
    let rows: [BackLine], part: BackgroundModel.Part
    var body: some View {
        ForEach(Array(rows.enumerated()), id: \.element.id) { i, r in
            switch r {
            case .one(let l): LaunchLine(launcher: l, part: part, at: i)
            case .many(let g): GroupLine(group: g, at: i)
            case .gone(let g): GoneLine(gone: g)
            }
        }
    }
}

private struct LaunchLine: View {
    let launcher: Launcher, part: BackgroundModel.Part, at: Int
    @Environment(BarModel.self) private var model
    var body: some View {
        let l = launcher, row = BarModel.row(l)
        if let a = model.attempts[row] {
            AttemptRow(row: row, attempt: a, name: l.name, height: 46) { BackSign(l.sign, isLow: part == .failing) }.padding(.horizontal, 8)
        } else if model.asked == row {
            BackQuestion(title: tr("\(l.name) olib taşlansinmi?"), line: BackText.loss(l), yes: tr("Olib taşlaş")) { model.takeAway([l], name: l.name, row: row, part: part, at: at) }
        } else {
            // Those without a script have one button together.
            BackRow(row: row, name: l.name, line: BackText.line(l), cross: part == .lost ? "" : tr("\(l.name)ʼni olib taşlaş")) { BackSign(l.sign, isLow: part == .failing) } more: { BackFacts(row: row, all: facts(l)) }
        }
    }
    private func facts(_ l: Launcher) -> [BackFacts.Fact] {
        var out = BackFacts.folder(l.folder)
        if let d = l.file.added { out.append(.init(name: tr("Qöşilgan"), value: BackText.day(d))) }
        if l.disk == nil, !l.isLost { out.append(.init(name: tr("Işlaşi"), value: BarText.capital(BackText.when(l)))) }
        if let code = l.failure {
            var show: (@MainActor () -> Void)?
            if let log = l.file.log, FileManager.default.fileExists(atPath: log) { show = { BackText.open(log: URL(filePath: log)) } }
            out.append(.init(name: tr("Oxirgi işi"), value: tr("Xato, kod \(code)"), isLow: true, word: tr("Yozuvi"), run: show))
        }
        return out
    }
}

private struct GroupLine: View {
    let group: LaunchGroup, at: Int
    @Environment(BarModel.self) private var model
    var body: some View {
        let g = group, row = BarModel.row(g)
        if let a = model.attempts[row] { AttemptRow(row: row, attempt: a, name: g.name, height: 46) { BackSign(.server) }.padding(.horizontal, 8) } else if model.asked == row {
            BackQuestion(title: tr("\(g.name): \(g.members.count) tasi olib taşlansinmi?"), line: tr("Skriptlar joyida qoladi"), yes: tr("Olib taşlaş")) { model.takeAway(g.members, name: g.name, row: row, part: .own, at: at) }
        } else {
            BackRow(row: row, name: g.name, line: BackText.line(g), cross: tr("\(g.name)ʼni olib taşlaş")) { BackSign(.server) } more: {
                VStack(spacing: 0) {
                    ForEach(Array(model.background.rows(of: g).enumerated()), id: \.element.id) { i, r in
                        switch r {
                        case .one(let l): MemberLine(launcher: l, group: g.id, at: i)
                        case .gone(let gone): GoneLine(gone: gone, isMember: true)
                        case .many: EmptyView()
                        }
                    }
                }
                .padding(.bottom, 6)
            }
        }
    }
}
/// One of a project, on the ground of its open row.
private struct MemberLine: View {
    let launcher: Launcher, group: String, at: Int
    @Environment(BarModel.self) private var model
    var body: some View {
        let l = launcher, row = BarModel.row(l)
        if let a = model.attempts[row] { AttemptRow(row: row, attempt: a, name: l.name, height: 32, air: 5) { EmptyView() }.padding(.leading, 38).padding(.trailing, 8) } else if model.asked == row {
            BackQuestion(title: tr("\(l.name) olib taşlansinmi?"), line: BackText.loss(l), yes: tr("Olib taşlaş")) { model.takeAway([l], name: l.name, row: row, part: .own, at: at, group: group) }
        } else {
            HStack(spacing: 8) {
                Text(l.name).font(.panelText).paint(.text).truncationMode(.middle).line()
                Spacer(minLength: 0)
                Text(BackText.when(l, isMember: true)).font(.panelText).paint(.soft).line().fixedSize()
                SignButton(sign: "xmark", title: tr("\(l.name)ʼni olib taşlaş"), id: row) { model.asked = row }
            }
            .frame(height: 32).padding(.leading, 38).padding(.trailing, 4)
        }
    }
}
/// It has gone to the Trash, and comes back with one press.
private struct GoneLine: View {
    let gone: BackgroundModel.Gone
    var isMember = false
    @Environment(BarModel.self) private var model
    var body: some View {
        let g = gone
        if let a = model.attempts[g.id] {
            if isMember { AttemptRow(row: g.id, attempt: a, name: g.name, height: 32, air: 5) { EmptyView() }.padding(.leading, 38).padding(.trailing, 8) } else { AttemptRow(row: g.id, attempt: a, name: g.name, height: 46) { BackSign(g.sign) }.padding(.horizontal, 8) }
        } else {
            HStack(spacing: 10) {
                if !isMember { BackSign(g.sign).frame(width: 20, height: 20) }
                VStack(alignment: .leading, spacing: 0) {
                    Text(g.name).font(isMember ? .panelText : .panelStrong).paint(.soft).truncationMode(.middle).line()
                    if !isMember { Text(tr("Olib taşlandi")).font(.panelText).paint(.soft).line() }
                }
                Spacer(minLength: 0)
                WordButton(title: tr("Qaytariş"), id: g.id) { model.putBack(g) }
            }
            .frame(height: isMember ? 32 : 46).padding(.leading, isMember ? 38 : 8).padding(.trailing, 8)
        }
    }
}
/// The one button for all whose script is not there: nothing is lost with them, and each can come back, so nothing is asked.
private struct LostButton: View {
    let files: [Launcher]
    @Environment(BarModel.self) private var model
    var body: some View {
        let row = BarModel.lostRow, a = model.attempts[row]
        if let a, a.stage != .waits { AttemptRow(row: row, attempt: a, name: "", height: 46) { EmptyView() }.padding(.horizontal, 8) } else if !files.isEmpty {
            let run: @MainActor () -> Void = { model.takeAway(files, name: files.count == 1 ? files[0].name : "", row: row, part: .lost, at: 0, isEach: true) }
            Button(a?.title ?? (files.count > 1 ? tr("\(files.count) tasini olib taşlaş") : tr("Olib taşlaş")), action: run)
                .buttonStyle(PanelButton(isQuiet: true, isOnGround: true)).disabled(a != nil)
                .place(row, corner: 11, gap: 1, run: a == nil ? run : nil)
                .padding(.horizontal, 8).padding(.top, 6).padding(.bottom, 4)
        }
    }
}

/// Amber only where something fails.
private struct BackSign: View {
    let sign: Launcher.Sign, isLow: Bool
    init(_ sign: Launcher.Sign, isLow: Bool = false) { self.sign = sign; self.isLow = isLow }
    private var name: String { switch sign { case .script: "terminal"; case .server: "server.rack"; case .database: "cylinder.split.1x2" } }
    var body: some View { Sign(name: name, box: 20, size: 15).paint(isLow ? .lowText : .soft) }
}

// MARK: What was left open

private struct OpenRow: View {
    let open: LeftOpen
    @Environment(BarModel.self) private var model
    var body: some View {
        let o = open, row = BarModel.row(o)
        if let a = model.attempts[row] { AttemptRow(row: row, attempt: a, name: o.name, height: 46) { icon }.padding(.horizontal, 8) } else if model.asked == row {
            BackQuestion(title: tr("\(o.name) töxtatilsinmi?"), line: o.isDatabase ? tr("Unga ulangan saytlar işlamay qoladi") : tr("Kodga tegilmaydi"), yes: tr("Töxtatiş")) { model.stop(o) }
        } else {
            BackRow(row: row, name: o.name, line: o.place, port: o.ports.first.map { ":\($0)" } ?? "", value: Format.memory(o.memory), age: BackText.since(o.since), cross: tr("\(o.name)ʼni töxtatiş")) { icon } more: { BackFacts(row: row, all: facts) }
        }
    }
    /// Whose it is matters more than what it is: the name says that.
    @ViewBuilder private var icon: some View {
        if open.isOfClaude { AppPicture(source: Tool.claude.picture, size: 20) { Sign(name: Tool.claude.picture.symbol, box: 20).paint(.soft) } } else { BackSign(open.isDatabase ? .database : .server) }
    }
    private var facts: [BackFacts.Fact] {
        BackFacts.folder(open.folder) + (open.isOfClaude ? [.init(name: tr("Oçgan"), value: Tool.claude.title)] : []) + [.init(name: tr("Oçilgan"), value: BackText.moment(open.since))]
    }
}

// MARK: Words

@MainActor enum BackText {
    /// "har daqiqada", "işlayapti".
    static func when(_ l: Launcher, isMember: Bool = false) -> String {
        switch l.file.rhythm {
        case .every(let s): every(s)
        case .daily: tr("har kuni")
        case .weekly: tr("har hafta")
        case .monthly: tr("har oy")
        case .planned: tr("jadval böyiça")
        case .always: l.isRunning ? tr("işlayapti") : tr("hozir töxtagan")
        case .login: l.isRunning ? tr("işlayapti") : isMember ? tr("Mac yonganda") : tr("Mac yonganda işga tuşadi")
        case .onDemand: l.isRunning ? tr("işlayapti") : tr("kerak bölganda")
        }
    }
    static func every(_ seconds: Int) -> String {
        switch seconds {
        case ..<60: tr("har \(seconds) soniyada")
        case ..<90: tr("har daqiqada")
        case 3600: tr("har soatda")
        case 86_400: tr("har kuni")
        case let s where s % 86_400 == 0: tr("har \(s / 86_400) kunda")
        case let s where s % 3600 == 0: tr("har \(s / 3600) soatda")
        default: tr("har \(Int((Double(seconds) / 60).rounded())) daqiqada")
        }
    }
    static func line(_ l: Launcher) -> String {
        if let disk = l.disk { return tr("\(disk) diskida, disk uzilgan") }
        if l.isLost { return home(l.folder ?? "") }
        return [l.place, when(l)].filter { !$0.isEmpty }.joined(separator: ", ")
    }
    static func line(_ g: LaunchGroup) -> String {
        let n = g.members.count, running = g.running
        if running > 0 { return tr("\(n) ta, \(running) tasi işlayapti") }
        return g.members.allSatisfy { $0.file.rhythm == .always || $0.file.rhythm == .login } ? tr("\(n) ta, Mac yonganda işga tuşadi") : tr("\(n) ta")
    }
    static func loss(_ l: Launcher) -> String { l.sign == .database ? tr("Unga ulangan saytlar işlamay qoladi") : tr("Skriptning özi joyida qoladi") }

    /// "3 kundan beri". Under two days the hours say more.
    static func since(_ d: Date) -> String {
        let hours = max(1, Int(-d.timeIntervalSinceNow / 3600))
        return hours < 48 ? tr("\(hours) soatdan beri") : tr("\(hours / 24) kundan beri")
    }
    static func day(_ d: Date) -> String {
        let form = Date.FormatStyle.dateTime.day().month(.wide).locale(Format.locale)
        return d.formatted(Calendar.current.isDate(d, equalTo: .now, toGranularity: .year) ? form : form.year())
    }
    static func moment(_ d: Date) -> String { day(d) + ", " + BarText.time(d) }

    static func home(_ path: String) -> String {
        var h = NSHomeDirectory()
        #if DEBUG
        // The made-up Mac has a home of its own.
        if let own = path.range(of: "/cubeam-rear-\(getpid())/home") { h = String(path[..<own.upperBound]) }
        #endif
        return path == h ? "~" : path.hasPrefix(h + "/") ? "~" + path.dropFirst(h.count) : path
    }
    /// The end of a path says which one it is, so the beginning gives way.
    static func tail(_ path: String) -> String {
        let whole = home(path)
        guard whole.count > 20 else { return whole }
        var parts = whole.split(separator: "/").map(String.init), out = parts.popLast() ?? whole
        while let up = parts.last, up.count + 1 + out.count <= 17 { out = up + "/" + out; parts.removeLast() }
        return "…/" + out
    }

    /// In the program that opens such files, or in Finder when macOS knows none.
    static func open(log: URL) {
        if NSWorkspace.shared.urlForApplication(toOpen: log) == nil || !NSWorkspace.shared.open(log) { NSWorkspace.shared.activateFileViewerSelecting([log]) }
    }
}
