#if DEBUG
import CubeamCore
import Foundation
import simd

/// Measures the columns of the disk without a window. Part of `Cubeam --inside`.
@MainActor enum ColumnsDebug {
    /// Every number of things, from sizes that are alike to one that outweighs all others, with free room and with a rest of any size.
    static func cases() -> [(String, InsideFacts)] {
        var out: [(String, InsideFacts)] = []
        for n in 1...DiskColumns.most { for skew in [Float(0), 0.5, 2, 6] { for rest in [Float(-1), 0.01, 0.3, 1, 3] where n > 1 || rest < 0 {
            let own = (1...(rest < 0 ? n : n - 1)).map { pow(Float($0), -skew) }, top = max(1, rest)
            var f = facts(own.map { $0 / top }, rest: rest < 0 ? nil : rest / top)
            if n > 2, skew == 0.5 { f.layers[1].isFree = true }
            out.append(("\(n) columns, \(skew)\(rest < 0 ? "" : ", rest \(rest)")", f))
        } } }
        return out
    }
    private static func facts(_ own: [Float], rest: Float? = nil, way: [Int] = [0], from id: Int = 1) -> InsideFacts {
        var f = InsideFacts(from: .disk)
        f.layers = own.enumerated().map { .init(id: id + $0, share: $1) } + (rest.map { [.init(id: Layer.others, share: $0, isRest: true)] } ?? [])
        f.way = way
        return f
    }

    static func measure(_ all: [(String, InsideFacts)], _ size: CGSize) -> [String] {
        let at = CubeLayout(size), camera = CubeCamera(size: size)
        var wrong: [String] = []
        for (name, facts) in all {
            func check(_ isRight: Bool, _ word: String) { if !isRight { wrong.append("\(Int(size.width))x\(Int(size.height)), \(name): \(word)") } }
            let body = InsideBody.rest(facts, size: size), tops = ColumnsBody.tops(facts, size: size), whole = body.stands.reduce(CGRect.null) { $0.union(body.reach($1, in: camera)) }
            /// Where the left and the right end of a column meet the ground in the picture.
            func foot(_ s: InsideBody.Stand, _ x: Float) -> CGFloat {
                let at = s.top.at + SIMD3<Float>(x * s.top.half.x, -s.top.half.y, 0), w = body.root * SIMD4<Float>(at, 1)
                return camera.point(of: SIMD3<Float>(w.x, w.y, w.z)).x
            }
            check(body.isResting, "is not at rest")
            check(tops.map(\.id) == facts.layers.map(\.id), "a column has no name")
            check(whole.minY > at.title + 38 && whole.maxY < at.line - 24, "from \(whole.minY) to \(whole.maxY) it meets the words above or below")
            // What leans out at one side leans out as far at the other.
            let feet = body.stands.flatMap { s in [Float(-1), 1].map { foot(s, $0) } }
            check(abs(feet.min()! + feet.max()! - size.width) < 0.7, "it stands from \(feet.min()!) to \(feet.max()!)")
            for t in tops {
                check(t.width > 96, "a name has only \(t.width) points")
                // Two lines of a name and its figure, at every corner: that column is seen there and no other, so a press lands on it as well.
                for (x, y) in [(0.0, 0.0), (-1, -1), (1, -1), (-1, 1), (1, 1)] {
                    let p = CGPoint(x: t.at.x + x * (t.width / 2 - 6), y: t.at.y + y * 25), hit = body.spot(from: camera.eye, along: camera.ray(at: p))
                    check(hit == .layer(t.id), "at \(Int(x)), \(Int(y)) of the name of \(t.id) stands \(hit.map { "\($0)" } ?? "nothing")")
                }
            }
            if let first = facts.layers.first {
                var picked = facts
                picked.picked = first.id
                let out = InsideBody.rest(picked, size: size)
                check(out.stands.allSatisfy { $0.pale == ($0.spot == .layer(first.id) ? 0 : 1) && $0.heat == ($0.spot == .layer(first.id) ? 1 : 0) }, "the others are not pale")
                check(ColumnsBody.tops(picked, size: size) == tops, "the names moved")
            }
            var small = facts
            small.view = .all
            let aside = InsideBody.rest(small, size: size), r = aside.stands.reduce(CGRect.null) { $0.union(aside.reach($1, in: camera)) }
            check(aside.isResting && r.minX > 12 && r.maxX < InsideList.left(size.width) - 8, "beside a list it reaches from \(r.minX) to \(r.maxX)")
            // Small and far from the middle of the window it still stands upright.
            for s in aside.stands where s.top.at.x == 0 {
                func across(_ y: Float) -> CGFloat {
                    let w = aside.root * SIMD4<Float>(s.top.at + SIMD3<Float>(0, y * s.top.half.y, 0), 1)
                    return camera.point(of: SIMD3<Float>(w.x, w.y, w.z)).x
                }
                check(abs(across(1) - across(-1)) < 1.5, "beside a list a column leans by \(across(1) - across(-1))")
            }
        }
        return wrong
    }

    /// Opened, down into a folder and into the rest, up again, read anew and home: it never leaves its place, and always comes to rest where it should.
    static func walk(_ size: CGSize) -> [String] {
        var wrong: [String] = [], times: [String] = []
        let body = InsideBody(), rate: Float = 1 / 60
        body.size = size
        func check(_ isRight: Bool, _ word: String) { if !isRight { wrong.append("on its way: \(word)") } }
        func go(_ name: String, _ facts: InsideFacts?, atMost: Float, stop: Float = .infinity) {
            body.facts = facts
            var time: Float = 0
            while time < 5, time < stop {
                for _ in 0..<2 { body.step(rate / 2, home: .init()) }
                time += rate
                for s in body.stands {
                    let far = max(abs(s.least.x), abs(s.most.x), abs(s.least.z), abs(s.most.z))
                    check(far.isFinite && far < 1.08 && s.least.y > -1.001 && s.most.y < 1.001 && s.top.half.min() > 0, "\(name): after \(time) s a column reaches \(far), from \(s.least.y) to \(s.most.y)")
                }
                if facts == nil ? body.shown == nil : body.isResting { break }
            }
            guard stop == .infinity else { return }
            check(time < atMost, "\(name) takes \(time) s")
            times.append(String(format: "%@ %.2f s", name, time))
            guard let facts, !facts.layers.isEmpty else { return check(body.columns.isEmpty, "\(name): columns are left") }
            let still = InsideBody.rest(facts, size: size).stands
            check(body.canRead && body.stands.count == facts.layers.count, "\(name): \(body.stands.count) columns of \(facts.layers.count)")
            check(zip(body.stands, still).allSatisfy { $0.spot == $1.spot && simd_distance($0.top.at, $1.top.at) < 0.003 && simd_distance($0.top.half, $1.top.half) < 0.003 }, "\(name): it came to rest elsewhere")
        }
        let disk = facts([1, 0.6, 0.5, 0.4, 0.3, 0.2, 0.1, 0.05], rest: 0.1), inner = facts([1, 0.5, 0.2, 0.1, 0.05], way: [0, 2], from: 20), deep = facts([1, 0.9], way: [0, 2, 22], from: 40)
        let hidden = facts([1, 0.3, 0.1], rest: 0.4, way: [0, 77], from: 60)
        go("opened", disk, atMost: 2.6)
        go("into a folder", inner, atMost: 1.8)
        go("deeper", deep, atMost: 1.8)
        go("up", inner, atMost: 1.8)
        go("to the top", disk, atMost: 1.8)
        // One that had no column of its own comes out of the rest.
        go("out of the rest", hidden, atMost: 1.8)
        go("back into it", disk, atMost: 1.8)
        go("read anew", InsideFacts(from: .disk), atMost: 1.8)
        go("read", disk, atMost: 2.6)
        // Whoever does not wait.
        go("down at once", inner, atMost: 0, stop: 0.1)
        go("and up", disk, atMost: 0, stop: 0.1)
        go("and home", nil, atMost: 0, stop: 0.2)
        go("and back", disk, atMost: 2.6)
        go("home", nil, atMost: 1.6)
        print("columns:", times.joined(separator: ", "))
        return Array(wrong.prefix(20))
    }
}
#endif
