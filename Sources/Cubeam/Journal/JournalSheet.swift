import CubeamCore
import SwiftUI

/// What Cubeam has done on this Mac and what went wrong, the newest day first. It opens from the settings, for the day when something is missing or did not work.
struct JournalSheet: View {
    let close: () -> Void
    @Environment(AppModel.self) private var app
    @Environment(\.openWindow) private var openWindow
    @State private var rows: [JournalRow]?
    var body: some View {
        JournalList(rows: rows, close: close, clear: {
            rows = []
            Task.detached(priority: .userInitiated) { Journal.here?.clear() }
        }, send: FeedbackModel.address == nil ? nil : {
            close()
            openWindow(id: "main")
            app.feedback.open(at: app.current, access: AppModel.access(), withJournal: true)
        })
        .task {
            let all = await Task.detached(priority: .userInitiated) { JournalRow.rows(Journal.here?.deeds() ?? []) }.value
            rows = all
        }
    }
}

/// `rows`: nil while the journal is being read.
struct JournalList: View {
    let rows: [JournalRow]?, close: () -> Void, clear: () -> Void
    /// nil where there is nobody to send it to.
    var send: (() -> Void)?
    @State var part = Part.deeds
    @State var query = ""
    @State var opened: Set<JournalRow.ID> = []
    @State private var isAsking = false

    /// How the work itself went is there to be seen, for it is sent too, but it stands apart: nobody who looks for a file wants to read it.
    enum Part: CaseIterable {
        case deeds, trouble, technical
        var title: String {
            switch self {
            case .deeds: tr("Işlar")
            case .trouble: tr("Xatolar")
            case .technical: tr("Texnik")
            }
        }
        func holds(_ r: JournalRow) -> Bool {
            switch self {
            case .deeds: !r.last.isTechnical
            case .trouble: r.hasTrouble
            case .technical: r.last.isTechnical
            }
        }
    }

    struct Day: Identifiable {
        let id: Date
        var rows: [JournalRow]
        /// `rows` with the newest first.
        static func days(_ rows: [JournalRow], calendar: Calendar = .current) -> [Day] {
            var out: [Day] = []
            for r in rows {
                let day = calendar.startOfDay(for: r.last.at)
                if out.last?.id == day { out[out.count - 1].rows.append(r) } else { out.append(Day(id: day, rows: [r])) }
            }
            return out
        }
        var title: String {
            switch Format.days(since: id) {
            case 0: tr("Bugun")
            case 1: tr("Keça")
            default: id.formatted(.dateTime.day().month(.wide).locale(Format.locale))
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(tr("Işlar jurnali")).display(.medium).accessibilityAddTraits(.isHeader)
            Text(tr("Bajarilgan işlar va xatolar. 90 kun şu Macʼda saqlanadi.")).font(.ui(.body)).foregroundStyle(.soft).padding(.top, 6)
            HStack {
                Capsules(items: Part.allCases, chosen: part, title: \.title) { part = $0 }
                Spacer(minLength: 12)
                field
            }
            .padding(.top, 18)
            content.frame(height: 430).padding(.top, 10)
            HStack(spacing: 12) {
                if rows?.isEmpty == false { Button(tr("Tozalaş…")) { isAsking = true }.buttonStyle(.words).fixedSize() }
                SheetButtons {
                Button(tr("Yopiş"), action: close).buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
                if let send { Button(tr("Fikr bilan yuboriş…"), action: send).buttonStyle(QuietButtonStyle()).disabled(rows?.isEmpty != false) }
                }
            }
            .padding(.top, 20)
        }
        .padding(28)
        .frame(width: 640, alignment: .leading)
        .confirmationDialog(tr("Jurnal butunlay öçiriladi"), isPresented: $isAsking) {
            Button(tr("Butunlay öçiriş"), role: .destructive, action: clear)
            Button(tr("Bekor qiliş"), role: .cancel) {}
        } message: { Text(tr("Faqat yozuvlar öçadi, ularni qaytarib bölmaydi.")) }
    }

    private var field: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass").font(.system(size: 12, weight: .medium)).foregroundStyle(.soft).accessibilityHidden(true)
            TextField(tr("Qidiruv"), text: $query, prompt: .noPrompt).textFieldStyle(.plain).font(.ui(.body)).hint(tr("Qidiruv"), isShown: query.isEmpty)
        }
        .padding(.horizontal, 12)
        .frame(width: 214, height: 30)
        .background(.primary.opacity(0.05), in: Capsule())
    }

    @ViewBuilder private var content: some View {
        if let rows {
            let shown = Day.days(rows.filter { part.holds($0) && (query.isEmpty || $0.matches(query)) })
            if shown.isEmpty {
                Text(query.isEmpty ? tr("Hali yozuv yöq") : tr("Mos yozuv yöq")).font(.ui(.body)).foregroundStyle(.soft).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(shown) { day in
                            Text(day.title).font(.ui(.note, .semibold)).foregroundStyle(.soft).padding(.top, 14).padding(.bottom, 4).accessibilityAddTraits(.isHeader)
                            ForEach(day.rows) { r in
                                JournalLine(row: r, isOpen: opened.contains(r.id)) { withAnimation(.easeOut(duration: 0.2)) { if opened.remove(r.id) == nil { opened.insert(r.id) } } }
                                Divider().opacity(0.6)
                            }
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        } else { ProgressView().controlSize(.small).frame(maxWidth: .infinity, maxHeight: .infinity) }
    }
}

private struct JournalLine: View {
    let row: JournalRow, isOpen: Bool, press: () -> Void

    var body: some View {
        let d = row.last
        VStack(alignment: .leading, spacing: 0) {
            Button(action: press) {
                HStack(spacing: 12) {
                    Image(systemName: d.symbol).font(.system(size: 14, weight: .medium)).foregroundStyle(d.isTrouble ? AnyShapeStyle(Warn()) : AnyShapeStyle(.soft)).frame(width: 20).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(d.title).font(.ui(.body, .medium)).truncationMode(.middle)
                        Text(d.outcome).font(.ui(.note)).foregroundStyle(d.isTrouble ? AnyShapeStyle(Warn()) : AnyShapeStyle(.soft))
                    }
                    .lineLimit(1)
                    Spacer(minLength: 12)
                    if let size = row.size { Text(Format.size(size)).font(.ui(.body, digits: true)).foregroundStyle(.soft) }
                    Text(d.clock).font(.ui(.note, digits: true)).foregroundStyle(.soft).frame(minWidth: 40, alignment: .trailing)
                    Image(systemName: isOpen ? "chevron.down" : "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.faint).frame(width: 12)
                }
                .frame(height: 48)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(isOpen ? tr("oçiq") : tr("yopiq"))
            if isOpen { details.padding(.leading, 32).padding(.bottom, 12) }
        }
        .padding(.trailing, 12)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 6) {
            // One step is told in the row itself, unless its words did not fit there.
            if row.steps.count > 1 { ForEach(Array(row.steps.enumerated()), id: \.offset) { _, s in fact(Format.moment(s.at), s.outcome, s.isTrouble) } }
            else if let words = row.last.trouble?.words { fact(tr("Xatolik"), words, true) }
            if let why = row.last.reason ?? row.steps.compactMap(\.reason).last { fact(tr("Sabab"), why.title.text) }
            else if row.steps.contains(where: { $0.isByHand == true }) { fact(tr("Sabab"), tr("Qölda belgilangan")) }
            if let places = row.steps.compactMap(\.places).last { fact(tr("Joyi"), places.joined(separator: "\n") + (row.last.count.map { "\n" + tr("va yana \($0 - places.count) ta") } ?? "")) }
            fact(tr("Bajardi"), row.last.doer)
            if let code = row.last.technical { fact(row.last.isTechnical || row.last.act == .hung ? tr("Tafsilot") : tr("Xato kodi"), code) }
        }
        .textSelection(.enabled)
    }
    private func fact(_ name: String, _ value: String, _ isTrouble: Bool = false) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(name).foregroundStyle(.soft).frame(width: 110, alignment: .leading)
            Text(value).foregroundStyle(isTrouble ? AnyShapeStyle(Warn()) : AnyShapeStyle(.primary)).fixedSize(horizontal: false, vertical: true)
        }
        .font(.ui(.note, digits: true))
        .accessibilityElement(children: .combine)
    }
}

// MARK: Words

extension Deed {
    var title: String {
        switch act {
        case .updated: "Cubeam \(name)"
        case .crashed, .hung, .slow, .started, .ended, .lost: "Cubeam"
        case .scanned, .cleaned: kind.flatMap(Section.init)?.title ?? tr("Menyu qatori")
        case .problem: area?.title ?? "Cubeam"
        default: name.isEmpty ? "—" : name
        }
    }
    /// What became of it, in one line.
    var outcome: String {
        guard let trouble else { return done }
        return act == .problem ? trouble.words : "\(undone). \(trouble.words)"
    }
    private var done: String {
        switch act {
        case .trashed: tr("Savatga köçirildi")
        // What was erased then is only the original.
        case .erased: kind == "project" ? tr("Asli öçirildi, muzlatgiçda saqlanmoqda") : tr("Butunlay öçirildi")
        case .returned: tr("Joyiga qaytarildi")
        case .frozen: tr("Muzlatgiçga olindi")
        case .thawed: tr("Muzlatgiçdan qaytarildi")
        case .closed: kind == "server" ? tr("Töxtatildi") : tr("Yopildi")
        case .forced: tr("Majburan yopildi")
        case .updated: tr("Yangi versiya örnatildi")
        case .crashed: tr("Kutilmaganda işdan töxtadi")
        case .problem: tr("Xatolik")
        case .hung: details?.first.flatMap { Int($0.dropLast()) }.map { tr("Oyna \($0) soniya javob bermadi") } ?? tr("Xatolik")
        case .slow: tr("Protsessor yoki disk uzoq band bölgan")
        case .scanned: details?.first == "stopped" ? tr("Tekşiriş töxtatildi") : tr("Tekşirildi")
        case .cleaned: tr("Tozalaş yakunlandi")
        case .left: tr("Ilova öçirilgandan keyin qoldi")
        case .started: tr("Işga tuşdi")
        case .ended: tr("Işini tugatdi")
        case .lost: tr("Oldingi safar yopilmasdan töxtagan")
        }
    }
    private var undone: String {
        switch act {
        case .trashed: tr("Savatga köçirilmadi")
        case .erased: tr("Butunlay öçirilmadi")
        case .returned: tr("Joyiga qaytarilmadi")
        case .frozen: tr("Muzlatgiçga olinmadi")
        case .thawed: tr("Muzlatgiçdan qaytarilmadi")
        case .closed: kind == "server" ? tr("Töxtatilmadi") : tr("Yopilmadi")
        case .forced: tr("Majburan yopilmadi")
        default: tr("Xatolik")
        }
    }
    var symbol: String {
        if isTrouble { return "exclamationmark.triangle" }
        return switch act {
        case .trashed: "trash"
        case .erased: "trash.slash"
        case .returned: "arrow.uturn.backward"
        case .frozen: "snowflake"
        case .thawed: "drop"
        case .closed, .forced: "xmark.circle"
        case .updated: "arrow.down.circle"
        case .crashed, .problem, .hung: "exclamationmark.triangle"
        case .slow: "gauge.with.needle"
        case .scanned: "magnifyingglass"
        case .cleaned: "checkmark.circle"
        case .left: "tray"
        case .started, .ended, .lost: "power"
        }
    }
    /// Which part of Cubeam it was, and its version.
    var doer: String {
        let app = version.isEmpty ? "Cubeam" : "Cubeam \(version)"
        return switch part {
        case .window: app
        case .panel: "\(app), \(tr("Menyu qatori"))"
        case .background: "\(app), \(tr("Avtomatik"))"
        }
    }
    /// For whoever looks for the cause.
    var technical: String? {
        guard isTrouble || isTechnical else { return nil }
        let all = [trouble?.code].compactMap(\.self) + (trouble?.numbers ?? []) + ([.crashed, .slow].contains(act) ? Array((details ?? []).dropFirst().prefix(4)) : details ?? [])
        return all.isEmpty ? nil : all.joined(separator: ", ")
    }
    var clock: String { at.formatted(.dateTime.hour(.twoDigits(amPM: .abbreviated)).minute(.twoDigits).locale(Format.locale)) }
}

extension Deed.Area {
    var title: String {
        switch self {
        case .login: tr("Mac yonganda işga tuşiriş")
        case .watch: tr("Ogohlantiriş")
        case .updater: tr("Yangilaniş")
        case .history: tr("Disk tarixi")
        case .networks: tr("Tarmoq hisobi")
        case .drawing: tr("Kub tasviri")
        case .reading: tr("Fayllarni tekşiriş")
        case .panel: tr("Menyu qatori")
        case .worktrees: tr("Loyiha nusxalari")
        }
    }
}

// MARK: What is sent

/// The journal letter for letter as it goes with the feedback.
struct JournalLetter: View {
    let journal: JournalText, close: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(tr("Yuboriladigan jurnal")).display(.medium).accessibilityAddTraits(.isHeader)
            Text(tr("Fayl, papka va loyiha nomlari ‹1› kabi raqam bilan almaştirilgan.")).font(.ui(.body)).foregroundStyle(.soft).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 7) {
                    ForEach(Array(journal.text.split(separator: "\n").enumerated()), id: \.offset) { _, line in
                        Text(verbatim: String(line)).font(.ui(.small, digits: true)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
            }
            .frame(height: 400)
            .background(.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .padding(.top, 18)
            SheetButtons { Button(tr("Yopiş"), action: close).buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction) }.padding(.top, 20)
        }
        .padding(28)
        .frame(width: 600, alignment: .leading)
        .presentationBackground(.dialog)
    }
}
