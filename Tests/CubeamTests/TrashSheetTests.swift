#if DEBUG
import Foundation
import Testing
@testable import Cubeam
@testable import CubeamCore

/// What lies in the Trash of a made-up Mac: which page tells of it, and how much it says.
@MainActor @Suite struct TrashSheetTests {
    /// The app at its start, with `earlier` left in the Trash by earlier clean-ups.
    private func start(_ mac: PretendMac, earlier: [Removed] = []) throws -> AppModel {
        TrashLedger.save(earlier, to: TrashLedger.file(in: mac.workspace, id: BarControl.mainID))
        setenv("CUBEAM_SANDBOX", mac.root.path, 1)
        defer { unsetenv("CUBEAM_SANDBOX") }
        let model = AppModel()
        try #require(model.workspace.trashOverride != nil)
        return model
    }
    private func end(_ model: AppModel, _ s: Cubeam.Section, _ removed: [Removed], gone: Set<String> = []) {
        model[s].outcome = Outcome(removed: removed, erased: !gone.isEmpty, gone: gone)
        model[s].phase = .done
    }
    private func names(_ model: AppModel, _ s: Cubeam.Section) -> [String] { model.inTrash(s).map(\.item.name).sorted() }

    /// The link of the panel, while the result of a clean-up stands on the home page.
    @Test func opensOverAResult() async throws {
        let mac = try PretendMac(), new = try await mac.trashed("yangi"), model = try start(mac)
        end(model, .home, [new])
        model.showWaiting()
        #expect(model.current == .home && model.trashSheet == .home && names(model, .home) == ["yangi"])
        // The page it belongs to is still there.
        #expect(model[.home].phase == .done)
    }

    /// The panel counts all of it, and so does the sheet.
    @Test func tellsOfEarlierOnesToo() async throws {
        let mac = try PretendMac(), old = try await mac.trashed("eski"), new = try await mac.trashed("yangi"), model = try start(mac, earlier: [old])
        end(model, .home, [new])
        model.showWaiting()
        #expect(model.trashSheet == .home && names(model, .home) == ["eski", "yangi"])
        #expect(model[.home].phase != .done)
    }

    /// Nothing of the result itself is left there.
    @Test func opensOverAnErasedResult() async throws {
        let mac = try PretendMac(), old = try await mac.trashed("eski"), new = try await mac.trashed("yangi"), model = try start(mac, earlier: [old])
        end(model, .home, [new], gone: [new.item.id])
        model.showWaiting()
        #expect(model.trashSheet == .home && names(model, .home) == ["eski"])
    }

    /// The result of one section has it, and its own page tells of it.
    @Test func leadsToTheSection() async throws {
        let mac = try PretendMac(), new = try await mac.trashed("yangi"), model = try start(mac)
        end(model, .junk, [new])
        model.showWaiting()
        #expect(model.current == .junk && model.trashSheet == .junk && names(model, .junk) == ["yangi"])
    }

    @Test func anEmptyTrashOpensNothing() throws {
        let mac = try PretendMac(), model = try start(mac)
        model.showWaiting()
        #expect(model.current == .home && model.trashSheet == nil)
    }

    @Test func titleFollowsTheTicks() async throws {
        let mac = try PretendMac(), two = try await mac.trashed("ikki", 2_000_000_000), one = try await mac.trashed("bir", 1_000_000_000), all = [two, one]
        #expect(TrashSheet.title(all, Set(all.map(\.item.id))) == tr("Savatda \(Format.size(3_000_000_000)) qoldi"))
        #expect(TrashSheet.title(all, [two.item.id]) == tr("Savatda \(Format.size(2_000_000_000)) tanlandi"))
        #expect(TrashSheet.title(all, []) == tr("Fayllar tanlanmagan"))
        #expect(TrashSheet.figure(all, [one.item.id]) == Format.size(1_000_000_000) && TrashSheet.figure([two], [one.item.id]) == tr("qoladi"))
    }

    /// What only Finder can erase is told of and not offered. A folder of macOS stands here for a closed one, and is only looked at.
    @Test func whatIsForFinderHasNoTick() async throws {
        let mac = try PretendMac(), there = URL(filePath: "/usr/libexec"), one = try await mac.trashed("bir", 1_000_000_000)
        let box = Removed(item: CleanItem(url: there, kind: .junk, name: "Katta, Kichik", group: "", size: 2_000_000_000, verdict: .review), moves: [.init(from: there, to: there)])
        let model = try start(mac, earlier: [box, one])
        model.showWaiting()
        #expect(names(model, .home) == ["Katta, Kichik", "bir"] && model.waitingSize == 3_000_000_000)
        let sheet = TrashSheet(section: .home, removed: model.inTrash(.home), gone: [])
        #expect(sheet.closed.map(\.item.name) == ["Katta, Kichik"] && box.isForFinder && box.needsFinder && !one.isForFinder)
    }

    /// Cubeam cannot go while something is under way, and says what it is.
    @Test func removalSaysWhatItWaitsFor() throws {
        let mac = try PretendMac(), model = try start(mac)
        #expect(SelfRemoval.wait(model) == nil)
        model.beginWork()
        #expect(SelfRemoval.wait(model) == .work)
        model[.junk].phase = .cleaning
        #expect(SelfRemoval.wait(model) == .cleaning)
        model[.junk].phase = .intro
        model.endWork()
        #expect(SelfRemoval.wait(model) == nil)

        let program = "/Applications/Cubeam.app/Contents/MacOS/Cubeam"
        #expect(SelfRemoval.Wait([]) == nil && SelfRemoval.Wait([[program, "--watch"]]) == .work && SelfRemoval.Wait([[program, "--quick", "back"]]) == .work)
        #expect(SelfRemoval.Wait([[program, "--watch"], [program, "--quick", "clean", "sum=1"]]) == .cleaning && SelfRemoval.Wait([[program, "--worktrees", "erase", "{}"]]) == .cleaning)
        #expect(SafetyError.words(SelfRemoval.Wait.cleaning) == tr("Tozalaş hali tugamadi. Keyinroq qayta urinib köring"))
    }
}

/// A home folder that goes with the test.
private final class PretendMac {
    let root = FileManager.default.temporaryDirectory.appending(path: "cubeam-savat-\(UUID().uuidString)").resolvingSymlinksInPath()
    var workspace: Workspace { .sandbox(root) }
    init() throws { try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true) }
    deinit { try? FileManager.default.removeItem(at: root) }

    func trashed(_ name: String, _ size: Int64 = 300) async throws -> Removed {
        let folder = workspace.library.appending(path: "Caches/\(name)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data(count: 300).write(to: folder.appending(path: "a.txt"))
        return try await Remover(workspace, git: nil, runningApps: { [] }).moveToTrash(CleanItem(url: folder, kind: .junk, name: name, group: "", size: size, verdict: .safe))
    }
}
#endif
