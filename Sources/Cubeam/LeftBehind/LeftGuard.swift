import AppKit
import CubeamCore
import Observation

/// What the small window says about apps in the Trash.
enum LeftScene: Equatable {
    case ask([LeftOffer])
    case busy(isBack: Bool)
    case done(LeftOutcome)
    /// The person has pressed "bring back".
    case undone(LeftReturn)
    /// The app came out of the Trash, and what had followed it came back by itself.
    case returned(LeftReturn)
    case trouble(isBack: Bool, String)
}

/// Notices in the menu bar that somebody has thrown an app away, and asks about what it left. The looking and the moving are done by the main program for a moment at a time,
/// which has the access to the disk; here nothing is known but where the app went. While nothing happens, nothing runs.
@MainActor @Observable
final class LeftGuard {
    /// The window is one for both kinds of question.
    @ObservationIgnored private let window: FinishedGuard
    @ObservationIgnored let store = LeftStore()
    @ObservationIgnored private var watch: AppWatch?
    @ObservationIgnored private var isStarting = false
    /// Thrown away, and when they are looked at.
    @ObservationIgnored private var due: [FileMark: (app: ThrownApp, at: Date, tries: Int)] = [:]
    /// Known to lie in the Trash at this moment.
    @ObservationIgnored private var inTrash: Set<FileMark> = []
    @ObservationIgnored private var ticking: Task<Void, Never>?
    @ObservationIgnored private var isLooking = false
    /// The icons, drawn by the main program: the menu bar may not look into the Trash.
    private(set) var pictures: [FileMark: CGImage] = [:]

    init(_ window: FinishedGuard) { self.window = window }

    /// At the start, and when a setting has changed.
    func reload() {
        if !store.isOn {
            due = [:]
            window.forget { _ in true }
            // What was moved still has to come back with its app.
            if LeftDesk.apps(in: FinishedWords.workspace(), id: BarControl.mainID).isEmpty { watch?.stop(); watch = nil; return }
        }
        guard watch == nil, !isStarting else { return }
        isStarting = true
        Task { [weak self] in
            let tell: @Sendable (AppWatch.News) -> Void = { [weak self] news in Task { @MainActor in self?.heard(news) } }
            let new = await Task.detached(priority: .utility) { AppWatch(FinishedWords.workspace(), told: tell) }.value
            guard let self else { return new.stop() }
            isStarting = false
            watch = new
            // What happened while nobody was looking.
            welcome(new.here)
        }
    }

    private func heard(_ news: AppWatch.News) {
        inTrash.formUnion(news.thrown.map(\.mark))
        for app in news.returned + news.erased { inTrash.remove(app.mark); due[app.mark] = nil }
        let over = Set((news.returned + news.erased).map(\.mark)), new = Set(news.came.map(\.id))
        window.forget { over.contains($0.app.mark) || new.contains($0.app.id) }
        due = due.filter { !new.contains($0.value.app.id) }
        welcome(news.came + news.returned.map { .init(id: $0.id, path: $0.from, mark: $0.mark) })
        let kept = store.kept
        for app in news.thrown where store.isOn && kept[app.id] == nil { due[app.mark] = (app, app.at.addingTimeInterval(LeftDesk.wait + 1), 0) }
        schedule()
    }
    /// These stand among the apps now.
    private func welcome(_ here: [AppWatch.Found]) {
        // The same one put back is no new one: whoever said "keep" of it is not asked again.
        let kept = store.kept, left = kept.filter { id, mark in !here.contains { $0.id == id && $0.mark != mark } }
        if left.count < kept.count { store.kept = left }
        let marks = Set(here.map(\.mark)), back = LeftDesk.apps(in: FinishedWords.workspace(), id: BarControl.mainID).map(\.mark).filter(marks.contains)
        guard !back.isEmpty else { return }
        Task {
            guard let out: LeftReturn = await LeftWords.ask(.back, back, limit: 1800) else { return }
            BarControl.tellChanged()
            if !out.apps.isEmpty { window.put(.returned(out)) }
        }
    }

    private func schedule() {
        ticking?.cancel()
        guard !isLooking, let at = due.values.map(\.at).min() else { return }
        ticking = Task { [weak self] in
            try? await Task.sleep(for: .seconds(max(0, at.timeIntervalSinceNow)))
            if !Task.isCancelled { self?.look() }
        }
    }
    private func look() {
        // Those thrown away together are asked about together.
        let now = Date.now, these = due.values.filter { $0.at <= now.addingTimeInterval(3) }
        guard !these.isEmpty else { return schedule() }
        isLooking = true
        for t in these { due[t.app.mark] = nil }
        Task {
            // The first of them may have come some seconds before the last.
            if let last = these.map(\.at).max(), last > now { try? await Task.sleep(for: .seconds(last.timeIntervalSince(now))) }
            let answer: LeftWords.Answer? = await LeftWords.ask(.look, these.map(\.app), limit: 900)
            isLooking = false
            defer { schedule() }
            guard store.isOn, let answer else { return }
            for app in answer.look.later {
                // Still open. It is closed at some time, and otherwise the page of the apps tells of it.
                guard inTrash.contains(app.mark), let old = these.first(where: { $0.app.mark == app.mark }), old.tries < 8 else { continue }
                due[app.mark] = (app, .now.addingTimeInterval(30 * pow(2, Double(old.tries))), old.tries + 1)
            }
            let offers = answer.look.offers.filter { inTrash.contains($0.app.mark) }
            guard !offers.isEmpty else { return }
            for (mark, data) in answer.pictures { pictures[mark] = NSBitmapImageRep(data: data)?.cgImage }
            window.put(.ask(LeftText.together(window.askedLeft + offers)))
        }
    }

    // MARK: Answers

    func yes() {
        guard case .left(.ask(let all)) = window.scene else { return }
        // All of them are answered now, those left unticked as well.
        let going = all.filter { o in [o.files, o.inner, o.yours].contains { $0.map { window.chosen.contains($0.item) } == true } }
        guard !going.isEmpty else { return keep() }
        note(all.filter { !going.contains($0) })
        window.put(.busy(isBack: false))
        Task { [chosen = window.chosen] in
            let out: LeftOutcome? = await LeftWords.ask(.move, LeftOrder(apps: going.map(\.app), items: chosen), limit: 1800)
            BarControl.tellChanged()
            if let out, !out.apps.isEmpty { window.put(.done(out)) } else { window.put(.trouble(isBack: false, out.map(\.why).flatMap { $0.isEmpty ? nil : $0 } ?? tr("Amal yakunlanmadi. Qayta urinib köring"))) }
        }
    }
    /// Never again about these, until somebody puts them in anew. They stay on the page of the apps.
    func keep() {
        guard case .left(.ask(let all)) = window.scene else { return }
        note(all)
        window.leave()
    }
    private func note(_ offers: [LeftOffer]) {
        guard !offers.isEmpty else { return }
        store.kept = store.kept.merging(offers.map { ($0.app.id, $0.app.mark) }) { $1 }
    }
    /// Never again about any app. The switch is in the settings.
    func never() {
        store.isOn = false
        BarControl.tellChanged()
        reload()
    }
    func undo() {
        guard case .left(.done(let out)) = window.scene else { return }
        window.put(.busy(isBack: true))
        Task {
            let back: LeftReturn? = await LeftWords.ask(.back, out.apps.map(\.mark), limit: 1800)
            BarControl.tellChanged()
            if let back, !back.apps.isEmpty { window.put(.undone(back)) } else { window.put(.trouble(isBack: true, tr("Amal yakunlanmadi. Qayta urinib köring"))) }
        }
    }

    #if DEBUG
    func pretend(_ p: [FileMark: CGImage]) { pictures = p }
    #endif
}
