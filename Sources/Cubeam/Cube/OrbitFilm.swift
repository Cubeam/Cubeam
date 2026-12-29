#if DEBUG
import AppKit
import CubeamCore
import Metal
import simd

/// The map in motion, without a window: `Cubeam --orbit-film folder [dark] [small]`. Opens the made-up disk, goes into its largest folder, into what is gathered there and back,
/// looks at every picture for something that jumps, touches or never comes to rest, and puts every tenth of a second into one strip for each step.
@MainActor enum OrbitFilm {
    private static let rate = 60.0

    static func run(_ folder: URL, _ words: [String]) -> Never {
        guard let cube = CubeKit(), let first = CubeRenderer(kit: cube), let kit = OrbitKit(cube), let map = OrbitRenderer(kit) else { print("no Metal"); exit(1) }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let isDark = words.contains("dark"), size = words.contains("small") ? CGSize(width: 980, height: 660) : CGSize(width: 1120, height: 740), model = MapModel(), body = map.body
        first.isDark = isDark
        model.show(DebugTools.demoMap())
        model.free = 78_000_000_000
        body.frame = OrbitFrame(size)
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: Int(size.width), height: Int(size.height), mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .shared
        let to = cube.device.makeTexture(descriptor: d)!
        var wrong: [String] = [], last: [Int: (at: CGPoint, edge: Float)] = [:], lastCore: Float?

        func look(_ step: String, _ time: Double) {
            guard let now = body.scene() else { return }
            let all = [now.scene.core] + now.scene.cubes
            if !all.allSatisfy({ $0.edge.isFinite && $0.at.x.isFinite && $0.stop.x.isFinite && $0.edge >= 0 && $0.ink >= 0 && $0.ink <= 1 }) { wrong.append("\(step) \(time): something is no number") }
            // Nothing may leap. A cube is known by its number in this film: that never changes within one step.
            var here: [Int: (at: CGPoint, edge: Float)] = [:]
            for (i, c) in now.scene.cubes.enumerated() { here[i] = (now.eye.point(of: c.at), c.edge) }
            if here.count == last.count { for (i, c) in here { if let was = last[i], c.edge > 0.1, was.edge > 0.1, hypot(c.at.x - was.at.x, c.at.y - was.at.y) > 45 { wrong.append(String(format: "%@ %.2f: cube %d leaps %.0f points", step, time, i, hypot(c.at.x - was.at.x, c.at.y - was.at.y))) } } }
            // The folder that comes to the middle takes the place of the one that was there.
            let middle = ([now.scene.core] + now.scene.cubes.filter { $0.blue > 0 }).map(\.edge).max() ?? 0
            if let was = lastCore, abs(middle - was) > 0.20 { wrong.append(String(format: "%@ %.2f: the middle leaps %.2f", step, time, middle - was)) }
            (last, lastCore) = (here, middle)
            // Names never touch each other.
            for (i, a) in now.names.enumerated() { for b in now.names[(i + 1)...] where abs(a.at.x - b.at.x) < a.wide + b.wide && abs(a.at.y - b.at.y) < 16 { wrong.append(String(format: "%@ %.2f: %@ (%.0f, %.0f, half %.0f) and %@ (%.0f, %.0f, half %.0f) touch", step, time, body.words(a.id).name, a.at.x, a.at.y, a.wide, body.words(b.id).name, b.at.x, b.at.y, b.wide)) } }
        }
        func shot() -> CGImage? {
            guard let now = body.scene() else { return nil }
            map.draw(now.scene, now.eye, room: first.room, isDark: isDark, to: to, waits: true)
            let row = to.width * 4
            var bytes = [UInt8](repeating: 0, count: row * to.height)
            to.getBytes(&bytes, bytesPerRow: row, from: MTLRegionMake2D(0, 0, to.width, to.height), mipmapLevel: 0)
            return CGContext(data: &bytes, width: to.width, height: to.height, bitsPerComponent: 8, bytesPerRow: row, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue)?.makeImage()
        }
        func strip(_ name: String, _ pictures: [CGImage]) {
            let wide = 4, w = to.width / 2, h = to.height / 2, rows = (pictures.count + wide - 1) / wide
            guard rows > 0, let c = CGContext(data: nil, width: wide * w, height: rows * h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue) else { return }
            for (i, p) in pictures.enumerated() { c.draw(p, in: CGRect(x: i % wide * w, y: (rows - 1 - i / wide) * h, width: w, height: h)) }
            if let i = c.makeImage() { try? NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])?.write(to: folder.appending(path: name + ".png")) }
        }
        /// `goesOn`: the same cubes as before, so the first picture may not leap away from the last one either.
        func play(_ step: String, _ seconds: Double, every: Double = 0.1, goesOn: Bool = false) {
            var pictures: [CGImage] = []
            if goesOn { look(step, 0) } else { (last, lastCore) = ([:], nil) }
            body.facts = model.orbits(.uz)
            for i in 0..<Int(seconds * rate) {
                let time = Double(i) / rate
                look(step, time)
                if i % Int(every * rate) == 0, let p = shot() { pictures.append(p) }
                body.step(1 / rate)
            }
            strip(step, pictures)
            print("\(step): \(model.path.map(MapText.name).joined(separator: " / ")), \(body.scene()?.scene.cubes.count ?? 0) cubes, holds together from \(body.gathered.map { "\($0.from), \($0.count)" } ?? "none")")
        }
        play("1-opens", 2.4)
        if let big = model.cubes.first(where: \.canOpen) { model.press(big) }
        play("2-enters", 1.4)
        if let g = body.gathered { model.gather(from: g.from); play("3-the-small-ones", 1.4); model.climb(); play("4-back-from-them", 1.4) }
        model.climb()
        play("5-back", 1.2)
        model.know(DebugTools.demoSpare())
        play("6-what-can-go", 1.2, goesOn: true)
        model.showSpare()
        play("7-only-that", 1.4)
        model.climb()
        play("8-back-to-all", 1.2)
        // It comes to rest, and then nothing is drawn.
        var time = 0.0
        while body.step(1 / rate) != .still, time < 120 { time += 1 / rate; look("rest", time) }
        print(String(format: "at rest after %.0f seconds", time))
        if time >= 120 { wrong.append("never comes to rest") }
        body.facts = nil
        var count = 0
        while body.isShown, count < 120 { body.step(1 / rate); count += 1; look("leaves", Double(count) / rate) }
        if body.isShown { wrong.append("does not leave") }
        // Every folder of the made-up disk, one after another and at once.
        body.isStill = true
        func all(_ depth: Int) {
            body.facts = model.orbits(.uz)
            body.step(1 / rate)
            if let s = body.scene(), body.isBusy || s.names.count != s.scene.cubes.count + 1 { wrong.append("\(model.path.map(MapText.name)): \(s.names.count) names for \(s.scene.cubes.count) cubes") }
            look(model.path.map(MapText.name).joined(separator: "/"), 0)
            guard depth < 6 else { return }
            for t in model.cubes.filter(\.canOpen) { model.press(t); (last, lastCore) = ([:], nil); all(depth + 1); model.climb(); body.facts = model.orbits(.uz) }
        }
        (last, lastCore) = ([:], nil)
        all(0)
        print(wrong.isEmpty ? "nothing leaps, touches or stays awake" : "WRONG \(wrong.count):\n" + wrong.prefix(40).joined(separator: "\n"))
        exit(wrong.isEmpty ? 0 : 1)
    }
}
#endif
