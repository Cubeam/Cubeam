import Foundation
import Synchronization
import Testing
@testable import CubeamCore

/// What the disk page shows while the disk is read: nothing in it may turn out to be wrong at the end.
@Suite struct RisingTests {
    private final class Heard: Sendable {
        let all = Mutex<[Rising]>([])
        func add(_ r: Rising) { all.withLock { $0.append(r) } }
    }
    private func read(_ s: Sandbox, slow: useconds_t = 0, isQuiet: Bool = false) async throws -> (map: DiskMap, heard: [Rising]) {
        var scanner = DiskMapScanner(s.workspace, fullAccess: true)
        let heard = Heard()
        if slow > 0 { scanner.list = { a, b, c, d, e, f in usleep(slow); return Census.lister(a, b, c, d, e, f) } }
        let found = try await scanner.read(since: .now.addingTimeInterval(-86400), disk: DiskSpace(total: 900_000_000, free: 100_000_000), isQuiet: isQuiet, rising: { heard.add($0) }) { _ in }
        return (found.map, heard.all.withLock { $0 })
    }
    private func fill(_ s: Sandbox) throws {
        for i in 0..<30 { try s.file("Movies/trip \(i)/a.mov", bytes: 200_000); try s.file("Projects/shop/src/\(i)/x.bin", bytes: 90_000) }
        try s.file("Library/Caches/ru.keepcoder.Telegram/x", bytes: 2_000_000)
        try s.file(".cache/huggingface/hub/m.bin", bytes: 3_000_000)
        try s.file("Library/Developer/CoreSimulator/Devices/a/b.bin", bytes: 2_500_000)
        try s.file("film.mov", bytes: 4_000_000)
        try s.file("note.txt", bytes: 200)
        try s.file("Tiny/a", bytes: 5_000)
        try s.file("Tool.app/Contents/MacOS/Tool", bytes: 2_200_000, in: s.root.appending(path: "Applications"))
        try s.file("Other.app/Contents/MacOS/Other", bytes: 2_100_000, in: s.root.appending(path: "Applications"))
        // One file in two folders, and copies that share their blocks.
        let one = try s.file("Work/one.bin", bytes: 5_000_000), home = s.workspace.home
        try s.file("Second/own.bin", bytes: 1_800_000)
        try s.fm.linkItem(at: one, to: home.appending(path: "Work/same.bin"))
        try s.fm.linkItem(at: one, to: home.appending(path: "Second/same.bin"))
        try s.fm.copyItem(at: one, to: home.appending(path: "Second/clone.bin"))
    }

    /// Several threads, a file that lies in two folders, copies, a closed folder: what is said to be counted has the size and the name it has on the map.
    @Test(arguments: [false, true]) func whatIsDoneStays(_ isQuiet: Bool) async throws {
        let s = try Sandbox()
        try fill(s)
        try s.file("Shut/in/x.bin", bytes: 1_500_000)
        try s.file("Shut/y.bin", bytes: 1_500_000)
        let shut = s.workspace.home.appending(path: "Shut/in")
        try s.fm.setAttributes([.posixPermissions: 0], ofItemAtPath: shut.path)
        defer { try? s.fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: shut.path) }
        let (map, heard) = try await read(s, slow: 25_000, isQuiet: isQuiet)
        let last = try #require(heard.last), final = map.names.things(in: map.names.disk(map)).filter { [.folder, .file].contains($0.kind) }
        func key(_ t: DiskThing) -> Set<String> { Set(t.paths) }
        #expect(heard.count > 3 && last.items.allSatisfy(\.isDone))
        // "All is counted" is said at the end, never taken back, and then no size changes any more.
        #expect(last.isCounted && !heard[0].isCounted)
        for r in heard where r.isCounted { #expect(r.sum == last.sum && r.items.map(\.thing.size) == last.items.map(\.thing.size)) }
        // On a disk of less than 5 GB the map shows smaller things too. Nobody has such a disk.
        #expect(Set(last.items.map { key($0.thing) }) == Set(final.filter { $0.size >= Rising.least }.map(key)))
        for r in heard {
            #expect(r.items.map(\.thing.size) == r.items.map(\.thing.size).sorted(by: >) && Set(r.items.map(\.id)).count == r.items.count)
            for i in r.items {
                // A place that is found later belongs to the same thing.
                let t = try #require(final.first { key($0).isSuperset(of: key(i.thing)) }, "\(i.thing.paths)")
                #expect(i.isDone ? i.thing.size == t.size && i.thing.name == t.name : i.thing.size <= t.size, "\(i.thing.paths)")
            }
        }
        for (a, b) in zip(heard, heard.dropFirst()) {
            #expect(a.sum <= b.sum && a.entries <= b.entries)
            for i in a.items { let j = try #require(b.items.first { $0.id == i.id }); #expect(i.thing.size <= j.thing.size && (!i.isDone || j.isDone)) }
        }
        #expect(last.sum == map.root.children.filter { [.home, .folder].contains($0.kind) }.reduce(0) { $0 + $1.size })
    }

    /// The one name that changes at the end: the folder of the apps, and `/opt`, when a single thing lies in it. The size stays, and other folders keep their names.
    @Test func onlyTheFolderOfOneAppIsNamedAnew() async throws {
        let s = try Sandbox()
        try s.file("Tool.app/Contents/MacOS/Tool", bytes: 3_000_000, in: s.root.appending(path: "Applications"))
        try s.file("Movies/Trip/a.mov", bytes: 5_000_000)
        let (map, heard) = try await read(s, slow: 3000), last = try #require(heard.last)
        let final = map.names.things(in: map.names.disk(map)).filter { [.folder, .file].contains($0.kind) }
        #expect(last.items.map { $0.thing.places[0].name } == ["Movies", "Applications"] && final.map { $0.places[0].name } == ["Movies", "Tool.app"])
        #expect(last.items.map(\.thing.size) == final.map(\.size))
    }

    /// Whoever does not follow gets the same map.
    @Test func followingChangesNothing() async throws {
        let s = try Sandbox()
        try fill(s)
        func text(_ n: DiskNode) -> String { "\(n.path) \(n.size) \(n.count) [" + n.children.map(text).sorted().joined(separator: ",") + "]" }
        let with = try await read(s).map
        let without = try await DiskMapScanner(s.workspace, fullAccess: true).read(since: .now.addingTimeInterval(-86400), disk: DiskSpace(total: 900_000_000, free: 100_000_000)) { _ in }.map
        #expect(text(with.root) == text(without.root) && with.closed == without.closed)
    }

    /// Where the name alone tells whether a folder is one file, macOS says the same, whatever the folder is called.
    @Test func theNameAloneTellsWhatIsNoBundle() throws {
        let s = try Sandbox(), m = s.fm, home = s.workspace.home
        let names = ["Movies", ".git", ".app", "..a", "a.", "a..", "Tool.app", "TOOL.APP", "x.photoslibrary", "node.js", "v1.2.3", "a.b c", "a b.rtfd", "one.two.bundle", "plug.kext", "x.xcdatamodeld", "Ş.Ö", "app", ".hidden.app", "com.apple.TCC", "x.appex", "x.prefPane", "x.workflow", "-.-", "a:b.pages"]
        for name in names {
            let at = home.appending(path: name, directoryHint: .isDirectory)
            try m.createDirectory(at: at, withIntermediateDirectories: true)
            if let told = LargeFileScanner.isOneFile(named: name) { #expect(told == LargeFileScanner.isOneFile(URL(filePath: at.path)), "\(name)") }
        }
        #expect(LargeFileScanner.isOneFile(named: "Tool.app") == true && LargeFileScanner.isOneFile(named: ".app") == false && LargeFileScanner.isOneFile(named: "Movies") == false && LargeFileScanner.isOneFile(named: "x.appex") == nil)
    }

    /// The map as it was made until now, folder by folder and with a question about each of them, and the one of today: the same things in the same order.
    @Test func theMapIsTheOneItWas() async throws {
        let s = try Sandbox(), home = s.workspace.home.path
        try fill(s)
        for name in ["a.b/c.d/e", "One.bundle/In.app/x", "Two.app/Contents/Frameworks/Q.framework/y", "Plug.kext/Contents/Inner.bundle/z", "Set.xcdatamodeld/One.xcdatamodel/w", "node.js/lib.so/v", "Same 1.d/t", "Same 2.d/t", ".hidden.app/deep/u", "Fly.rtfd/m"] {
            for i in 0..<3 { try s.file("Mixed/\(name) \(i)/x.bin", bytes: 1_200_000 + i * 8192) }
        }
        let map = try await read(s).map
        /// Straight from the disk: nothing but the rule itself.
        func check(_ n: DiskNode) throws {
            guard !n.path.isEmpty, n.kind != .home else { return try n.children.forEach(check) }
            var isFolder: ObjCBool = false
            #expect(s.fm.fileExists(atPath: n.path, isDirectory: &isFolder))
            let isPiece = !isFolder.boolValue || LargeFileScanner.isOneFile(URL(filePath: n.path))
            #expect(n.kind == (isPiece ? .file : .folder) && (!isPiece || n.children.isEmpty), "\(n.path.dropFirst(home.count))")
            if isFolder.boolValue { #expect(n.size <= (try TreeWalker.measure(URL(filePath: n.path)).size) + 6_000_000) }
            let sizes = n.children.filter { $0.kind != .small }.map(\.size)
            #expect(sizes == sizes.sorted(by: >))
            if !n.children.isEmpty { #expect(n.children.reduce(0) { $0 + $1.size } <= n.size) }
            try n.children.forEach(check)
        }
        try check(map.root)
        func all(_ n: DiskNode) -> [DiskNode] { [n] + n.children.flatMap(all) }
        let nodes = all(map.root)
        #expect(Set(nodes.map(\.id)).count == nodes.count && nodes.contains { $0.name == "One.bundle" && $0.kind == .file } && nodes.contains { $0.name == "e 0" } && !nodes.contains { $0.name.hasPrefix("In.app") })
    }

    /// macOS's own folders are read together with the others: they weigh what they did when they were measured by themselves, and nothing else changes by it.
    @Test(arguments: [0, 3]) func whatIsOnlyAddedUpChangesNothingElse(_ helpers: Int) throws {
        let s = try Sandbox(), root = s.root.appending(path: "own")
        try fill(s)
        let one = try s.file("db/a/one.bin", bytes: 700_000, in: root)
        for i in 0..<40 { try s.file("db/\(i)/x/y.bin", bytes: 9_000 + i * 4096, in: root) }
        try s.fm.linkItem(at: one, to: root.appending(path: "db/same.bin"))
        try s.fm.copyItem(at: one, to: root.appending(path: "db/clone.bin"))
        try s.file("db/shut/z.bin", bytes: 90_000, in: root)
        let shut = root.appending(path: "db/shut")
        try s.fm.setAttributes([.posixPermissions: 0], ofItemAtPath: shut.path)
        defer { try? s.fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: shut.path) }
        let owners = DiskOwners(s.workspace), heard = Heard()
        func census(_ hasOwn: Bool) throws -> Census {
            let c = Census(skipping: [], days: nil, meter: ProgressMeter { _ in }, follower: Follower(names: DiskNames(owners), tell: { heard.add($0) }))
            c.add(s.workspace.home)
            if hasOwn { c.addOwn(root.path); c.addOwn("/nowhere/at/all") }
            try c.run(helpers: helpers)
            c.tellAll()
            return c
        }
        func text(_ n: DiskNode) -> String { "\(n.kind) \(n.path) \(n.size) \(n.count) [" + n.children.map(text).sorted().joined(separator: ",") + "]" }
        let alone = try TreeWalker.measure(root).size
        let without = try census(false), seen = heard.all.withLock { $0.last?.entries ?? 0 }, with = try census(true)
        #expect(without.own == 0 && with.own == alone && with.own > 700_000)
        let a = without.map(owners, disk: nil), b = with.map(owners, disk: nil)
        #expect(text(a.root) == text(b.root) && a.closed == b.closed && b.closed == 0)
        #expect(heard.all.withLock { $0.last?.entries ?? 0 } > seen + 80)
    }

    /// Stopped after the last folder, before the map is there: nothing comes of it.
    @Test func itCanBeStoppedAtTheVeryEnd() async throws {
        let s = try Sandbox()
        try fill(s)
        let scanner = DiskMapScanner(s.workspace, fullAccess: true), task = Mutex<Task<DiskMap, any Error>?>(nil)
        let began = Task { try await scanner.read(since: .now, disk: DiskSpace(total: 900_000_000, free: 100_000_000), rising: { r in
            // The last thing that is told has no folder in it.
            if r.path.isEmpty { while task.withLock({ $0 }) == nil { usleep(200) }; task.withLock { $0?.cancel() } }
        }) { _ in }.map }
        task.withLock { $0 = began }
        await #expect(throws: CancellationError.self) { _ = try await began.value }
    }

    @Test func theVolumeTellsHowMuchItHolds() throws {
        #expect(try #require(Rising.entries(beside: NSTemporaryDirectory())) > 1000)
        #expect(Rising.entries(beside: "/nowhere/at/all") == nil)
    }
}

/// Where the cubes stand while the disk is read, and how they come to where they stay.
@Suite struct GrowingTests {
    private static let units = [71.875, 82.857142857]
    private func need(_ gb: Double) -> Double { gb >= 1000 ? 37 : gb >= 100 ? 29 : 21.2 }
    private func fits(_ size: Double, _ points: Double) -> Bool { points >= need(size) }
    private func name(_ i: Int?) -> Orbits.Name { .init(wide: i.map { $0 % 5 == 0 ? 63 : $0 % 3 == 0 ? 24 : 45 } ?? 30, high: 10) }
    private func name(_ k: Growing.Key) -> Orbits.Name { if case .thing(let i) = k { name(i) } else { name(nil) } }
    private let own = Orbits.Name(wide: 46, high: 18)
    /// One folder after the other, as the reading goes: each grows for a while and is done.
    private func grow(_ kind: String, _ n: Int, _ unit: Double, isStill: Bool = false, homes: [String: OrbitHomes.Home] = [:], each: (inout Growing, Double) -> Void = { _, _ in }) -> (Growing, [Double]) {
        let sizes = (0..<n).map(OrbitsTests.kinds[kind]!), whole = sizes.reduce(0, +) * 1.3
        // In an order that has nothing to do with the sizes.
        let order = (0..<n).sorted { ($0 * 7919 + 13) % 1009 < ($1 * 7919 + 13) % 1009 }
        var g = Growing(whole: whole, unit: unit, own: own, homes: homes, isStill: isStill)
        for tick in 0...80 {
            let at = min(1, Double(tick) / 60) * Double(n)
            g.take(order.enumerated().compactMap { k, i in
                let part = min(1, at - Double(k))
                return part > 0 ? .init(id: i, paths: ["/\(i)"], size: sizes[i] * part, isDone: part >= 1) : nil
            }, fits: fits, name: { k, _ in name(k) })
            for _ in 0..<6 { g.step(1.0 / 60); each(&g, unit) }
        }
        return (g, sizes)
    }
    private static let cases = ["even", "halves", "thirds", "giant", "twins", "steps", "roots"].flatMap { k in [1, 2, 3, 5, 8, 9, 14, 40, 140].map { (k, $0) } }

    /// Cubes never go backwards, never jump, and what is shown is what was counted.
    @Test(arguments: cases, units) func itGrowsCalmly(_ given: (String, Int), _ unit: Double) {
        var was: [Growing.Key: Growing.Cube] = [:], jumps = 0
        let (g, sizes) = grow(given.0, given.1, unit) { g, _ in
            for c in g.cubes {
                if let w = was[c.id], !c.leaves, !w.leaves, abs(c.angle - w.angle) * c.radius > 0.012 || abs(c.radius - w.radius) > 0.004 { jumps += 1 }
                #expect(c.radius >= Orbits.near && c.radius <= Orbits.far && c.edge.isFinite && c.angle.isFinite)
            }
            was = Dictionary(uniqueKeysWithValues: g.cubes.map { ($0.id, $0) })
        }
        #expect(jumps == 0)
        #expect(!g.cubes.isEmpty && g.cubes.count <= Orbits.most + 1 && g.cubes.allSatisfy { $0.come > 0.9 })
        #expect(g.cubes.filter { $0.id != .rest }.allSatisfy { $0.isDone && $0.ink > 0.9 && $0.lit < 0.1 })
        #expect(g.cubes.reduce(0) { $0 + $1.size } <= sizes.reduce(0, +) * 1.0001)
    }

    /// At the end nothing overlaps, for as long as they travel, and nobody who was there is lost.
    @Test(arguments: cases, units) func itSettlesWithRoom(_ given: (String, Int), _ unit: Double) {
        let (g, sizes) = grow(given.0, given.1, unit), n = sizes.count
        let o = Orbits(sizes, whole: sizes.reduce(0, +) * 1.3, unit: unit, own: own, fits: { fits(sizes[$0], $1) }, name: { i, _ in name(i) })
        let from: (Int?) -> (angle: Double, radius: Double)? = { i in g.cubes.first { $0.id == (i.map { .thing($0) } ?? .rest) }.map { ($0.angle, $0.radius) } }
        let end = o.settled(unit: unit, own: own, name: name, from: from)
        #expect(end.seats.map(\.index) == o.seats.map(\.index) && end.seats.map(\.edge) == o.seats.map(\.edge) && end.gathered == o.gathered && end.core == o.core, "only places change")
        let plane = Orbits.Plane(), middle = Orbits.under(o.core, own, unit)
        for t in stride(from: 0, through: end.time, by: 4) {
            var full: [Orbits.Area] = []
            for s in end.seats {
                let w = name(s.index), a = Orbits.areas(plane.seen(s.angle + Orbits.pace(s.radius) * t, s.radius), .init(edge: s.edge, wide: w.wide / unit, high: w.high / unit))
                for x in [a.cube, a.name] {
                    #expect(x.gap(toMiddle: o.core, middle) > 0 && full.allSatisfy { x.gap(to: $0) > 0 }, "\(n) after \(t) seconds")
                    #expect(abs(x.x) + x.wide < Orbits.side && x.y + x.high < Orbits.top && x.y - x.high > -Orbits.low)
                }
                full += [a.cube, a.name]
            }
        }
        // Opened again with the places it had, nothing moves.
        guard end.time >= 8 else { return }
        let again = o.settled(unit: unit, own: own, name: name, from: { i in end.seats.first { $0.index == i }.map { ($0.angle, $0.radius) } })
        #expect(again == end)
    }

    /// Where it stood the last time a cube comes at once and stays.
    @Test(arguments: units) func knownOnesComeHome(_ unit: Double) {
        let sizes = (0..<8).map(OrbitsTests.kinds["steps"]!)
        let o = Orbits(sizes, whole: sizes.reduce(0, +) * 1.3, unit: unit, own: own, fits: { fits(sizes[$0], $1) }, name: { i, _ in name(i) })
        let homes = Dictionary(uniqueKeysWithValues: o.seats.map { s in (s.index.map { "/\($0)" } ?? OrbitHomes.rest, OrbitHomes.Home(angle: s.angle, radius: s.radius, edge: s.edge, wide: 0.5, high: 0.1)) })
        var moved = 0
        _ = grow("steps", 8, unit, homes: homes) { g, _ in
            for c in g.cubes { if case .thing(let i) = c.id, let h = homes["/\(i)"], c.angle != h.angle || c.radius != h.radius { moved += 1 } }
        }
        #expect(moved == 0)
    }

    /// With less motion a cube is there when its folder is counted, and then does not move.
    @Test(arguments: cases) func stillMeansStill(_ kind: String, _ n: Int) {
        var was: [Growing.Key: Growing.Cube] = [:], moved = 0
        _ = grow(kind, n, Self.units[1], isStill: true) { g, _ in
            for c in g.cubes {
                if let w = was[c.id], c.angle != w.angle || c.radius != w.radius { moved += 1 }
                #expect(c.id == .rest || c.isDone)
            }
            was = Dictionary(uniqueKeysWithValues: g.cubes.map { ($0.id, $0) })
        }
        #expect(moved == 0)
    }

    @Test func placesAreKept() throws {
        let s = try Sandbox(), support = s.workspace.library.appending(path: "Application Support"), id = "uz.cubeam.sinov"
        #expect(OrbitHomes.read(in: support, id: id) == .init())
        var h = OrbitHomes()
        h[71] = ["/Users/a/Movies": .init(angle: 0.4, radius: 2, edge: 0.8, wide: 0.5, high: 0.1)]
        h[82] = [OrbitHomes.rest: .init(angle: 1, radius: 3, edge: 0.4, wide: 0.3, high: 0.1)]
        h.save(in: support, id: id)
        #expect(OrbitHomes.read(in: support, id: id) == h && h[60].isEmpty)
        let file = OrbitHomes.file(in: support, id: id)
        #expect(try s.fm.attributesOfItem(atPath: file.path)[.posixPermissions] as? Int == 0o600)
        // It goes with the app, and a broken one is as good as none.
        #expect(OwnTraces.places(of: [id], in: s.workspace).contains { SafetyGuard.isInside(file, $0) })
        try Data("{\"steps\":{\"71\":{\"/a\":{\"angle\":1".utf8).write(to: file)
        #expect(OrbitHomes.read(in: support, id: id) == .init())
        h[71] = ["/a": .init(angle: 0, radius: 900, edge: 1, wide: 1, high: 1)]
        h.save(in: support, id: id)
        #expect(OrbitHomes.read(in: support, id: id) == .init())
    }

    /// Two rows of the list must never cross while both can be read.
    @Test func onlyTheRowsThatPassOthersAreHidden() {
        #expect(Rising.passing(from: [1, 2, 3, 4], to: [3, 1, 2, 4]) == [3])
        #expect(Rising.passing(from: [1, 2], to: [1, 9, 2]) == [9])
        #expect(Rising.passing(from: [], to: [5, 6]) == [5, 6])
        #expect(Rising.passing(from: [1, 2, 3], to: [1, 2, 3]).isEmpty)
        var luck = SystemRandomNumberGenerator()
        for _ in 0..<200 {
            let old = Array(0..<14).shuffled(using: &luck), new = Array(0..<18).shuffled(using: &luck), pass = Rising.passing(from: old, to: new)
            #expect(new.filter { !pass.contains($0) } == old.filter { !pass.contains($0) })
            #expect(Set(14..<18).isSubset(of: pass))
        }
    }
}
