#if DEBUG
import AppKit
import CubeamCore
import Metal
import simd

/// Pictures of the cube and how long the chip works on one, without a window: `Cubeam --cube folder [apps] [columns] [dawn] [dark] [clean] [980x660] [uz|ru|en]`.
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
            Task { await drawApps(r, size, go, shoot) }
            dispatchMain()
        }
        if words.contains("columns") { drawColumns(r, size, shoot) }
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

    /// `columns`: a made-up disk opens, somebody goes into a folder, up again and home. A picture at every turn of it, without the names.
    private static func drawColumns(_ r: CubeRenderer, _ size: CGSize, _ shoot: (String) -> Void) -> Never {
        func facts(_ sizes: [Float], way: [Int], from id: Int, free: Int? = nil) -> InsideFacts {
            var f = InsideFacts(from: .disk)
            f.layers = sizes.enumerated().map { .init(id: id + $0, share: $1, isFree: $0 == free, isRest: sizes.count == 9 && $0 == 8) }
            f.way = way
            return f
        }
        let body = r.body, inside = r.inside, disk = facts([1, 0.59, 0.41, 0.39, 0.31, 0.26, 0.15, 0.12, 0.11], way: [0], from: 1, free: 1), folder = facts([1, 0.81, 0.71, 0.25, 0.22, 0.16, 0.13, 0.07, 0.49], way: [0, 1], from: 20)
        inside.size = size
        var times: [Double] = []
        func go(_ name: String, _ facts: InsideFacts?, _ stops: [Float]) {
            inside.facts = facts
            var time: Float = 0
            for stop in stops {
                while time < stop - rate / 2 {
                    for _ in 0..<2 {
                        body.step(rate / 2)
                        let p = body.root * SIMD4(body[.disk].at, 1)
                        inside.step(rate / 2, home: .init(p: [p.x, p.y, p.z], q: body.pose, size: 0.5))
                    }
                    time += rate
                }
                shoot(String(format: "columns-%@-%.2f", name, stop))
                times.append(r.spent)
            }
        }
        go("1-open", disk, [0.2, 0.45, 0.7, 0.85, 1.05, 1.3, 2.6])
        var picked = disk
        picked.picked = 3
        go("2-picked", picked, [1.2])
        inside.hover = .layer(4)
        inside.held = .layer(4)
        go("3-pressed", disk, [1.2])
        (inside.hover, inside.held) = (nil, nil)
        go("4-into", folder, [0.08, 0.2, 0.4, 1.6])
        go("5-up", disk, [0.08, 0.2, 0.34, 0.5, 1.6])
        var small = disk
        (small.view, small.picked) = (.all, 9)
        go("6-list", small, [1.2])
        go("7-home", nil, [0.15, 0.3, 0.5, 1.4])
        print("columns:", tell(times))
        exit(0)
    }

    /// `apps`: those of this Mac that nobody opened for a month, on their tiles, and whether every tile answers to the pointer with its own. Only reads.
    private static func drawApps(_ r: CubeRenderer, _ size: CGSize, _ go: (Float) -> Void, _ shoot: (String) -> Void) async {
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
            let c = i % AppWall.row, x = Float(c % 3 - 1) * CubeBody.pitch, y = Float(1 - i / AppWall.row) * CubeBody.pitch, p = root * SIMD4(body[.apps].at + (c > 2 ? [0.53, y, -x] : [x, y, 0.53]), 1)
            if body.hit(from: camera.eye, along: camera.ray(at: camera.point(of: [p.x, p.y, p.z]))) == .app(tile.path) { right += 1 }
        }
        let isRight = right == body.facts.apps.count
        print(isRight ? "every tile answers with its own app" : "WRONG: only \(right) of \(body.facts.apps.count) tiles answer with their own app")
        body.hover = .apps
        body.pointed = body.facts.apps.keys.contains(8) ? 8 : body.facts.apps.keys.min()
        go(0.12)
        shoot("apps-wave")
        go(1.5)
        shoot("apps-pointed")
        (body.hover, body.pointed) = (nil, nil)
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

    static func tryHand(_ model: AppModel) async {
        func find(_ v: NSView?) -> CubeCanvas? { (v as? CubeCanvas) ?? v?.subviews.lazy.compactMap(find).first }
        guard let window = NSApp.windows.first(where: \.canBecomeMain), let canvas = find(window.contentView), let body = canvas.renderer?.body else { return print("no cube") }
        let size = canvas.bounds.size, middle = CGPoint(x: size.width / 2, y: size.height / 2)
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
        if let (seat, tile) = body.facts.apps.min(by: { $0.key < $1.key }) {
            let c = seat % AppWall.row, x = Float(c % 3 - 1) * CubeBody.pitch, y = Float(1 - seat / AppWall.row) * CubeBody.pitch, w = root * SIMD4(body[.apps].at + (c > 2 ? [0.53, y, -x] : [x, y, 0.53]), 1)
            await press(camera.point(of: [w.x, w.y, w.z])); await wait(1.2)
            check(model.current == .apps && model.flat(.apps).apps.first?.app.url.path == tile.path, "an app on the cube stands on top of the list")
            model.goHome(); await wait(1.5)
        }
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

    private static func tell(_ all: [Double]) -> String {
        let s = all.sorted()
        guard !s.isEmpty else { return "-" }
        return String(format: "%d pictures, half under %.2f ms, 99 of 100 under %.2f ms, longest %.2f ms", s.count, s[s.count / 2] * 1000, s[s.count * 99 / 100] * 1000, s[s.count - 1] * 1000)
    }
    private static func facts(isClean: Bool) -> CubeFacts {
        var f = CubeFacts()
        (f.full, f.isChecked) = (0.78, true)
        guard !isClean else { return f }
        f.strips = CubeFacts.greeting.strips
        f.holding = CubeFacts.greeting.holding
        return f
    }
    private static func save(_ t: MTLTexture, _ url: URL) {
        let row = t.width * 4
        var bytes = [UInt8](repeating: 0, count: row * t.height)
        t.getBytes(&bytes, bytesPerRow: row, from: MTLRegionMake2D(0, 0, t.width, t.height), mipmapLevel: 0)
        let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.noneSkipFirst.rawValue
        guard let c = CGContext(data: &bytes, width: t.width, height: t.height, bitsPerComponent: 8, bytesPerRow: row, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info), let image = c.makeImage() else { return }
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: url)
    }
}
#endif
