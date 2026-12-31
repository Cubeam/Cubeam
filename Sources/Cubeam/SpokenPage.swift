import AppKit
import CubeamCore
import SwiftUI

/// Tells whoever does not see the window what has changed in it: which page has come, what has been said above the cube, and now and then how far a long piece of work is.
/// That a piece of work has ended is told by the title it ends in (`CubeTitle`, `InsideTitle`).
struct SpokenPage: ViewModifier {
    /// Long enough for the words of the page before to be gone, see `AnyTransition.words`.
    static let settled = Duration.milliseconds(900)
    static let often = Duration.seconds(30)
    @Environment(AppModel.self) private var app
    @Environment(Updates.self) private var updates
    /// The last search and what was said of it.
    @State private var told: [String] = []

    func body(content: Content) -> some View {
        content
            .onChange(of: place) { _, now in follow(now) }
            .onChange(of: updates.stage) { if updates.isShown { follow(place) } }
            .onChange(of: notice) { if let notice { Spoken.say(notice, waits: true) } }
            .onChange(of: found) {
                // It settles twice, once with what is known here and once with Spotlight's answer, often the same.
                guard let found, told != [app.search.text, found] else { return }
                told = [app.search.text, found]
                Spoken.say(found, waits: true)
            }
            // By the step and not by the words: those of a plan change with every tick.
            .onChange(of: app.assistant.stage) { if app.page == .assistant { Spoken.say(reply, waits: true) } }
            .onChange(of: app.assistant.trouble?.text) { if app.page == .assistant { Spoken.say(app.assistant.trouble?.text, waits: true) } }
            .onChange(of: thawed) { old, new in for (id, words) in new where old[id] != words { Spoken.say(words, waits: true) } }
            .task(id: isAtWork) {
                guard isAtWork, Spoken.isHeard else { return }
                while (try? await Task.sleep(for: Self.often)) != nil { Spoken.say(Spoken.heading(in: NSApp.mainWindow)) }
            }
    }

    /// The folders of the disk tell of themselves (`OrbitPage`).
    private struct Place: Equatable { let page: CubePage, list: InsideModel.List? }
    private var place: Place { Place(page: app.page, list: app.inside.list) }
    private func follow(_ now: Place) {
        guard Spoken.isHeard else { return }
        Task {
            try? await Task.sleep(for: Self.settled)
            guard place == now else { return }
            // The greeting and the news have no way back that names them.
            let name = [.welcome, .update].contains(now.page) ? nil : app.crumbs(now.page, now.list).last?.title
            Spoken.say(Spoken.joined([name, Spoken.heading(in: NSApp.mainWindow)]))
        }
    }

    private var model: SectionModel { app.openPart.map(app.main) ?? app[app.current] }
    private var notice: String? { model.notice?.text }
    /// The disk that is read tells of itself every half a minute.
    private var isAtWork: Bool { !app.isRising && ([.scanning, .cleaning].contains(model.phase) || model.isErasing || app.page == .part(.ice) && (app.freezer.isErasing || app.stage(.ice).isWork)) }

    /// What the search has come to. Neither it nor the assistant has a figure above the cube.
    private var found: String? {
        let s = app.search
        guard app.page == .search, !s.isBlank, s.isSettled, !app.isReading, app[.search].phase == .results else { return nil }
        return s.count > 0 ? tr("\(s.count) ta topildi, \(Format.size(app[.search].found))") : tr("Natija topilmadi")
    }
    private var reply: String? {
        let a = app.assistant
        switch a.stage {
        case .gather: return tr("Mac tekşirilmoqda")
        case .waiting: return tr("\(a.provider?.name ?? "") javob tayyorlamoqda")
        case .review: return Spoken.heading(in: NSApp.mainWindow)
        case .plan: return a.plan.map { let now = $0.now(app[.assistant], app.disk); return Spoken.joined([now.answer, now.detail]) }
        case .ask, .connect: return nil
        }
    }

    /// How the thawing of each project has ended.
    private var thawed: [Frozen.ID: String] {
        app.freezer.fates.reduce(into: [:]) { all, one in
            guard let name = app.freezer.frozen.first(where: { $0.id == one.key })?.name else { return }
            switch one.value {
            case .back(let url, let isElsewhere): all[one.key] = Spoken.joined([name, isElsewhere ? tr("Yangi joyga saqlandi: \(url.path.replacingOccurrences(of: app.workspace.home.path, with: "~"))") : tr("Joyiga qaytarildi")])
            case .failed(let why): all[one.key] = Spoken.joined([name, why])
            default: break
            }
        }
    }
}
