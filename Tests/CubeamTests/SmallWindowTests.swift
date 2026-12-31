#if DEBUG
import Foundation
import Testing
@testable import Cubeam
@testable import CubeamCore

/// One small window for two kinds of question: neither covers the other or gets lost behind it.
@MainActor @Suite struct SmallWindowTests {
    private func offer(_ name: String, _ mb: Int64 = 40) throws -> LeftOffer {
        // Which file it is means nothing here, only that each is another.
        let file = FileManager.default.temporaryDirectory.appending(path: "cubeam-sinov-oyna-\(UUID().uuidString)")
        try Data().write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let mark = try #require(FileMark(file))
        return LeftOffer(app: ThrownApp(id: "x." + name, name: name, from: "/x/\(name).app", to: "/t/\(name).app", mark: mark, at: .now), files: .init(item: name, size: mb * 1_000_000, places: 3), inner: .init(item: name + "/", size: 5_000_000, places: 1), staying: [])
    }
    private let work = FinishedGuard.Scene.trouble(isBack: false, "x")
    private let room = FinishedGuard.Scene.ask([])

    @Test func aQuestionWaitsUntilTheOtherWindowIsRead() throws {
        let g = FinishedGuard(), a = try offer("A")
        g.pretend(work)
        g.put(.ask([a]))
        #expect(g.scene == work && g.askedLeft == [a])
        g.putAside()
        #expect(g.scene == .left(.ask([a])) && g.isShown && g.chosen == ["A"])
        // Nobody answers: it stays with the icon.
        g.putAside()
        #expect(g.scene == .left(.ask([a])) && !g.isShown && g.isApart)
    }
    @Test func anUnansweredQuestionGivesWayAndComesBack() throws {
        let g = FinishedGuard(), a = try offer("A")
        g.pretend(room)
        g.put(.ask([a]))
        #expect(g.scene == room)
        g.putAside()
        #expect(g.scene == .left(.ask([a])) && g.isShown)
    }
    @Test func whatIsNotInTheTrashAnyMoreIsNotAskedAbout() throws {
        let g = FinishedGuard(), a = try offer("A"), b = try offer("B")
        g.put(.ask([a, b]))
        g.forget { $0.app.name == "A" }
        #expect(g.scene == .left(.ask([b])) && g.chosen == ["B"])
        g.forget { _ in true }
        #expect(g.scene == nil && !g.isShown)
    }
    @Test func theResultFollowsTheAnswerAndTheAppThatCameBackEndsIt() throws {
        let g = FinishedGuard(), a = try offer("A")
        g.put(.ask([a])); g.put(.busy(isBack: false))
        #expect(g.scene?.isBusy == true)
        g.put(.done(LeftOutcome())); g.put(.returned(LeftReturn()))
        #expect(g.scene == .left(.returned(LeftReturn())) && g.askedLeft.isEmpty)
    }
    @Test func ofSeveralOnlyThoseWithEnoughByThemselvesAreAskedAbout() throws {
        let a = try offer("A"), small = try offer("B", 0), c = try offer("C")
        #expect(LeftText.together([a, small]) == [a] && LeftText.together([a, small, c]) == [a, c] && LeftText.together([small]) == [small])
    }
}
#endif
