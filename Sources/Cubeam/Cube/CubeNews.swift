import CubeamCore
import SwiftUI
import simd

/// Between the page of a new version and the cube above its words. The page says what goes on and which row is pointed at, the cube acts it out and says whose joke it is.
@MainActor @Observable
final class CubeNews {
    private(set) var lit: Int?
    @ObservationIgnored private var show = NewsShow()
    /// Where the page has room for the cube: its middle and how high it may look, in points. Nil until the page has been laid out.
    @ObservationIgnored private(set) var room: Room?
    struct Room: Equatable { var middle: CGFloat, tall: CGFloat }
    /// How much of the new version is here, 0...1.
    @ObservationIgnored var done: () -> Double = { 0 }
    /// Something has changed, so the cube has to be drawn again.
    @ObservationIgnored var stir: (() -> Void)?

    var pose: NewsPose { show.pose }
    /// Bytes come without a word, so they have to be looked at.
    var isLoading: Bool { show.stage == .loading }

    func begin(_ acts: [NewsAct?], plays: Bool) { change { $0.begin(acts, plays: plays) } }
    func enter(_ stage: NewsShow.Stage) { change { $0.enter(stage) } }
    func hold(_ row: Int?) { change { $0.hold(row) } }
    func press(_ row: Int) { change { $0.press(row) } }
    func stand(_ new: Room) {
        guard new != room else { return }
        room = new
        stir?()
    }
    private func change(_ what: (inout NewsShow) -> Void) {
        what(&show)
        tell()
        stir?()
    }
    private func tell() { if lit != show.lit { lit = show.lit } }

    /// Whether anything still moves.
    func step(_ dt: Float, isStill: Bool) -> Bool {
        show.isStill = isStill
        defer { tell() }
        return show.step(dt, done: done())
    }
}

extension CubeFacts {
    /// Here the cube tells the news: it is shut, every sign is lit, and what is ticked or waits in the Trash is not said.
    var telling: CubeFacts {
        var f = self
        (f.strips, f.looking, f.ticked, f.waiting) = ([:], [], 0, 0)
        (f.isChecked, f.isFree, f.stand) = (true, false, .middle)
        f.holding = Set(CubePart.mouths)
        f.apps = apps.mapValues { .init(path: $0.path) }
        return f
    }
}

extension CubeCamera.Room {
    init(_ r: CubeNews.Room) { self.init(middle: Float(r.middle), tall: Float(r.tall)) }
}

extension CubeBody {
    /// How high the resting cube looks, where a piece is 1 high.
    nonisolated static let tall: Float = 3.13

    /// The place of a piece while the news is told.
    func told(_ p: CubePart) -> SIMD3<Float> { (p.seat - 0.5) * (1 + tale.gap) + [0, p.seat.y > 0 ? tale.top : 0, 0] + (out(p)?.at ?? .zero) }
    /// A piece that is away from its place.
    func out(_ p: CubePart) -> NewsPose.Out? {
        switch p { case .agents: tale.agents; case .large: tale.large; default: nil }
    }
    /// How a piece that is out is turned, about its own middle.
    func spin(_ p: CubePart) -> simd_quatf? {
        guard telling > 0, let t = out(p)?.turn, t != .zero else { return nil }
        return simd_quatf(angle: t.x * telling, axis: [1, 0, 0]) * simd_quatf(angle: t.y * telling, axis: [0, 0, 1])
    }
}
