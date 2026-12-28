#if DEBUG
import AppKit
import ChinniCore
import Metal
import simd

/// Pictures of the cube and how long the chip works on one, without a window: `Chinni --cube folder [dark] [clean] [980x660]`.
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

        body.isStill = true
        body.step(0, snap: true)
        shoot("before")
        body.isStill = false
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

    // MARK: A hand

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

    private static func tell(_ all: [Double]) -> String {
        let s = all.sorted()
        guard !s.isEmpty else { return "-" }
        return String(format: "%d pictures, half under %.2f ms, longest %.2f ms", s.count, s[s.count / 2] * 1000, s[s.count - 1] * 1000)
    }
    private static func facts(isClean: Bool) -> CubeFacts {
        var f = CubeFacts()
        (f.full, f.isChecked) = (0.78, true)
        f.apps = [0.9, 0.7, 0.55, 0.4, 0.33, 0.28, 0.2, 0.15, 0.1].map { .init(share: $0) }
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
