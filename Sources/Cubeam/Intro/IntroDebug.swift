#if DEBUG
import AppKit
import CubeamCore
import ImageIO
import Metal
import simd

/// The intro without a window: `Cubeam --intro folder 1920x1200 1.02,3.5,9 [light] [bare] [home=picture.png] [time] [many]`.
/// `bare`: no windows are open. `home=`: a picture in place of the live home page. `time`: how long the chip works, at the pace of the screen. `many`: as many windows as will ever light up.
@MainActor enum IntroDebug {
    /// A made-up desktop, 1920 by 1200.
    nonisolated static func sample(_ aspect: Double = 1.6, _ words: [String] = []) -> IntroOpening {
        func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> IntroOpening.Box { .init((x + w / 2 - 960) / 1200, (600 - y - h / 2) / 1200, w / 2400, h / 2400) }
        let some = [box(700, 430, 600, 500), box(1330, 190, 380, 300), box(130, 130, 760, 560)], many = (0..<IntroOpening.most).map { IntroOpening.Box(Double($0) * 0.08 - 0.45, Double($0) * 0.03 - 0.17, 0.3, 0.25) }
        return IntroOpening(aspect: aspect, corner: 16.0 / 1200, at: SIMD2((1085.0 - 960) / 1200, (600.0 - 262) / 1200), windows: words.contains("bare") ? [] : words.contains("many") ? many : some)
    }

    /// In the app itself: `CUBEAM_INTRO=1` plays it behind everything and in a small window, for which the start counts as the first. Only with a sandbox.
    /// `key`, `click`, `hang`, `close` do that after a second, `quit` and `shut` press ⌘Q and ⌘W, `away`, `screens`, `sleep`, `dark` and `space` tell this copy of it; `late` makes every picture late; `hold` leaves the last picture and the window of the app side by side. `CUBEAM_INTRO_SLOW=2.5`: as on a chip so much slower.
    nonisolated static let word = ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] == nil ? nil : ProcessInfo.processInfo.environment["CUBEAM_INTRO"]
    nonisolated static let slow = ProcessInfo.processInfo.environment["CUBEAM_INTRO_SLOW"].flatMap(Double.init) ?? 1
    nonisolated static func say(_ s: String) { FileHandle.standardError.write(Data("Intro \(String(format: "%.2f", ProcessInfo.processInfo.systemUptime)): \(s)\n".utf8)) }
    /// A screen only a little larger than the window, which does not stand in its middle.
    static func place(_ window: CGRect) -> CGRect { CGRect(x: window.minX - 40, y: window.minY - 90, width: window.width + 180, height: window.height + 130) }
    private static func press(_ letter: String, _ code: UInt16, _ with: NSEvent.ModifierFlags, _ window: NSWindow) {
        NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: with, timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil, characters: letter, charactersIgnoringModifiers: letter, isARepeat: false, keyCode: code).map { NSApp.postEvent($0, atStart: true) }
    }
    private static var hasActed = false
    static func act(_ window: NSWindow) {
        guard !hasActed, let word else { return }
        hasActed = true
        let time = ProcessInfo.processInfo.systemUptime
        switch word {
        case "key": press(" ", 49, [], window)
        case "quit": press("q", 12, .command, window)
        case "shut": press("w", 13, .command, window)
        // Told only to this copy: nothing happens to the screen or to the Mac.
        case "away": NotificationCenter.default.post(name: NSApplication.didResignActiveNotification, object: NSApp)
        case "screens": NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: NSApp)
        case "sleep": NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.willSleepNotification, object: NSWorkspace.shared)
        case "dark": NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.screensDidSleepNotification, object: NSWorkspace.shared)
        case "space": NSWorkspace.shared.notificationCenter.post(name: NSWorkspace.activeSpaceDidChangeNotification, object: NSWorkspace.shared)
        case "click": NSEvent.mouseEvent(with: .leftMouseDown, location: CGPoint(x: 50, y: 50), modifierFlags: [], timestamp: time, windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1).map { NSApp.postEvent($0, atStart: true) }
        case "hang": Thread.sleep(forTimeInterval: 4)
        case "close": NSApp.windows.first { $0.identifier?.rawValue.hasPrefix("main") == true }?.close()
        default: return
        }
        say("tried: \(word)")
    }

    private static var hasCompared = false, hasWatched = false
    /// In the middle of the film and with its blow: how far the tune is ahead of the picture. Only without a sound: `CUBEAM_MUSIC=mute:alone`.
    static func compare(_ sound: IntroSound, _ bar: Double, _ target: Double) {
        guard !hasCompared, bar >= IntroFilm.whole else { return }
        hasCompared = true
        say(String(format: "with the blow the tune is %.1f ms ahead of the film, %@", sound.ahead(of: bar * IntroFilm.bar - (target - CACurrentMediaTime())) * 1000, sound.facts))
    }
    /// When that picture is really on the screen.
    static func watch(_ to: any CAMetalDrawable, _ bar: Double, _ target: Double) {
        guard !hasWatched, bar >= IntroFilm.whole else { return }
        hasWatched = true
        to.addPresentedHandler { d in say(d.presentedTime == 0 ? "the picture of the blow was not shown" : String(format: "the picture of the blow is shown %.1f ms after its time", (d.presentedTime - target) * 1000)) }
    }
    /// After the hand-over: whether the tune rings on. `tail-off`, `tail-listen`, `tail-dawn`, `tail-away`, `tail-sleep`, `tail-dark`, `tail-close`, `tail-again`, `tail-app`, `tail-press` do that after two seconds.
    static func follow(_ sound: IntroSound?, _ main: NSWindow, again: @escaping () -> Void) {
        guard let sound else { return say("no sound") }
        self.again = again
        let began = ProcessInfo.processInfo.systemUptime
        Task { [weak sound] in
            for i in 1...9 {
                try? await Task.sleep(for: .seconds(1))
                guard let sound else { return }
                say(String(format: "%.1f s after the hand-over the tune is ", ProcessInfo.processInfo.systemUptime - began) + sound.facts)
                if i == 2 { stop(main) }
            }
        }
    }
    private static var again: () -> Void = {}, hasStopped = false
    private static func stop(_ main: NSWindow) {
        guard let word, word.hasPrefix("tail-"), !hasStopped else { return }
        hasStopped = true
        say("tried: \(word)")
        let space = NSWorkspace.shared.notificationCenter
        switch word {
        case "tail-off": Music.shared.isOn = false
        case "tail-listen": Music.shared.listen()
        case "tail-dawn": Music.shared.dawn { _ in }
        case "tail-away": NotificationCenter.default.post(name: NSApplication.didResignActiveNotification, object: NSApp)
        case "tail-sleep": space.post(name: NSWorkspace.willSleepNotification, object: NSWorkspace.shared)
        case "tail-dark": space.post(name: NSWorkspace.screensDidSleepNotification, object: NSWorkspace.shared)
        case "tail-close": main.close()
        case "tail-again": again()
        case "tail-press": NSEvent.mouseEvent(with: .leftMouseDown, location: CGPoint(x: 300, y: 200), modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: main.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1).map { NSApp.postEvent($0, atStart: true) }
        default: say("unknown")
        }
    }

    static func run(_ folder: URL, _ words: [String]) -> Never {
        let size = words.first?.split(separator: "x").compactMap { Int($0) } ?? [], bars = words.dropFirst().first?.split(separator: ",").compactMap { Double($0) } ?? []
        guard size.count == 2, let cube = CubeKit(), let first = CubeRenderer(kit: cube) else { print("no Metal, or no size"); exit(1) }
        let began = CACurrentMediaTime(), isDark = !words.contains("light")
        guard let kit = IntroKit(cube) else { print("the shader is wrong"); exit(1) }
        let made = CACurrentMediaTime()
        guard let paper = IntroPaper(kit, size[0], size[1]), let to = kit.texture(CubeKit.screen, size[0], size[1], isShared: true) else { exit(1) }
        print(String(format: "made in %.0f ms, its paper in %.1f", (made - began) * 1000, (CACurrentMediaTime() - made) * 1000))
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var place = IntroFilm.Place()
        place.aspect = Double(size[0]) / Double(size[1])
        let r = IntroRenderer(kit, paper, place, isDark: isDark), o = sample(place.aspect, words)
        r.meet(o, kit.grains(o))
        r.pointer = [o.at.x, o.at.y, 0]
        if let path = words.first(where: { $0.hasPrefix("home=") }) { r.home = picture(URL(filePath: String(path.dropFirst(5))), kit) } else {
            first.isDark = isDark
            first.body.facts.full = 0.6
            first.body.step(0, snap: true)
            r.home = kit.texture(CubeKit.screen, 2240, 1480)
            if let home = r.home { first.draw(to: home, size: place.window, waits: true) }
        }
        func shoot(_ bar: Double) -> Double {
            guard let b = kit.queue.makeCommandBuffer() else { exit(1) }
            r.draw(bar, to: to, with: b)
            b.commit()
            b.waitUntilCompleted()
            if let e = b.error { print(e); exit(1) }
            return (b.gpuEndTime - b.gpuStartTime) * 1000
        }
        if words.contains("time") {
            var all: [(bar: Double, ms: Double)] = []
            let start = CACurrentMediaTime()
            while Double(all.count) / 60 < IntroFilm.over * IntroFilm.bar {
                let due = start + Double(all.count) / 60, now = CACurrentMediaTime(), bar = Double(all.count) / 60 / IntroFilm.bar
                if due > now { Thread.sleep(forTimeInterval: due - now) }
                all.append((bar, shoot(bar)))
            }
            let s = all.map(\.ms).sorted(), worst = all.max { $0.ms < $1.ms }!
            print(String(format: "%d pictures: middle %.1f ms, 95%% %.1f, worst %.1f at bar %.2f, over 16.6 ms: %d", s.count, s[s.count / 2], s[s.count * 95 / 100], worst.ms, worst.bar, s.filter { $0 > 16.6 }.count))
            // One picture alone is late for reasons of its own, so the middle one of each stretch tells more.
            for from in stride(from: 0.0, to: IntroFilm.over, by: 0.25) {
                let part = all.filter { $0.bar >= from && $0.bar < from + 0.25 }.map(\.ms).sorted()
                if !part.isEmpty { print(String(format: "%.2f: %.1f, most %.1f", from, part[part.count / 2], part.last!), terminator: "  ") }
            }
            print("")
            exit(0)
        }
        for bar in bars {
            print(bar, String(format: "%.1f ms", shoot(bar)))
            CubeDebug.save(to, folder.appending(path: String(format: "%.3f.png", bar)))
        }
        exit(0)
    }
    private static func picture(_ url: URL, _ kit: IntroKit) -> MTLTexture? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil), let to = kit.texture(CubeKit.screen, image.width, image.height, isShared: true) else { return nil }
        let info = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let c = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info) else { return nil }
        c.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        to.replace(region: MTLRegionMake2D(0, 0, image.width, image.height), mipmapLevel: 0, withBytes: c.data!, bytesPerRow: image.width * 4)
        return to
    }
}
#endif
