#if DEBUG
import AppKit
import CubeamCore
import Metal
import simd

/// Pictures of the cube and how long the chip works on one, without a window: `Cubeam --cube folder [apps] [dawn] [dark] [clean] [980x660] [uz|ru|en]`.
@MainActor enum CubeDebug {
    private static let rate: Float = 1 / 60

    static func draw(to folder: URL, _ words: [String]) -> Never {
        guard let kit = CubeKit(), let r = CubeRenderer(kit: kit) else { print("no Metal"); exit(1) }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let numbers = words.compactMap { w in let p = w.split(separator: "x").compactMap { Double($0) }; return p.count == 2 ? CGSize(width: p[0], height: p[1]) : nil }
        let size = numbers.first ?? CGSize(width: 1120, height: 740), body = r.body, isDark = words.contains("dark")
        r.isDark = isDark
        body.facts = facts(isClean: words.contains("clean"))
        body.step(0, snap: true)
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: Int(size.width * 2), height: Int(size.height * 2), mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]
        d.storageMode = .shared
        guard let to = kit.device.makeTexture(descriptor: d) else { exit(1) }
        func shoot(_ name: String) {
            r.draw(to: to, size: size, waits: true)
            save(to, folder.appending(path: "\(name)\(isDark ? "-dark" : "").png"))
        }
        func go(_ seconds: Float) { for _ in 0..<Int((seconds / rate).rounded()) { for _ in 0..<2 { body.step(rate / 2) } } }

        if words.contains("apps") {
            Task { await drawApps(r, size, to, go, shoot) }
            dispatchMain()
        }
        body.isStill = true
        body.step(0, snap: true)
        shoot("before")
        body.isStill = false
        if words.contains("dawn") {
            let language = words.lazy.compactMap(Language.init).first ?? .uz
            guard let data = try? Data(contentsOf: URL(filePath: "Resources/people.json")), let people = People(data), let dawn = DawnKit(kit, people, language) else { print("no people"); exit(1) }
            r.dawn = dawn
            body.dawn.begin(dawn.count, isStill: words.contains("still"))
            body.isStill = words.contains("still")
            // `at=3.7,11` draws only these.
            let few = words.lazy.filter { $0.hasPrefix("at=") }.first.map { $0.dropFirst(3).split(separator: ",").compactMap { Double($0) } }
            var at = few ?? [0.5, 1.2, 2, 3, 3.7, 4.4, 6, 7.7, 8.9, 9.1, 9.6, 11, 12.7, 14], times: [Double] = []
            while body.dawn.isBusy, few == nil || !at.isEmpty {
                for _ in 0..<2 { body.dawn.step(Double(rate / 2)); body.step(rate / 2, snap: body.isStill) }
                let isDue = at.first.map { body.dawn.bar >= $0 } == true
                guard few == nil || isDue else { continue }
                r.draw(to: to, size: size, waits: true)
                times.append(r.spent)
                if let next = at.first, isDue { at.removeFirst(); save(to, folder.appending(path: String(format: "bar-%04.1f", next) + (isDark ? "-dark" : "") + ".png")) }
            }
            print("dawn:", tell(times))
            if few != nil { exit(0) }
            r.dawn = nil
            r.letGo()
            go(6)
            body.isStill = true
            body.step(0, snap: true)
            shoot("after")
            exit(0)
        }
        // Pulled by a hand, and thrown.
        for i in 1...10 { body.turn.pull([Float(i) * 18, Float(i) * -4]); go(rate) }
        shoot("pulled")
        let first = LayerTurn(1, 1, 1)
        body.fling(first, way: 1, walk: CubeTurn.walks(from: first)[0])
        var times: [Double] = [], last = ""
        for i in 0..<400 where body.turn.isRunning {
            go(rate)
            let u = body.turn.now?.angle ?? 0
            r.draw(to: to, size: size, waits: true)
            times.append(r.spent)
            // In the middle of every turn.
            let name = "turn-\(i)"
            if abs(u) > 0.62, abs(u) < 0.98, last == "" { last = name; save(to, folder.appending(path: name + (isDark ? "-dark" : "") + ".png")) } else if abs(u) < 0.3 { last = "" }
        }
        print("turning:", tell(times))
        go(6)
        body.isStill = true
        body.step(0, snap: true)
        shoot("after")
        exit(0)
    }

    /// `apps`: those of this Mac that nobody opened for a month, on their tiles, whether every tile answers to the pointer with its own, and how near every picture comes to its own colours. Only reads.
    private static func drawApps(_ r: CubeRenderer, _ size: CGSize, _ to: MTLTexture, _ go: (Float) -> Void, _ shoot: (String) -> Void) async {
        let body = r.body, all = (try? await AppScanner(.live, runningApps: AppModel.runningApps(), fullAccess: false).scan { _ in }) ?? [], idle = AppWall.idle(all)
        print("\(all.count) apps, \(idle.count) of them not opened for a month")
        for a in idle { print("  ", Format.ago(a.opened) ?? "-", a.app.name) }
        print("without a day:", all.filter { !$0.isGone && $0.opened == nil }.map(\.app.name).joined(separator: ", "))
        guard !idle.isEmpty else { print("nothing to draw"); exit(1) }
        func seat(_ apps: some Collection<InstalledApp>, ticked: Set<Int> = []) {
            body.facts.apps = Dictionary(uniqueKeysWithValues: zip(AppWall.seats(apps.count), apps).enumerated().map { n, one in (one.0, CubeFacts.Tile(path: one.1.app.url.path, isTicked: ticked.contains(n))) })
        }
        seat(idle.prefix(AppWall.room))
        let began = CACurrentMediaTime()
        await withCheckedContinuation { done in r.paint(look: 0) { done.resume() } }
        print(String(format: "%d pictures in %.0f ms", body.painted.count, (CACurrentMediaTime() - began) * 1000))
        body.step(0, snap: true)
        shoot("apps")
        // Where each tile is seen, and what the cube says somebody points at there.
        let camera = body.camera(size), root = body.root
        var right = 0
        for (i, tile) in body.facts.apps {
            let p = root * SIMD4(body[.apps].at + CubeBody.place(i), 1)
            if body.hit(from: camera.eye, along: camera.ray(at: camera.point(of: [p.x, p.y, p.z]))) == .app(tile.path) { right += 1 }
        }
        let isRight = right == body.facts.apps.count
        print(isRight ? "every tile answers with its own app" : "WRONG: only \(right) of \(body.facts.apps.count) tiles answer with their own app")
        // The cube may light them, but it may not colour them.
        var shifts: [(name: String, by: Double)] = []
        for (i, tile) in body.facts.apps {
            guard let n = r.sheet.layers[tile.path] else { continue }
            let side = AppSheet.side
            var own = [UInt8](repeating: 0, count: side * side * 4), sum = 0.0, count = 0.0
            r.sheet.colors.getBytes(&own, bytesPerRow: side * 4, bytesPerImage: own.count, from: MTLRegionMake2D(0, 0, side, side), mipmapLevel: 0, slice: n)
            for v in stride(from: -0.3, through: 0.3, by: 0.1) {
                for u in stride(from: -0.3, through: 0.3, by: 0.1) {
                    let x = Float(u) * 0.25, y = Float(v) * 0.25, p = root * SIMD4(body[.apps].at + CubeBody.place(i) + (i % AppWall.row > 2 ? [0, y, -x] : [x, y, 0]), 1), at = camera.point(of: [p.x, p.y, p.z])
                    var seen = [UInt8](repeating: 0, count: 4)
                    to.getBytes(&seen, bytesPerRow: 4, from: MTLRegionMake2D(Int(at.x * 2), Int(at.y * 2), 1, 1), mipmapLevel: 0)
                    let o = (Int((0.5 - v) * Double(side)) * side + Int((u + 0.5) * Double(side))) * 4
                    // Only where the picture is even: a thin line that is made smaller is no other colour.
                    let isEven = own[o + 3] == 255 && [-8, 0, 8].allSatisfy { dy in [-8, 0, 8].allSatisfy { dx in (0..<4).allSatisfy { abs(Int(own[o + (dy * side + dx) * 4 + $0]) - Int(own[o + $0])) < 12 } } }
                    guard isEven else { continue }
                    // Blue comes first in the picture of the screen.
                    sum += (0..<3).reduce(0) { $0 + abs(Double(own[o + $1]) - Double(seen[2 - $1])) } / 3
                    count += 1
                }
            }
            shifts.append((String(format: "%2.0f points, ", count) + (tile.path as NSString).lastPathComponent, sum / max(1, count)))
        }
        for s in shifts.sorted(by: { $0.by > $1.by }) { print(String(format: "  %5.1f of 255 from its own colours: ", s.by), s.name) }
        // One after another it comes out and goes back, for a film: every second picture of the screen.
        var frame = 0
        func film(_ seconds: Float) { for _ in 0..<Int(seconds * 30) { go(rate * 2); shoot(String(format: "film-%03d", frame)); frame += 1 } }
        body.hover = .apps
        for i in [0, 8, 3].filter({ body.facts.apps.keys.contains($0) }) { body.pointed = i; film(0.8) }
        shoot("apps-pointed")
        (body.hover, body.pointed) = (nil, nil)
        film(0.6)
        seat(idle.prefix(8), ticked: [1, 3])
        go(2)
        shoot("apps-eight-two-ticked")
        exit(isRight ? 0 : 1)
    }

    // MARK: A hand

    static func trySwipe(_ model: AppModel) async {
        guard let window = NSApp.windows.first(where: \.canBecomeMain), let high = NSScreen.screens.first?.frame.height else { return print("no window") }
        var wrong = 0
        func check(_ isRight: Bool, _ word: String) { print(isRight ? "ok   " : "WRONG", word); if !isRight { wrong += 1 }; fflush(stdout) }
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        /// `phase` as Core Graphics counts: 1 begins, 2 goes on, 4 ends, and rolling on ends with 3.
        func post(_ dx: Double, _ dy: Double, _ phase: Int64, rolls: Bool = false) {
            guard let c = CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 2, wheel1: Int32(dy), wheel2: Int32(dx), wheel3: 0) else { return }
            c.location = CGPoint(x: window.frame.midX, y: high - window.frame.midY)
            c.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
            c.setIntegerValueField(rolls ? .scrollWheelEventMomentumPhase : .scrollWheelEventScrollPhase, value: phase)
            for field in [51, 91, 92] { CGEventField(rawValue: UInt32(field)).map { c.setIntegerValueField($0, value: Int64(window.windowNumber)) } }
            NSEvent(cgEvent: c).map { NSApp.postEvent($0, atStart: false) }
        }
        func swipe(_ dx: Double, _ dy: Double, _ n: Int = 16, rolls: Bool = false) async {
            post(0, 0, 1, rolls: rolls)
            for _ in 0..<n { post(dx, dy, 2, rolls: rolls); await wait(0.008) }
            post(0, 0, rolls ? 3 : 4, rolls: rolls)
            await wait(1.2)
        }
        await wait(1.5)
        func place() -> String { "\(model.current.rawValue)\(model.inside.list == nil ? "" : "/list")" }
        let from = place()
        await swipe(1, -12); check(place() == from, "a list is scrolled")
        await swipe(-14, 0); check(place() == from, "a swipe to the left")
        await swipe(4, 0, 8); check(place() == from, "a short one")
        await swipe(14, 0, rolls: true); check(place() == from, "what rolls on")
        await swipe(14, 1, 60); check(model.current != .home && model.inside.list == nil, "one swipe, however long, is one page: \(from) -> \(place())")
        await swipe(14, 1); check(model.current == .home, "the next one leads home")
        await swipe(14, 1); check(model.current == .home, "and there it stays")
        print(wrong == 0 ? "all right" : "\(wrong) wrong")
        fflush(stdout)
    }

    /// Points at the apps on the cube and presses them, on the first page and on the piece beside their list. Says how much was wrong.
    @discardableResult static func tryApps(_ model: AppModel) async -> Int {
        func find<V: NSView>(_ v: NSView?) -> V? { (v as? V) ?? v?.subviews.lazy.compactMap { find($0) }.first }
        guard let window = NSApp.windows.first(where: \.canBecomeMain), let canvas: CubeCanvas = find(window.contentView), let body = canvas.renderer?.body,
              let first = body.facts.apps.min(by: { $0.key < $1.key }), let last = body.facts.apps.max(by: { $0.key < $1.key }) else { print("no apps on the cube"); return 1 }
        let size = canvas.bounds.size
        var wrong = 0
        func check(_ isRight: Bool, _ word: String) { print(isRight ? "ok   " : "WRONG", word); if !isRight { wrong += 1 }; fflush(stdout) }
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        func place(_ p: SIMD3<Float>) -> CGPoint { let w = body.root * SIMD4(body[.apps].at + p, 1); return body.camera(size).point(of: [w.x, w.y, w.z]) }
        func press(_ p: CGPoint) async {
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                guard let e = NSEvent.mouseEvent(with: type, location: NSPoint(x: p.x, y: size.height - p.y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { continue }
                NSApp.postEvent(e, atStart: false)
                await wait(0.05)
            }
        }
        func point(_ i: Int, _ tile: CubeFacts.Tile) async {
            canvas.touch?.name(.app(tile.path), true); await wait(1)
            check(body.tiles[i].lift > 0.078 && body.tiles.indices.allSatisfy { $0 == i || body.tiles[$0].lift < 0.001 }, "the tile that is pointed at has come out, and no other")
        }
        /// The row of that app lights up, stands in sight then, and goes out again.
        func leads(_ path: String, _ word: String) async {
            let began = CACurrentMediaTime()
            while model.inside.lit == nil, CACurrentMediaTime() - began < 4 { await wait(0.02) }
            let rows = model.flat(.apps).apps, i = rows.firstIndex { $0.id == model.inside.lit }, view: NSScrollView? = find(window.contentView), seen = view?.documentVisibleRect ?? .zero
            let y = Double(i ?? 0) * 62 + 31 + (model.flat(.apps).gone.isEmpty ? 0 : 62)
            check(model.current == .apps && i.map { rows[$0].app.url.path } == path, "\(word): its own row lights up after \(String(format: "%.2f", CACurrentMediaTime() - began)) s")
            check(y > seen.minY && y < seen.maxY, "row \(i ?? -1) of \(rows.count) is in sight, at \(Int(y)) of \(Int(seen.minY)) to \(Int(seen.maxY))")
            await wait(1.7)
            check(model.inside.lit == nil && model.inside.goal == nil && model[.apps].selection.isEmpty, "and goes out, and nothing is ticked")
        }
        await wait(0.8)
        await point(first.key, first.value)
        await press(place(CubeBody.place(first.key)))
        await leads(first.value.path, "an app on the cube")
        // On the piece beside the list as well, whatever is chosen or searched for above it.
        await point(last.key, last.value)
        await press(place(CubeBody.place(last.key)))
        await leads(last.value.path, "an app beside the list")
        model.inside.query = "qqq"
        await wait(0.5)
        await press(place(CubeBody.place(last.key)))
        await leads(last.value.path, "an app that the search has left out")
        check(model.inside.query.isEmpty, "and the search is empty again")
        canvas.touch?.name(.app(last.value.path), false)
        await press(place([0, 0.5, 0])); await wait(1.2)
        check(model.current == .home, "the lid of the piece still leads home")
        return wrong
    }

    static func tryHand(_ model: AppModel) async {
        func find(_ v: NSView?) -> CubeCanvas? { (v as? CubeCanvas) ?? v?.subviews.lazy.compactMap(find).first }
        guard let window = NSApp.windows.first(where: \.canBecomeMain), let canvas = find(window.contentView), let body = canvas.renderer?.body else { return print("no cube") }
        // The hand takes hold above the name of the disk, which is a button of its own.
        let size = canvas.bounds.size, middle = CGPoint(x: size.width / 2, y: size.height / 2 - 40)
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        func post(_ type: NSEvent.EventType, _ p: CGPoint) {
            guard let e = NSEvent.mouseEvent(with: type, location: NSPoint(x: p.x, y: size.height - p.y), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { return }
            NSApp.postEvent(e, atStart: false)
        }
        func press(_ p: CGPoint) async { post(.leftMouseDown, p); await wait(0.05); post(.leftMouseUp, p) }
        func pull(_ by: CGSize, in time: Double, from: CGPoint, stops: Double = 0) async {
            post(.leftMouseDown, from)
            let n = max(4, Int(time * 60)), began = CACurrentMediaTime()
            var p = from
            for i in 1...n {
                await wait(max(0, began + time * Double(i) / Double(n) - CACurrentMediaTime()))
                p = CGPoint(x: from.x + by.width * Double(i) / Double(n), y: from.y + by.height * Double(i) / Double(n))
                post(.leftMouseDragged, p)
            }
            if stops > 0 { await wait(stops) }
            post(.leftMouseUp, p)
            await wait(0.05)
        }
        var wrong = 0
        func check(_ isRight: Bool, _ word: String) { print(isRight ? "ok   " : "WRONG", word); if !isRight { wrong += 1 }; fflush(stdout) }
        await wait(2)
        let camera = body.camera(size), root = body.root, w = root * SIMD4(body[.large].at + [0, 0.3, 0.5], 1), large = camera.point(of: [w.x, w.y, w.z])
        check(model.cubeStage == .found && model.current == .home, "the first page with something found")
        await press(large); await wait(1.2)
        check(model.current == .large, "a press opens the section")
        model.goHome(); await wait(1.5)
        await pull(CGSize(width: 3, height: 2), in: 0.1, from: large); await wait(1.2)
        check(model.current == .large, "a hand that slips by three points still presses")
        model.goHome(); await wait(1.5)
        wrong += await tryApps(model)
        model.goHome(); await wait(1.5)
        await pull(CGSize(width: 200, height: 30), in: 1, from: middle)
        check(!body.turn.isRunning && body.turn.yaw > 0.2 && model.current == .home, "a slow pull turns it a little and opens nothing")
        await wait(1.2)
        check(!body.turn.isBusy, "and it swings back")
        await pull(CGSize(width: 260, height: 0), in: 0.12, from: middle, stops: 0.3)
        check(!body.turn.isRunning, "a quick pull that is held at the end is no throw")
        await wait(1.2)
        await pull(CGSize(width: -260, height: 20), in: 0.12, from: middle)
        check(body.turn.isRunning, "a throw")
        await wait(1)
        check(canvas.touch?.isAway == true, "the names have gone")
        let began = CACurrentMediaTime()
        while body.turn.isRunning, CACurrentMediaTime() - began < 6 { await wait(0.02) }
        check((1.8...2.9).contains(CACurrentMediaTime() - began), "it ends by itself after \(CACurrentMediaTime() - began + 1) s")
        await wait(1)
        check(!body.turn.isBusy && canvas.touch?.isAway == false, "home, with its names")
        for (name, act, isRight) in [
            ("a press on the cube only ends it", { await press(middle) }, { model.current == .home }),
            ("a button does its work as well", { await press(CGPoint(x: 110, y: 15)) }, { model.current == .search }),
        ] as [(String, () async -> Void, () -> Bool)] {
            await pull(CGSize(width: 260, height: 0), in: 0.12, from: middle)
            await wait(0.8)
            let ran = body.turn.isRunning
            await act()
            await wait(0.5)
            check(ran && !body.turn.isRunning && isRight(), name)
            await wait(1)
            if model.current != .home { model.goHome(); await wait(1.5) }
        }
        model.scan(.home)
        await pull(CGSize(width: 260, height: 0), in: 0.12, from: middle)
        check(!body.turn.isRunning || model.cubeStage == .found, "nothing while the Mac is read")
        print(wrong == 0 ? "hand: right" : "hand: \(wrong) wrong"); fflush(stdout)
    }

    static func tryDawn(_ model: AppModel) async {
        func find(_ v: NSView?) -> CubeCanvas? { (v as? CubeCanvas) ?? v?.subviews.lazy.compactMap(find).first }
        func wait(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }
        func until(_ s: Double, _ isTrue: () -> Bool) async -> Bool {
            let end = CACurrentMediaTime() + s
            while !isTrue(), CACurrentMediaTime() < end { await wait(0.02) }
            return isTrue()
        }
        var wrong = 0
        func check(_ isRight: Bool, _ word: String) { print(isRight ? "ok   " : "WRONG", word); if !isRight { wrong += 1 }; fflush(stdout) }
        var main: NSWindow? { NSApp.windows.first { $0.isVisible && find($0.contentView) != nil } }
        var other: NSWindow? { NSApp.windows.first { $0.isVisible && $0.canBecomeMain && find($0.contentView) == nil } }
        var canvas: CubeCanvas? { find(main?.contentView) }
        func post(_ type: NSEvent.EventType, _ p: NSPoint, _ w: NSWindow) {
            guard let e = NSEvent.mouseEvent(with: type, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1) else { return }
            NSApp.postEvent(e, atStart: false)
        }
        func press(_ p: NSPoint, _ w: NSWindow) async { post(.leftMouseDown, p, w); await wait(0.03); post(.leftMouseUp, p, w); await wait(0.12) }
        func key(_ w: NSWindow) {
            guard let e = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, characters: "\u{1B}", charactersIgnoringModifiers: "\u{1B}", isARepeat: false, keyCode: 53) else { return }
            NSApp.postEvent(e, atStart: false)
        }
        func tap(_ times: Int, pause: Double = 0) async -> Bool {
            if other == nil, let menu = NSApp.mainMenu?.items.first?.submenu, let i = menu.items.firstIndex(where: { $0.keyEquivalent == "," }) { menu.performActionForItem(at: i) }
            _ = await until(3) { other != nil }
            await wait(0.8)
            guard let w = other else { return false }
            // The version stands in the lowest row but one.
            let p = NSPoint(x: 110, y: 101), view = w.contentView?.superview?.hitTest(p) ?? w.contentView
            func event(_ type: NSEvent.EventType) -> NSEvent? {
                NSEvent.mouseEvent(with: type, location: p, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: w.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)
            }
            // A window that is not in front keeps the first press for itself, so it is handed over directly.
            for _ in 0..<times {
                if let down = event(.leftMouseDown) { view?.mouseDown(with: down) }
                await wait(0.03)
                if let up = event(.leftMouseUp) { view?.mouseUp(with: up) }
                await wait(0.12 + pause)
            }
            return true
        }
        var dawn: CubeDawn? { canvas?.renderer?.body.dawn }
        var isRunning: Bool { dawn?.isRunning == true }
        await wait(1.5)
        check(await tap(6), "the settings are open")
        await wait(1.5)
        check(!isRunning && other != nil, "six presses do nothing")
        _ = await tap(1); await wait(0.5)
        check(!isRunning, "nor does one more after a while")
        _ = await tap(7, pause: 0.9); await wait(0.5)
        check(!isRunning, "nor do seven slow ones")
        _ = await tap(7)
        var began = CACurrentMediaTime()
        check(await until(4) { isRunning }, "seven presses begin it after \(String(format: "%.2f", CACurrentMediaTime() - began)) s")
        check(other == nil, "the settings have closed")
        await wait(2)
        check(canvas?.touch?.isAlone == true && canvas?.renderer?.dawn != nil, "the words of the page have gone")
        if let w = main { key(w) }
        check(await until(1.2) { dawn?.isBusy == false }, "a key ends it")
        await wait(0.5)
        check(canvas?.touch?.isAlone == false && canvas?.renderer?.dawn == nil && model.current == .home, "everything is as before, and its letters are let go")
        DawnCall.shared.ask(model.language)
        check(await until(4) { isRunning }, "and again")
        await wait(2.5)
        if let w = main { await press(NSPoint(x: w.frame.width / 2, y: w.frame.height / 2), w) }
        check(await until(1.2) { dawn?.isBusy == false }, "a press ends it")
        await wait(1)
        check(model.current == .home, "and opens nothing")
        model.current = .large
        await wait(1.5)
        _ = await tap(7)
        check(await until(5) { isRunning } && model.current == .home, "from another page it comes home first")
        await wait(1.5)
        // Without another window the app would quit.
        _ = await tap(0)
        // As for everybody else, whose cube is not drawn while nobody sees it. This window has been covered all along, so macOS has no news of it.
        CubeSurface.drawsWhenCovered = false
        let closed = main
        closed?.close()
        NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: closed)
        await wait(0.6)
        CubeSurface.drawsWhenCovered = true
        check(main == nil && CubeCanvas.isFree, "a closed window ends it at once")
        _ = await tap(7)
        check(await until(5) { isRunning }, "it opens the window that was closed")
        began = CACurrentMediaTime()
        let work = { var u = rusage(); getrusage(RUSAGE_SELF, &u); return Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6 }
        let before = work()
        var cards: [CubeDawn.Card] = []
        while isRunning, CACurrentMediaTime() - began < 45 {
            if let c = dawn?.card, cards.last != c { cards.append(c) }
            await wait(0.05)
        }
        let took = CACurrentMediaTime() - began
        check((28...38).contains(took), String(format: "alone it ends after %.1f s", took))
        check(cards.count >= 2, "\(cards.count) cards were there")
        print(String(format: "processor %.0f %%", (work() - before) / took * 100))
        await wait(1)
        check(canvas?.touch?.isAlone == false && canvas?.renderer?.dawn == nil, "and the page is back")
        let idle = work()
        await wait(5)
        print(String(format: "afterwards: processor %.1f %%", (work() - idle) / 5 * 100))
        model.scan(.home)
        _ = await tap(7)
        await wait(1)
        check(!isRunning || model.cubeStage == .found, "nothing while the Mac is read")
        print(wrong == 0 ? "dawn: right" : "dawn: \(wrong) wrong"); fflush(stdout)
    }

    static func tell(_ all: [Double]) -> String {
        let s = all.sorted()
        guard !s.isEmpty else { return "-" }
        return String(format: "%d pictures, half under %.2f ms, 99 of 100 under %.2f ms, longest %.2f ms", s.count, s[s.count / 2] * 1000, s[s.count * 99 / 100] * 1000, s[s.count - 1] * 1000)
    }
    static func facts(isClean: Bool) -> CubeFacts {
        var f = CubeFacts()
        (f.full, f.isChecked) = (0.78, true)
        guard !isClean else { return f }
        f.strips = [.junk: [.init(gb: 6), .init(gb: 2.4, age: 0.3)], .agents: [.init(gb: 4), .init(gb: 1.4, age: 0.5)], .large: [.init(gb: 12)], .developer: [.init(gb: 5, age: 0.2)]]
        f.holding = [.junk, .agents, .large, .developer]
        return f
    }
    static func save(_ t: MTLTexture, _ url: URL) {
        let row = t.width * 4
        var bytes = [UInt8](repeating: 0, count: row * t.height)
        t.getBytes(&bytes, bytesPerRow: row, from: MTLRegionMake2D(0, 0, t.width, t.height), mipmapLevel: 0)
        let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue
        guard let c = CGContext(data: &bytes, width: t.width, height: t.height, bitsPerComponent: 8, bytesPerRow: row, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info), let image = c.makeImage() else { return }
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: url)
    }
}
#endif
