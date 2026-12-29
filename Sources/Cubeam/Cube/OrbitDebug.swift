#if DEBUG
import AppKit
import CubeamCore
import Metal
import simd

/// The disk map without a window: `Cubeam --orbits scenes.json folder [dark] [against=folder] [run=60x20] [home]`. Draws the scenes of the sample, compares where its cubes stand,
/// and says how long the chip works on one picture. `run=` draws so many pictures a second for so many seconds, for a power meter beside it; `home` does it with the cube of the first page.
/// `still` leaves out how long it takes, `time` the pictures, `only=plain,small` the other scenes, and `after=20` lets them go on for so many seconds first.
/// `full` draws the light of the middle at its full size.
/// `against=` puts each picture beside the one of the sample (`<name>-kub.png`) and says how far they are.
@MainActor enum OrbitDebug {
    private struct Sample: Decodable {
        struct Thing: Decodable { var gb, wide, high, need: Double, text: String }
        struct Own: Decodable { var wide, high: Double, text: String }
        struct Seat: Decodable { var i: Int, edge, angle, r, wide, high: Double }
        struct Cube: Decodable { var i: Int, text: String, flat: [Float], at: [Float], angle, r, edge, hot, open: Float, rest: Int, shut, many: Bool, beam: Float? }
        struct Scene: Decodable { var star: Float, tags: [[Double]], all: [Cube] }
        var W, H, unit, cx, cy, whole, core, time: Double, own: Own, list: [Thing], cubes: [Seat], scene: Scene
    }

    static func run(_ json: URL, _ folder: URL, _ words: [String]) -> Never {
        guard let data = try? Data(contentsOf: json), let samples = try? JSONDecoder().decode([String: Sample].self, from: data) else { print("no scenes"); exit(1) }
        guard let cube = CubeKit(), let first = CubeRenderer(kit: cube) else { print("no Metal"); exit(1) }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let began = CACurrentMediaTime()
        guard let kit = OrbitKit(cube), let map = OrbitRenderer(kit) else { print("the shader is wrong"); exit(1) }
        print(String(format: "made in %.0f ms", (CACurrentMediaTime() - began) * 1000))
        let isDark = words.contains("dark")
        if words.contains("full") { map.parts = .all }
        first.isDark = isDark
        if let pace = words.lazy.compactMap({ w in w.hasPrefix("run=") ? w.dropFirst(4).split(separator: "x").compactMap { Double($0) } : nil }).first, pace.count == 2 {
            go(samples["plain"]!, map, first, isDark, rate: pace[0], seconds: pace[1], home: words.contains("home"))
        }
        let only = words.first { $0.hasPrefix("only=") }?.dropFirst(5).split(separator: ",").map(String.init), after = words.first { $0.hasPrefix("after=") }.flatMap { Double($0.dropFirst(6)) } ?? 0
        for (name, s) in samples.sorted(by: { $0.key < $1.key }) where !words.contains("time") && only?.contains(name) != false {
            compare(name, s)
            let to = target(cube.device, s)
            map.draw(scene(s, after: after), eye(s), room: first.room, isDark: isDark, to: to, waits: true)
            CubeDebug.save(to, folder.appending(path: "\(name)\(after > 0 ? "-\(Int(after))" : "")\(isDark ? "-dark" : "").png"))
            // In another room only the cubes stay as they are.
            var bare = first.room
            (bare.skyTop, bare.skyLow, bare.skyGlow) = ([0.5, 0.5, 0.5, 1], [0.5, 0.5, 0.5, 1], .zero)
            let solid = target(cube.device, s)
            map.draw(scene(s, after: after), eye(s), room: bare, isDark: isDark, to: solid, waits: true)
            if let from = words.first(where: { $0.hasPrefix("against=") })?.dropFirst(8) { beside(name, to, solid, URL(filePath: String(from)).appending(path: "\(name)-kub.png"), folder) }
        }
        for name in ["plain", "plain-in", "small"] where !words.contains("still") && only?.contains(name) != false {
            guard let s = samples[name] else { continue }
            let to = target(cube.device, s)
            // One after another, over and over: the chip changes its clock, and so all of them see the same one.
            let ways: [(word: String, parts: OrbitRenderer.Parts)] = [("all", .all), ("half the light", [.all, .half]), ("without light", [.glow, .shadow, .numbers]), ("without glow", [.light, .shadow, .numbers]), ("without shadow", [.light, .glow, .numbers]), ("without numbers", [.light, .glow, .shadow])]
            var times = [[Double]](repeating: [], count: ways.count)
            for i in 0..<130 {
                let now = scene(s, after: Double(i) / 60)
                for (k, way) in ways.enumerated() {
                    map.parts = way.parts
                    map.draw(now, eye(s), room: first.room, isDark: isDark, to: to, waits: true)
                    if i > 9 { times[k].append(map.spent) }
                }
            }
            for (way, own) in zip(ways, times) { print("\(name), \(way.word): \(CubeDebug.tell(own))") }
        }
        exit(0)
    }

    private static func eye(_ s: Sample) -> OrbitEye { OrbitEye(size: CGSize(width: s.W, height: s.H), unit: s.unit, middle: CGPoint(x: s.cx, y: s.cy)) }
    private static func target(_ device: any MTLDevice, _ s: Sample) -> any MTLTexture {
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: Int(s.W * 2), height: Int(s.H * 2), mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .shared
        return device.makeTexture(descriptor: d)!
    }

    /// The scene as the sample drew it, and so many seconds later.
    private static func scene(_ s: Sample, after time: Double = 0) -> OrbitScene {
        let plane = Orbits.Plane(), eye = eye(s), most = s.scene.all.compactMap(\.beam).max() ?? 0
        var cubes = s.scene.all.map { c in
            let angle = Double(c.angle) + Orbits.pace(Double(c.r)) * time, flat = plane.flat(angle, Double(c.r))
            return OrbitCube(at: eye.place(angle, Double(c.r), plane), flat: SIMD2<Float>(flat), angle: Float(angle), radius: c.r, edge: c.edge, isShut: c.shut, holdsMany: c.many, isRest: c.rest == 1,
                             heat: c.hot, open: c.open, number: c.text, ray: most > 0 ? c.beam ?? 0.07 : c.shut ? 0.14 : 0.4)
        }
        let stops = Orbits.stops(cubes.map { (Double($0.angle), Double($0.radius), Double($0.edge), $0.isShut) }, plane)
        for i in cubes.indices { cubes[i].stop = SIMD4<Float>(stops[i]) }
        // A name goes with its cube.
        let names = s.scene.tags.enumerated().map { n, t in
            var moved = CGPoint.zero
            if n > 0, n <= cubes.count { let now = eye.point(of: cubes[n - 1].at), then = eye.point(of: eye.place(Double(s.scene.all[n - 1].angle), Double(s.scene.all[n - 1].r), plane)); moved = CGPoint(x: now.x - then.x, y: now.y - then.y) }
            return CGRect(x: t[0] - t[2] + moved.x, y: t[1] - t[3] + moved.y, width: 2 * t[2], height: 2 * t[3])
        }
        return OrbitScene(core: OrbitCube(edge: Float(s.core), blue: 1, number: s.own.text), cubes: cubes, star: s.scene.star, plane: plane, names: names)
    }

    /// The same folders have to stand where they stand in the sample.
    private static func compare(_ name: String, _ s: Sample) {
        let began = CACurrentMediaTime()
        func under(_ i: Int?, _ rest: Range<Int>) -> Orbits.Name {
            if let i { return .init(wide: s.list[i].wide, high: s.list[i].high) }
            let all = s.cubes.first { $0.i == 9999 }
            return .init(wide: all?.wide ?? 0, high: all?.high ?? 10)
        }
        let mine = Orbits(s.list.map(\.gb), whole: s.whole, unit: s.unit, own: .init(wide: s.own.wide, high: s.own.high), fits: { $1 >= s.list[$0].need }, name: under)
        let took = (CACurrentMediaTime() - began) * 1000, far = zip(mine.seats, s.cubes).map { a, b in max(abs(a.edge - b.edge), abs(a.angle - b.angle), abs(a.radius - b.r)) }.max() ?? 0
        let isSame = mine.seats.map { $0.index ?? 9999 } == s.cubes.map(\.i) && far < 1e-6 && mine.time == s.time
        print("\(name): \(isSame ? "the same places" : "OTHER PLACES \(mine.seats.map { ($0.index ?? 9999, $0.edge, $0.angle, $0.radius) }) time \(mine.time)"), found in \(String(format: "%.0f", took)) ms")
        // The numbers have to need as much room as in the sample.
        for t in s.list.prefix(8) { let e = OrbitDigits.size(t.text, edge: t.need); if abs(e - 12.5) > 0.1 { print("  \(t.text) is \(e) high where the sample has 12.5") } }
    }

    /// The app at the left, the sample at the right, and what differs (four times stronger) under them.
    private static func beside(_ name: String, _ t: any MTLTexture, _ solid: any MTLTexture, _ sample: URL, _ folder: URL) {
        let w = t.width, h = t.height, row = w * 4, info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue, space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let source = CGImageSourceCreateWithURL(sample as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil)?.copy(colorSpace: space), image.width == w, image.height == h else { return print("\(name): no picture of the sample as large") }
        var mine = [UInt8](repeating: 0, count: row * h), theirs = mine, apart = mine, bare = mine
        solid.getBytes(&bare, bytesPerRow: row, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        t.getBytes(&mine, bytesPerRow: row, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        theirs.withUnsafeMutableBytes { CGContext(data: $0.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: row, space: space, bitmapInfo: info)?.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h)) }
        var sum = 0, lighter = 0, far = 0, most = 0, cubes = (sum: 0, count: 0, far: 0)
        for p in stride(from: 0, to: row * h, by: 4) {
            var here = 0
            for c in p..<p + 3 { let d = Int(mine[c]) - Int(theirs[c]); sum += abs(d); lighter += d; here = max(here, abs(d)); apart[c] = UInt8(min(255, abs(d) * 4)) }
            most = max(most, here)
            if here > 16 { far += 1 }
            if mine[p] == bare[p], mine[p + 1] == bare[p + 1], mine[p + 2] == bare[p + 2] {
                cubes.count += 1
                for c in p..<p + 3 { cubes.sum += abs(Int(mine[c]) - Int(theirs[c])) }
                if here > 16 { cubes.far += 1 }
            }
        }
        let n = Double(w * h)
        print(String(format: "%@ against the sample: %.2f of 255 apart on average (%+.2f), %.2f %% of the points more than 16 apart, at most %d", name, Double(sum) / n / 3, Double(lighter) / n / 3, Double(far) / n * 100, most))
        print(String(format: "  on the cubes alone: %.2f apart, %.2f %% more than 16", Double(cubes.sum) / Double(max(1, cubes.count)) / 3, Double(cubes.far) / Double(max(1, cubes.count)) * 100))
        guard let all = CGContext(data: nil, width: 2 * w, height: 2 * h, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: info) else { return }
        for (i, var one) in [mine, theirs, apart].enumerated() {
            one.withUnsafeMutableBytes { b in
                guard let c = CGContext(data: b.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: row, space: space, bitmapInfo: info), let i2 = c.makeImage() else { return }
                all.draw(i2, in: CGRect(x: i == 1 ? w : 0, y: i == 2 ? 0 : h, width: w, height: h))
            }
        }
        if let i = all.makeImage() { try? NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:])?.write(to: folder.appending(path: "\(name)-beside.png")) }
    }

    /// Draws at an even pace, as a window does.
    private static func go(_ s: Sample, _ map: OrbitRenderer, _ first: CubeRenderer, _ isDark: Bool, rate: Double, seconds: Double, home: Bool) -> Never {
        let to = target(first.device, s), eye = eye(s), began = CACurrentMediaTime(), size = CGSize(width: s.W, height: s.H)
        if home { first.body.facts = CubeDebug.facts(isClean: false); first.body.step(0, snap: true) }
        print("drawing"); fflush(stdout)
        var n = 0
        while CACurrentMediaTime() - began < seconds {
            let t = Double(n) / rate
            if home {
                if !first.body.turn.isRunning, n % Int(rate * 3) == 0 { let one = LayerTurn(1, 1, 1); first.body.fling(one, way: 1, walk: CubeTurn.walks(from: one)[0]) }
                first.body.step(Float(1 / rate))
                first.draw(to: to, size: size)
            } else { map.draw(scene(s, after: t), eye, room: first.room, isDark: isDark, to: to) }
            n += 1
            let next = began + Double(n) / rate
            if next > CACurrentMediaTime() { Thread.sleep(forTimeInterval: next - CACurrentMediaTime()) }
        }
        var u = rusage(), own = rusage_info_v6()
        getrusage(RUSAGE_SELF, &u)
        // What the processor has drawn for this process alone: macOS counts it without any rights.
        withUnsafeMutablePointer(to: &own) { p in _ = p.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(getpid(), RUSAGE_INFO_V6, $0) } }
        print(String(format: "%d pictures, processor %.3f W, %.1f %% of one core", n, Double(own.ri_energy_nj) / 1e9 / (CACurrentMediaTime() - began), (Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6) / (CACurrentMediaTime() - began) * 100))
        exit(0)
    }

    /// Keys and the mouse on the real page, with events of its own window only: the list and the cubes have to say and do the same.
    static func tellCost(_ model: AppModel) async {
        func find(_ v: NSView?) -> CubeCanvas? { (v as? CubeCanvas) ?? v?.subviews.lazy.compactMap(find).first }
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        func busy() -> Double {
            var u = rusage()
            getrusage(RUSAGE_SELF, &u)
            return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6
        }
        func tell(_ name: String, _ what: () async -> Void) async {
            let (cpu, pictures, began) = (busy(), CubeSurface.pictures, CACurrentMediaTime())
            await what()
            let took = CACurrentMediaTime() - began
            print(String(format: "%@: %.1f %% of a core, %.1f pictures a second, %.1f s", name, (busy() - cpu) / took * 100, Double(CubeSurface.pictures - pictures) / took, took)); fflush(stdout)
        }
        await wait(6)
        guard let window = NSApp.windows.first(where: \.canBecomeMain), let canvas = find(window.contentView), let body = canvas.renderer?.map?.body, let first = model.map.things.first(where: \.canOpen) else { print("no map"); exit(1) }
        CubeSurface.flow = Smoothness()
        var steps: [(at: Double, name: String)] = []
        func note(_ name: String) { steps.append((CACurrentMediaTime(), name)) }
        await tell("goes in and out") { for i in 1...3 { note("in \(i)"); model.map.press(first); await wait(1.15); note("out \(i)"); model.map.climb(); await wait(0.95) } }
        for g in CubeSurface.gaps where g.at >= steps[0].at - 0.1 {
            let s = steps.last { $0.at <= g.at + g.long }
            print(String(format: "   no picture for %.0f ms, %.0f ms after %@", g.long * 1000, (g.at - (s?.at ?? 0)) * 1000, s?.name ?? "-"))
        }
        print("  ", CubeSurface.flow.summary.map { "\($0.rate) pictures a second while it moves, longest pause \($0.pause) ms" } ?? "too little motion")
        body.rush(toStart: true); canvas.wake(); await wait(2)
        await tell("strolls") { await wait(8) }
        body.rush(); await wait(1.5)
        await tell("at rest") { await wait(8) }
        body.rush(toStart: true); canvas.wake(); await wait(1.5)
        // Without another window the app would quit.
        let other = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1, height: 1), styleMask: .borderless, backing: .buffered, defer: false)
        (other.isReleasedWhenClosed, other.alphaValue) = (false, 0)
        other.orderBack(nil)
        CubeSurface.drawsWhenCovered = false
        window.orderOut(nil); await wait(1.5)
        await tell("put away while it strolls") { await wait(8) }
        CubeSurface.drawsWhenCovered = true
        window.orderBack(nil); canvas.wake(); await wait(0.5)
        await tell("and goes on when it is back") { await wait(2) }
        exit(0)
    }

    static func tryHand(_ model: AppModel) async {
        func find(_ v: NSView?) -> CubeCanvas? { (v as? CubeCanvas) ?? v?.subviews.lazy.compactMap(find).first }
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        await wait(3)
        guard let window = NSApp.windows.first(where: \.canBecomeMain), let canvas = find(window.contentView), let body = canvas.renderer?.map?.body else { print("no map"); exit(1) }
        let size = canvas.bounds.size, map = model.map
        var wrong = 0
        func check(_ isRight: Bool, _ word: String) { print(isRight ? "ok   " : "WRONG", word); if !isRight { wrong += 1 }; fflush(stdout) }
        /// Until the cubes stand where the page already is.
        func rest() async {
            await wait(0.2)
            for _ in 0..<60 where body.isBusy || model.current == .map && body.facts?.way.count != map.path.count { await wait(0.1) }
            await wait(0.15)
        }
        func key(_ code: UInt16, _ letter: Int, _ flags: NSEvent.ModifierFlags = []) async {
            let text = String(UnicodeScalar(letter)!)
            for type in [NSEvent.EventType.keyDown, .keyUp] {
                guard let e = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: flags, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, characters: text, charactersIgnoringModifiers: text, isARepeat: false, keyCode: code) else { continue }
                if flags.contains(.command) { if type == .keyDown { _ = window.performKeyEquivalent(with: e) } } else { window.sendEvent(e) }
            }
            await wait(0.25)
        }
        func down() async { await key(125, NSDownArrowFunctionKey, [.function, .numericPad]) }
        func up() async { await key(126, NSUpArrowFunctionKey, [.function, .numericPad]) }
        func enter() async { await key(36, 13); await rest() }
        func escape() async { await key(53, 27); await rest() }
        func press(_ p: CGPoint) async {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                guard let e = NSEvent.mouseEvent(with: type, location: NSPoint(x: p.x, y: size.height - p.y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { continue }
                NSApp.postEvent(e, atStart: false)
                await wait(0.05)
            }
            await rest()
        }
        /// The middle of the lid of a cube, and nil for one that stands behind others.
        func cube(_ id: Int) -> CGPoint? {
            guard let now = body.scene(), let n = now.names.first(where: { $0.id == id }) else { return nil }
            return [n.at.y - 30, n.at.y - 20, n.at.y + 8].map { CGPoint(x: n.at.x, y: $0) }.first { body.hit($0) == .thing(id) }
        }
        func row(_ i: Int) -> CGPoint { CGPoint(x: size.width - 170, y: 101 + 52 * Double(i)) }
        func place() -> String { map.path.map(MapText.name).joined(separator: " / ") }
        func isTyping() -> Bool { window.firstResponder is NSTextView }
        func lists(_ v: NSView?) -> [NSScrollView] { (v as? NSScrollView).map { [$0] } ?? v?.subviews.flatMap(lists) ?? [] }
        /// How far the only list there is has been pushed up.
        func pushed() -> CGFloat? { let all = lists(window.contentView); return all.count == 1 ? all[0].contentView.bounds.minY : nil }
        /// The rows VoiceOver finds: each says its share. Asked the way VoiceOver asks, of this very program.
        func heard(_ e: AXUIElement = AXUIElementCreateApplication(getpid()), _ deep: Int = 0) -> [String] {
            func ask(_ what: String) -> AnyObject? { var it: AnyObject?; AXUIElementCopyAttributeValue(e, what as CFString, &it); return it }
            guard deep < 40 else { return [] }
            if let value = ask(kAXValueAttribute) as? String, value.contains("%"), let name = ask(kAXDescriptionAttribute) as? String { return [name] }
            return (ask(deep == 0 ? kAXWindowsAttribute : kAXChildrenAttribute) as? [AXUIElement] ?? []).flatMap { heard($0, deep + 1) }
        }
        await rest()
        let rows = model.mapRows, top = place()

        await down(); check(canvas.touch?.key == .spot(.thing(rows[0].id)) && body.lit == rows[0].id, "down: the first row, and its cube is lit")
        await down(); check(canvas.touch?.key == .spot(.thing(rows[1].id)) && body.lit == rows[1].id, "down again: the second")
        await up(); check(body.lit == rows[0].id, "up: the first again")
        await up(); check(canvas.touch?.key == .spot(.thing(rows[rows.count - 1].id)) && body.lit == OrbitFacts.group, "up from the first: the last row, and the cube of the small ones is lit")
        await down(); await enter()
        check(map.path.last?.id == rows[0].id, "Enter goes in: \(place())")
        check(canvas.touch?.key == nil && body.lit == nil, "and nothing is lit there")
        let inner = model.mapRows
        await down(); check(body.lit == inner[0].id, "down in there: its first row")
        await escape(); check(body.lit == nil && map.path.count == 2, "Esc lets go of the row")
        await escape(); check(place() == top, "Esc comes back: \(place())")

        await key(3, 102, .command); await wait(0.3)
        await key(3, 102, .command); await wait(0.3)
        check(isTyping() && model.current == .map, "⌘F opens the search of the list")
        for (code, letter) in [(38, 106), (32, 117)] as [(UInt16, Int)] { await key(code, letter) }
        check(isTyping() && model.inside.query == "ju" && model.mapRows.isEmpty, "what is typed is looked for: “\(model.inside.query)”, \(model.mapRows.count) rows")
        for _ in 0..<2 { await key(51, 127) }
        let name = MapText.name(rows[1])
        for c in name.unicodeScalars.prefix(3) { await key(0, Int(c.value)) }
        let found = model.mapRows
        await key(123, NSLeftArrowFunctionKey, [.function, .numericPad]); await key(49, 32)
        check(isTyping() && model.inside.query == String(name.prefix(2)) + " " + String(name.prefix(3).suffix(1)), "← and the space bar belong to the field: “\(model.inside.query)”")
        await key(51, 127)
        check(model.mapRows.map(\.id) == found.map(\.id) && found.contains { $0.id == rows[1].id }, "“\(model.inside.query)” finds \(name)")
        await down(); check(isTyping() && body.lit == found[0].id, "down walks through what is found")
        await key(53, 27); await wait(0.3)
        check(!isTyping() && model.inside.query.isEmpty && model.mapRows.count == rows.count && place() == top && model.current == .map, "Esc closes the search and stays on the page (\(model.current.rawValue), “\(model.inside.query)”, \(type(of: window.firstResponder)))")
        check(body.lit == rows[1].id, "what was found stays lit")
        await down(); check(body.lit == model.mapRows[2].id, "and the arrows walk on from there")
        await escape(); check(model.current == .map && body.lit == nil, "Esc lets go")
        await key(3, 102, .command); await wait(0.3)
        for c in name.unicodeScalars.prefix(3) { await key(0, Int(c.value)) }
        await down(); await enter(); await wait(0.2)
        check(map.path.last?.id == found[0].id && !isTyping() && model.inside.query.isEmpty, "Enter opens what is found and closes the search: \(place())")
        await down(); check(body.lit == model.mapRows.first?.id, "the arrows walk there")
        await escape(); await escape(); check(place() == top && model.current == .map, "Esc twice: \(place())")

        if let p = cube(rows[0].id) {
            await press(p); check(map.path.last?.id == rows[0].id, "a press on a cube goes in: \(place())")
            if let closed = model.mapRows.first(where: { !$0.canOpen && cube($0.id) != nil }), let p = cube(closed.id) {
                await press(p); check(map.picked?.id == closed.id && body.lit == closed.id, "a press on a closed cube tells about it: \(MapText.name(closed))")
                if let i = model.mapRows.firstIndex(where: { $0.id == closed.id }) { await press(row(i)); check(map.picked == nil, "a press on its row lets go of it again") }
            } else { check(false, "no closed cube to press") }
            if let p = cube(OrbitFacts.group), let from = body.gathered?.from {
                let ids = map.cubes[from...].map(\.id)
                await press(p); check(Set(model.mapRows.map(\.id)) == Set(ids), "a press on the cube of the small ones shows them: \(place())")
                // The cubes stroll, so each round looks again where the small ones stand.
                for i in 1...6 {
                    await press(body.frame.middle); check(map.path.count == 2 && map.picked == nil, "round \(i): the middle goes up: \(place())")
                    if let p = cube(OrbitFacts.group) { await press(p) }
                    check(map.path.count == 3, "round \(i): and the small ones open again: \(place())")
                }
                await press(body.frame.middle); check(map.path.last?.id == rows[0].id, "a press on the middle goes up: \(place())")
            } else { check(false, "no cube of the small ones") }
            await press(body.frame.middle); check(place() == top, "and once more: \(place())")
        } else { check(false, "the first cube cannot be pressed") }
        await press(row(0)); check(map.path.last?.id == rows[0].id, "a press on the row does the same: \(place())")
        await escape(); check(place() == top, "Esc comes back: \(place())")
        if let list = lists(window.contentView).first { list.contentView.scroll(to: CGPoint(x: 0, y: 20)); list.reflectScrolledClipView(list.contentView) }
        await wait(0.4)
        let low = pushed() ?? 0
        _ = heard(); await wait(1)
        let all = heard()
        map.press(rows[0]); await rest()
        let inside = heard(), names = Set(model.mapRows.map(MapText.name))
        check(all.count > 5 && inside.count > 5 && names.isSuperset(of: inside), "only the rows of the open folder are heard: \(all.count) before, \(inside.count) of \(names.count) in it")
        map.climb(); await rest()
        check(low > 10 && pushed() == 0, "the list that waited begins at its top again: \(low), then \(pushed() ?? -1)")
        if map.spare.total > 0 {
            map.showSpare(); await rest()
            check(map.isSpare && body.facts?.things.allSatisfy(\.opens) == true, "all that can be freed can be entered: \(place())")
            if let first = model.mapRows.first, let way = map.way(on: first), let p = cube(first.id) {
                await press(p); check(model.current == way.section, "a press there leads to the section that found it: \(way.section.title)")
                model.current = .map; await wait(1); await rest(); check(map.isSpare, "and it is still there: \(place())")
            } else { check(false, "nothing to press among what can be freed") }
            await press(body.frame.middle); check(place() == top, "the middle leads back to all: \(place())")
        }
        await escape(); check(model.current == .home, "Esc on the disk leads home")
        check(!NSApp.isActive && !window.isKeyWindow, "it was never in front")
        print(wrong == 0 ? "all right" : "\(wrong) wrong")
        exit(wrong == 0 ? 0 : 1)
    }
}
#endif
