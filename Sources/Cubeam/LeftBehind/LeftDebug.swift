#if DEBUG
import AppKit
import CubeamCore
import SwiftUI

/// Trials of the offers for apps in the Trash. Nothing appears on the screen.
enum LeftDebug {
    static var play: String? { ProcessInfo.processInfo.environment["CUBEAM_LEFT"] }
    private static func say(_ s: String) { print(String(format: "%.1f", ProcessInfo.processInfo.systemUptime.truncatingRemainder(dividingBy: 10_000)), s); fflush(stdout) }

    /// `CUBEAM_LEFT="sh mv …; until ask 90; yes; until done 30; undo"` with `CUBEAM_SANDBOX`, `CUBEAM_STORE` and `CUBEAM_ACCESS`, or `CUBEAM_LEFT="pictures /folder"`.
    @MainActor static func run(_ play: String) -> Never {
        if play.hasPrefix("pictures ") { draw(into: String(play.dropFirst(9))) }
        guard ProcessInfo.processInfo.environment["CUBEAM_SANDBOX"] != nil, ProcessInfo.processInfo.environment["CUBEAM_STORE"] != nil else { say("only in a sandbox"); exit(1) }
        let window = FinishedGuard(), left = LeftGuard(window)
        window.show = { say("window: \(words(window.scene))") }
        window.hide = { say("window closed, icon \(window.isApart ? "apart" : "whole")") }
        left.reload()
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1))
            for step in play.split(separator: ";").map({ $0.split(separator: " ").map(String.init) }) where !step.isEmpty {
                let number = step.last.flatMap(Double.init) ?? 0
                switch step[0] {
                case "wait": try? await Task.sleep(for: .seconds(number))
                case "until":
                    let end = Date.now.addingTimeInterval(number)
                    while Date.now < end, !words(window.scene).hasPrefix(step[1]) { try? await Task.sleep(for: .milliseconds(100)) }
                    say(words(window.scene).hasPrefix(step[1]) ? "\(step[1]) is here" : "NO \(step[1]) after \(Int(number)) s, but \(words(window.scene))")
                case "yes": left.yes()
                case "keep": left.keep()
                case "never": left.never()
                case "undo": left.undo()
                case "tick": for o in window.askedLeft { if let i = o.inner { window.chosen.insert(i.item) } }
                case "store": say("on \(left.store.isOn), kept \(left.store.kept.keys.sorted())")
                case "sh": say("$ " + step.dropFirst().joined(separator: " ")); _ = OwnName.run("/bin/sh", ["-c", step.dropFirst().joined(separator: " ")], limit: 60)
                default: say("? \(step[0])")
                }
            }
            exit(0)
        }
        RunLoop.main.run()
        exit(0)
    }
    private static func words(_ s: FinishedGuard.Scene?) -> String {
        guard case .left(let s) = s else { return s == nil ? "nothing" : "another" }
        func told(_ w: LeftText.Words) -> String { "\(w.title) / \(w.line)" }
        return switch s {
        case .ask(let o): "ask \(told(LeftText.ask(o)))"
        case .busy: "busy"
        case .done(let o): "done \(told(LeftText.done(o)))"
        case .undone(let b): "undone \(told(LeftText.undone(b)))"
        case .returned(let b): "returned \(told(LeftText.returned(b)))"
        case .trouble(_, let why): "trouble \(why)"
        }
    }

    @MainActor static func draw(into folder: String) -> Never {
        NSApplication.shared.setActivationPolicy(.prohibited)
        let mb = { (n: Double) in Int64(n * 1e6) }
        // Which file it is means nothing here, only that each is another.
        func app(_ name: String, _ stand: String) -> ThrownApp { ThrownApp(id: "x." + name, name: name, from: stand, to: stand, mark: FileMark(URL(filePath: stand))!, at: .now) }
        let one = app("Telegram", "/System/Applications/Messages.app")
        func part(_ n: String, _ size: Double, _ places: Int) -> LeftOffer.Part { .init(item: n, size: mb(size), places: places) }
        func offer(_ a: ThrownApp, _ size: Double, _ places: Int, inner: Double = 0, yours: Double = 0, staying: [Staying] = []) -> LeftOffer { LeftOffer(app: a, files: part(a.name, size, places), inner: inner > 0 ? part(a.name + "/", inner, 4) : nil, yours: yours > 0 ? part(a.name + "//", yours, 3) : nil, staying: staying) }
        let three = [offer(app("Figma", "/System/Applications/Notes.app"), 620, 31), offer(app("Spotify", "/System/Applications/Music.app"), 388, 12), offer(app("Zoom", "/System/Applications/FaceTime.app"), 92, 17)]
        var done = LeftOutcome(), partly = LeftOutcome(), back = LeftReturn(), some = LeftReturn()
        (done.apps, done.size) = ([one], mb(412)); partly = done; partly.stayed = 3
        (back.apps, back.size) = ([one], mb(412)); some = back; some.isPartial = true
        let long = app("Adobe Photoshop Elements 2026 Editor", "/System/Applications/Photos.app")
        // Made anew for each language: a reason is a finished sentence.
        var scenes: [(String, LeftScene)] { [
            ("1-taklif", .ask([offer(one, 412, 23)])), ("2-ichki", .ask([offer(one, 412, 23, inner: 1300, yours: 96, staying: [Staying(why: .shared, size: mb(14), path: "/x"), Staying(why: .unknown, size: 812, path: "/y")])])), ("3-uchta", .ask(three)),
            ("4-kochirildi", .done(done)), ("5-qisman", .done(partly)), ("6-qaytdi", .returned(back)), ("7-qisman-qaytdi", .returned(some)), ("8-ortga", .undone(back)),
            ("9-kochirilmoqda", .busy(isBack: false)), ("10-kochmadi", .trouble(isBack: false, SafetyError.appIsRunning.localizedDescription)), ("11-uzun", .ask([offer(long, 2140, 48)]))] }
        var pictures: [FileMark: CGImage] = [:]
        for a in [one, long] { pictures[a.mark] = AppPictures.draw(NSWorkspace.shared.icon(forFile: a.from), LeftView.icon * 2) }
        try? FileManager.default.createDirectory(atPath: folder, withIntermediateDirectories: true)
        for language in Language.allCases {
            Language.current = language
            for isDark in [false, true] {
                FinishedDebug.shoot("\(folder)/12-sozlama-\(language.rawValue)-\(isDark ? "dark" : "light").png",
                                    SettingsView.menuBarPage.environment(AppModel()).environment(\.locale, language.locale).font(.ui(.body)).toggleStyle(.switch).background(Ground(light: 0.957, dark: 0.088)), 520, NSAppearance(named: isDark ? .darkAqua : .aqua)!)
                for (name, scene) in scenes {
                    let g = FinishedGuard(), left = LeftGuard(g)
                    left.pretend(pictures)
                    g.pretend(.left(scene))
                    FinishedDebug.shoot("\(folder)/\(name)-\(language.rawValue)-\(isDark ? "dark" : "light").png",
                                        FinishedView().environment(g).environment(left).environment(\.locale, language.locale).padding(20).background(isDark ? Color(hex: 0x26355a) : Color(hex: 0xa2bbe8)), FinishedPanel.width + 40, NSAppearance(named: isDark ? .darkAqua : .aqua)!)
                }
            }
        }
        exit(0)
    }
}
#endif
