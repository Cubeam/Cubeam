import Foundation
import Testing
@testable import CubeamCore

/// What the panel in the menu bar says first, and what it offers to close.
@Suite struct PanelTests {
    private let now = Date.now
    private func app(_ pid: pid_t, _ name: String, gb: Double = 1, cpu: Double = 0, isSystem: Bool = false, tool: Tool? = nil) -> Program {
        Program(id: .init(pid: pid, start: 1), name: name, bundle: "/Applications/\(name).app", cpu: cpu, memory: Int64(gb * 1e9), isSystem: isSystem, tool: tool)
    }
    private func server(_ port: Int, days: Double, gb: Double = 1) -> Listener {
        Listener(port: port, process: .init(pid: pid_t(port), start: 1), tool: .vite, name: "node", project: "sayt", started: now.addingTimeInterval(-days * 86_400), memory: Int64(gb * 1e9), isUsed: false, isLocal: true)
    }
    private func hoursAgo(_ h: Double) -> Date { now.addingTimeInterval(-h * 3600) }

    @Test func onlyWhatNobodyUsesIsIdle() {
        var v = Vitals()
        var terminal = app(8, "Ghostty")
        terminal.hasGuests = true
        v.programs = [app(1, "Figma", gb: 1.2), app(2, "Xcode"), app(3, "Music"), app(4, "Zoom"), app(5, "Pages"), app(6, "Photoshop", cpu: 0.4), app(7, "claude", tool: .claude), terminal,
                      app(9, "Finder", isSystem: true), app(10, "Agent"), app(11, "Notes", gb: 0.02), app(12, "Slack", gb: 0.7)]
        v.wakers = [Waker(pid: 4, name: "Zoom", since: now, keepsScreen: true)]
        v.listeners = [server(3000, days: 2, gb: 0.6), server(3001, days: 0.2)]
        // Xcode was in front two hours ago; number 10 has no window of its own and is not listed.
        var seen = Dictionary(uniqueKeysWithValues: (1...12).filter { $0 != 10 }.map { (pid_t($0), hoursAgo(5)) })
        seen[2] = hoursAgo(2)
        let found = Idle.find(v, .init(seen: seen, sounding: [3], unsaved: [5]), now: now)
        #expect(found.map(\.id.pid) == [1, 12, 3000])
    }

    /// Each has a piece of the cube on the page of the memory. If they changed places at every look, the cube would be cut anew every two seconds.
    @Test func idleAppsKeepTheirPlaces() {
        var v = Vitals()
        let seen = Dictionary(uniqueKeysWithValues: (1...5).map { (pid_t($0), hoursAgo(5)) })
        func look(_ all: [Program], after: [Idler], sounding: Set<pid_t> = []) -> [Idler] { v.programs = all; return Idle.find(v, .init(seen: seen, sounding: sounding), after: after, now: now) }
        let first = look([app(1, "Figma", gb: 1.2), app(2, "Slack", gb: 1.1), app(3, "Notion", gb: 0.11)], after: [])
        #expect(first.map(\.id.pid) == [1, 2, 3])
        // Slack has outgrown Figma and stirred, Notion has shrunk a little, Pages is new and the heaviest of all.
        let second = look([app(1, "Figma", gb: 1.1), app(2, "Slack", gb: 1.3, cpu: 0.08), app(3, "Notion", gb: 0.09), app(4, "Pages", gb: 2), app(5, "Keynote", gb: 1, cpu: 0.08)], after: first)
        #expect(second.map(\.id.pid) == [1, 2, 3, 4])
        // Real work, or sound, takes it out at once.
        #expect(look([app(1, "Figma"), app(2, "Slack", cpu: 0.4), app(4, "Pages")], after: second, sounding: [1]).map(\.id.pid) == [4])
    }

    /// The row of everything that has a charge, as nobody has chosen anything.
    private func low(_ charges: Int, heat: Bool = true, fan: Bool = false, _ asked: [PanelPlan.Card: Bool] = [:]) -> [PanelPlan.Cell] {
        PanelPlan.rows(asked, on: .init(charges: charges, hasHeat: heat, hasFan: fan)).first { $0.id == 2 }?.cells ?? []
    }

    /// Whatever is joined to the Mac, the row of the charges has no hole in it.
    @Test func theRowOfTheChargesIsAlwaysFull() {
        #expect(low(3).map(\.card) == [.charge])
        #expect(low(1).map(\.width) == [248, 120])
        // The heat does not move when a mouse joins the Mac.
        #expect(low(2, fan: true) == low(1, fan: true))
        // A Mac without a battery, with nothing joined to it.
        #expect(low(0, fan: true).map(\.card) == [.heat, .fan])
        #expect(low(0).map(\.width) == [376])
        // Heat the Mac does not tell has no card.
        #expect(low(1, heat: false).map(\.card) == [.charge])
        #expect(low(0, heat: false).map(\.card) == [.charge])
    }

    /// Every choice on every Mac: what is ticked stands on the panel, what is not does not, no row has a hole, and the panel never outgrows its window.
    @Test func whateverIsChosenThePanelIsWhole() {
        typealias Card = PanelPlan.Card
        let words: [Bool?] = [nil, true, false], sure = [true, false]
        var wrong: [String] = [], seen = 0
        for charges in 0...4 { for heat in sure { for fan in sure { for trash in sure { for projects in sure {
            let mac = PanelPlan.Offer(charges: charges, hasHeat: heat, hasFan: fan, hasTrash: trash, hasProjects: projects), offered = PanelPlan.choice(on: mac)
            for processor in sure { for memory in sure { for net in sure { for a in words { for b in words { for c in words { for d in words {
                var asked: [Card: Bool] = [.processor: processor, .memory: memory, .net: net]
                asked[.charge] = a; asked[.heat] = b; asked[.trash] = c; asked[.projects] = d
                let rows = PanelPlan.rows(asked, on: mac), there = rows.flatMap(\.cells).map(\.card), shown = PanelPlan.shown(asked, on: mac)
                seen += 1
                let isOnce = Set(there) == shown && there.count == shown.count && there.contains(.disk)
                let isAsAsked = offered.allSatisfy { card in asked[card].map { $0 == shown.contains(card) } ?? true } && shown.allSatisfy { offered.contains($0) || $0 == .fan }
                let isFull = rows.allSatisfy { (r: PanelPlan.Row) -> Bool in
                    let widths = r.cells.map(\.width), sum = widths.reduce(0, +) + PanelPlan.gap * CGFloat(widths.count - 1)
                    return !widths.isEmpty && sum == PanelPlan.whole && widths.allSatisfy { $0 >= PanelPlan.narrow }
                }
                let isRight = isOnce && isAsAsked && isFull && rows.map(\.id) == rows.map(\.id).sorted() && PanelPlan.height(of: rows) <= 630
                if !isRight, wrong.count < 5 { wrong.append("\(asked) on \(mac): \(rows)") }
            } } } } } } }
        } } } } }
        #expect(wrong == [])
        #expect(seen == 5 * 16 * 8 * 81)
        #expect(PanelPlan.height(of: PanelPlan.rows([:], on: .init())) == 630)
    }

    @Test func aChosenCardTakesItsPlace() {
        // The heat beside three devices: two of them stay in the row.
        #expect(low(3, [.heat: true]).map(\.width) == [248, 120])
        #expect(PanelPlan.places(in: 376) == 3 && PanelPlan.places(in: 248) == 2 && PanelPlan.places(in: 120) == 1)
        #expect(low(1, [.trash: true]).map(\.card) == [.charge, .heat, .trash])
        #expect(low(1, [.trash: true]).map(\.width) == [120, 120, 120])
        #expect(low(1, [.trash: true, .charge: false]).map(\.width) == [184, 184])
        // What the charges leave goes to the heat, also when three of them were in its way.
        #expect(low(3, [.charge: false]).map(\.card) == [.heat])
        #expect(low(1, [.charge: false, .heat: false]).isEmpty)
        // Only the row that is empty goes, and the panel becomes lower by it.
        let rows = PanelPlan.rows([.net: false], on: .init(hasProjects: false))
        #expect(rows.map(\.id) == [0, 1, 2])
        #expect(PanelPlan.height(of: rows) == 484)
        #expect(PanelPlan.rows([.memory: false], on: .init())[1].cells.map(\.width) == [376])
    }

    /// With less room than devices the one that runs out is not the one that is left out.
    @Test func theOneThatRunsOutIsShown() {
        #expect(PanelPlan.fitting([false, false, false], in: 2) == [0, 1])
        #expect(PanelPlan.fitting([false, false, true], in: 2) == [0, 2])
        #expect(PanelPlan.fitting([false, true, true, false], in: 3) == [0, 1, 2])
        #expect(PanelPlan.fitting([false, true], in: 1) == [1])
        #expect(PanelPlan.fitting([false], in: 3) == [0])
        #expect(PanelPlan.fitting([], in: 3).isEmpty)
    }

    /// Two apps that hold about the same do not take turns in the card of the memory.
    @Test func theHeaviestKeepsItsPlace() {
        func top(_ all: [Program], before: pid_t? = nil) -> pid_t? { Program.heaviest(all, before: before.map { .init(pid: $0, start: 1) }, margin: 500_000_000)?.pid }
        let mac = app(9, "WindowServer", gb: 9, isSystem: true)
        #expect(top([app(1, "Safari", gb: 1.6), app(2, "Xcode", gb: 1.8), mac]) == 2)
        #expect(top([app(1, "Safari", gb: 1.6), app(2, "Xcode", gb: 1.8), mac], before: 1) == 1)
        #expect(top([app(1, "Safari", gb: 1.6), app(2, "Xcode", gb: 2.2), mac], before: 1) == 2)
        // The one that was named has been closed.
        #expect(top([app(2, "Xcode", gb: 1.8), mac], before: 1) == 2)
        #expect(top([mac], before: 1) == nil)
    }

    @Test func theHeatDoesNotTremble() {
        var shown = SensorReading(chip: 52), seen: Set<Double> = []
        for i in 0..<20 { var new = SensorReading(chip: 52 + (i % 2 == 0 ? 0.9 : -0.9)); new.settle(after: shown); shown = new; seen.insert(shown.chip!) }
        #expect(seen == [52])
        // It climbs slowly, and the figure follows it all the same.
        for i in 0..<40 { var new = SensorReading(chip: 52 + Double(i)); new.settle(after: shown); shown = new }
        #expect(abs(shown.chip! - 91) < 1.5)
        var gone = SensorReading()
        gone.settle(after: shown)
        #expect(gone.chip == nil)
    }

    @Test func oneIdleAppIsNoMatter() {
        #expect(!Idle.isWorth([.app(app(1, "Figma", gb: 3))]))
        #expect(!Idle.isWorth([.app(app(1, "Figma", gb: 0.2)), .app(app(2, "Slack", gb: 0.2))]))
        #expect(Idle.isWorth([.app(app(1, "Figma", gb: 0.4)), .server(server(3000, days: 2, gb: 0.2))]))
    }

    @Test func aToolInsideMakesAnAppBusy() {
        func running(_ pid: pid_t, _ path: String, owner: pid_t) -> Running { Running(id: .init(pid: pid, start: 1), name: (path as NSString).lastPathComponent, path: path, owner: owner) }
        let all = Program.gather([running(1, "/Applications/Ghostty.app/Contents/MacOS/ghostty", owner: 1), running(2, "/opt/homebrew/bin/fish", owner: 1),
                                  running(3, "/Applications/Figma.app/Contents/MacOS/Figma", owner: 3), running(4, "/Applications/Figma.app/Contents/Frameworks/Helper.app/Contents/MacOS/Helper", owner: 3),
                                  running(5, "/System/Library/Frameworks/WebKit.framework/com.apple.WebKit.GPU", owner: 3)], rate: [:], power: [:])
        #expect(all.first { $0.name == "Ghostty" }?.hasGuests == true)
        #expect(all.first { $0.name == "Figma" }?.hasGuests == false)
    }

    private func signs(load: Double = 0.1, _ programs: [Program] = []) -> Diagnosis.Signs {
        var s = Diagnosis.Signs()
        s.cores = 10; s.load = load; s.programs = programs
        s.memory = MemoryState(total: 16_000_000_000, apps: 6_000_000_000, wired: 0, compressed: 0, cached: 0, swap: 0, pressure: .calm)
        s.disk = DiskSpace(total: 500_000_000_000, free: 200_000_000_000)
        return s
    }

    @Test func saysTheWorstThingFirst() {
        let xcode = app(2, "Xcode", gb: 4, cpu: 7), idle: [Idler] = [.app(app(1, "Figma")), .app(app(3, "Slack"))]
        let freeze = Freeze(began: now, length: 4, moment: Moment(second: Second(), strain: .processor, programs: [xcode]))
        let mouse = Gadget(id: "m", name: "MX Master", kind: .mouse, charge: 9)
        #expect(Matter.of(signs(load: 0.8, [xcode]), freeze: freeze, idle: idle, gadgets: [mouse]) == .busy(xcode))
        #expect(Matter.of(signs(), freeze: freeze, idle: idle, gadgets: [mouse]) == .froze(freeze))
        #expect(Matter.of(signs(), idle: idle, gadgets: [mouse]) == .idle(idle))
        #expect(Matter.of(signs(), idle: [idle[0]], gadgets: [mouse]) == .low(mouse))
        #expect(Matter.of(signs(), idle: [idle[0]]) == .fine)
        var full = signs()
        full.disk = DiskSpace(total: 500_000_000_000, free: 2_000_000_000)
        #expect(Matter.of(full, idle: idle) == .ill(Diagnosis(cause: .disk, step: .clean)))
    }

    /// A tool may be in the middle of somebody's work, and the system's own work ends by itself: neither is offered for closing.
    @Test func aBusyToolIsNotOfferedForClosing() {
        let s = signs(load: 0.9, [app(7, "claude", cpu: 6, tool: .claude)])
        guard case .ill(let d) = Matter.of(s) else { Issue.record("expected a diagnosis"); return }
        #expect(d.cause == .processor)
    }

    @Test func showsOnlyRealAddresses() {
        #expect(OutsideAddress.read("84.54.71.9\n") == "84.54.71.9")
        #expect(OutsideAddress.read("2a05:45c6::1") == "2a05:45c6::1")
        #expect(OutsideAddress.read("<html>Kiring</html>") == nil)
        #expect(OutsideAddress.read("") == nil)
    }
}
