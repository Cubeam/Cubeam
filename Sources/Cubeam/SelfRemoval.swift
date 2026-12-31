import CubeamCore
import SwiftUI

/// Cubeam takes itself off the Mac. The app goes to the Trash first, while it can still say what is wrong. What it kept can only go when nobody writes there any more,
/// so a second copy of the program waits until this one has ended (`followIfAsked`) and sends the rest after it.
@MainActor enum SelfRemoval {
    nonisolated private static let argument = "--leave"
    nonisolated private static var app: URL { Bundle.main.bundleURL }
    /// A bare debug binary carries the identifier of the real app, and in the install window there is nothing to remove.
    nonisolated static var isPossible: Bool { app.pathExtension == "app" && !BarControl.isHelper && !InstallWindow.isTemporary(app) }

    static func look(_ model: AppModel) async -> OwnTraces {
        let w = model.workspace, id = BarControl.mainID, app = app
        var t = await Task.detached(priority: .userInitiated) { OwnTraces.look(id, app: app, in: w) }.value
        t.keys = AIProvider.allCases.filter { p in vaults(w).contains { $0.has(p) } }
        t.waiting = model.waitingSize
        return t
    }

    /// The key may still lie under the old identifier: a copy without a Developer ID could not carry it over (`MoveInHelper`).
    private static func vaults(_ w: Workspace) -> [Vault] { OwnTraces.leaving(BarControl.mainID, app, in: w).map { Vault(service: "\($0).assistant") } }

    /// What has to end before Cubeam can go.
    enum Wait: LocalizedError {
        case cleaning, work
        /// Programs of ours, by the words they were started with. nil when there are none.
        init?(_ others: [[String]]) {
            guard !others.isEmpty else { return nil }
            self = others.contains(where: { QuickWords.cleans($0) || FinishedWords.cleans($0) || LeftWords.cleans($0) }) ? .cleaning : .work
        }
        var words: String { self == .cleaning ? tr("Tozalaş tugaşi kutilmoqda") : tr("Boşlangan iş tugaşi kutilmoqda") }
        /// It took too long.
        var errorDescription: String? { self == .cleaning ? tr("Tozalaş hali tugamadi. Keyinroq qayta urinib köring") : tr("Boşlangan iş hali tugamadi. Keyinroq qayta urinib köring") }
    }
    /// What is under way in this window.
    static func wait(_ model: AppModel) -> Wait? {
        guard model.working > 0 else { return nil }
        let cleans = model.stopFinished != nil || Section.allCases.contains { $0 != .freezer && (model[$0].phase == .cleaning || model[$0].isErasing) }
        return cleans ? .cleaning : .work
    }

    /// Ends the app when it has gone. Otherwise everything is as it was, and the reason is thrown. `tell` hears what is waited for.
    static func begin(_ model: AppModel, _ watch: Watch, tell: @escaping @MainActor @Sendable (Wait?) -> Void) async throws {
        model.beginWork()
        do { try await go(in: model.workspace, tell: tell) { model.settleAll() } } catch {
            model.endWork()
            watch.comeBack()
            BarControl.show()
            throw error
        }
    }
    private static func go(in w: Workspace, tell: @escaping @MainActor @Sendable (Wait?) -> Void = { _ in }, last: () -> Void) async throws -> Never {
        guard isPossible else { throw SafetyError.protectedPlace }
        let app = app
        // macOS lets go of them only while the app still stands in its place.
        await BarControl.leave()
        await Watch.leave()
        let left = await OwnTraces.waitForOthers(in: app, limit: 20, onlyReads: { $0.contains(DiaryWork.argument) || QuickWords.onlyReads($0) || LeftWords.onlyReads($0) }) { tell(Wait($0)) }
        if let wait = Wait(left) { throw wait }
        tell(nil)
        // A worktree that was left half-way goes back now: later nobody would know of it.
        await Task.detached(priority: .userInitiated) { FinishedWords.desk(w)?.tidy() }.value
        Asking.finishMoving()
        guard let child = await follower() else { throw SafetyError.toolFailed }
        do { try await Remover(w, git: nil, runningApps: { [] }).moveOwn(app, of: BarControl.mainID) } catch { kill(child, SIGTERM); throw error }
        for vault in vaults(w) { AIProvider.allCases.forEach(vault.remove) }
        OwnTraces.forgetPermissions(BarControl.mainID, app: app, in: w)
        last()
        exit(0)
    }

    /// Started while the app is still whole. Its number, once it says that it is ready.
    nonisolated private static func follower() async -> pid_t? {
        guard let program = Bundle.main.executablePath else { return nil }
        return await withCheckedContinuation { c in
            DispatchQueue.global(qos: .userInitiated).async {
                var child: pid_t?, isAnswered = false
                _ = OwnName.follow(program, [argument], began: { child = $0 }) { line in
                    if !isAnswered { isAnswered = true; c.resume(returning: line == ready ? child : nil) }
                }
                if !isAnswered { c.resume(returning: nil) }
            }
        }
    }
    nonisolated private static let ready = "ready"
    nonisolated private static var workspace: Workspace {
        var w = FinishedWords.workspace()
        #if DEBUG
        if let trash = ProcessInfo.processInfo.environment["CUBEAM_LEAVE"] { w.trashOverride = URL(filePath: trash) }
        #endif
        return w
    }

    /// The second copy. It touches nothing unless the app has ended and has really gone from its place.
    nonisolated static func followIfAsked() {
        #if DEBUG
        tryIfAsked()
        #endif
        guard CommandLine.arguments.contains(argument) else { return }
        guard isPossible else { exit(1) }
        let app = app, id = BarControl.mainID, parent = getppid(), w = workspace
        signal(SIGPIPE, SIG_IGN)
        print(ready)
        fflush(stdout)
        // The question for the password may stand open for minutes.
        while getppid() == parent { usleep(100_000) }
        guard !FileManager.default.fileExists(atPath: app.path) else { exit(0) }
        Task.detached(priority: .userInitiated) {
            // macOS writes some of it down a moment after a program has ended. It also ends what a program left running about a second after it, so the first rounds follow each other closely.
            for (round, pause) in [0.2, 0.2, 0.3, 2, 2].enumerated() {
                let left = await OwnTraces.clear(id, app: app, in: w)
                if !left.isEmpty { NSLog("Cubeam leaving: \(left.count) left") }
                // Forgetting them leaves an empty file behind a moment later. The other rounds only take that away.
                if round == 0 || round == 3 { OwnTraces.forgetSettings(id, app: app, in: w) }
                try? await Task.sleep(for: .seconds(pause))
            }
            exit(0)
        }
        dispatchMain()
    }
}

#if DEBUG
extension SelfRemoval {
    /// `--leave-now` in a test copy with an identifier of its own: goes at once, without a window, with a pretend key. With `CUBEAM_LEAVE=/folder` that folder is the Trash.
    nonisolated private static func tryIfAsked() {
        guard CommandLine.arguments.contains("--leave-now") else { return }
        guard isPossible, !["uz.chinni.app", "uz.cubeam.app"].contains(BarControl.mainID) else { print("only a test copy"); exit(1) }
        Task { @MainActor in
            _ = Vault.live.save("pretend-key", for: .claude)
            print(OwnTraces.look(BarControl.mainID, app: Bundle.main.bundleURL, in: workspace))
            do { try await go(in: workspace) {} } catch { print("stays: \(SafetyError.words(error))"); exit(1) }
        }
        dispatchMain()
    }
}
#endif

/// What goes, what stays, and one button.
struct SelfRemovalSheet: View {
    let traces: OwnTraces
    /// Under way. Nothing can be pressed then.
    var isGoing = false
    /// What has to end first.
    var wait: SelfRemoval.Wait?
    /// Why nothing came of it.
    var problem: String?
    let remove: () -> Void
    let cancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(tr("Cubeamʼni Macʼdan öçiriş")).display(.medium).accessibilityAddTraits(.isHeader)
            Text(tr("Dastur yopiladi va Savatga köçadi. Savat böşatilgaç, Macʼda Cubeam fayllari qolmaydi.")).font(.ui(.body)).foregroundStyle(.soft).padding(.top, 6)
            head(tr("Öçiriladi"))
            list {
                row("cube", "Cubeam", size: traces.app?.size)
                row("gearshape", tr("Sozlamalar va yiğilgan maʼlumot"), tr("Disk tarixi, tarmoqlar, röyxatlar"), size: traces.dataSize)
                if !traces.keys.isEmpty { row("key", tr("Yordamçi kaliti"), tr("Darhol öçadi: \(traces.keys.map(\.name).joined(separator: ", "))")) }
                if traces.returnable > 0 { row("arrow.triangle.branch", tr("Worktreeʼlarni qaytariş"), tr("Cubeam öçirgan \(traces.returnable) ta worktreeʼni qaytarib bölmay qoladi")) }
            }
            if !traces.frozen.isEmpty || traces.waiting > 0 || traces.hasShared {
                head(tr("Qoladi"))
                list {
                    ForEach(traces.frozen, id: \.folder) { f in
                        row("snowflake", tr("\(f.count) ta muzlatilgan loyiha"), tr("“\(f.folder.lastPathComponent)” papkasida. Cubeamʼsiz ham oçiladi"), size: f.size, isOn: false) { RevealButton(url: f.folder) }
                    }
                    if traces.waiting > 0 { row("trash", tr("Avval tozalangan fayllar"), tr("Savatda turibdi"), size: traces.waiting, isOn: false) }
                    if traces.hasShared { row("chart.bar", tr("Yuborilgan anonim maʼlumot"), tr("Serverda, ismsiz"), isOn: false) }
                }
            }
            if isGoing || wait != nil {
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small)
                    Text(wait?.words ?? tr("Cubeam öçirilmoqda")).font(.ui(.note))
                }
                .padding(.top, 16)
                .accessibilityElement(children: .combine)
            } else if let problem { Label(problem, systemImage: "exclamationmark.triangle").font(.ui(.note)).fixedSize(horizontal: false, vertical: true).padding(.top, 16) }
            SheetButtons {
                Button(tr("Bekor qiliş"), action: cancel).buttonStyle(QuietButtonStyle()).keyboardShortcut(.cancelAction)
                // Without a key: nobody should lose the app by pressing Return.
                Button(tr("Öçiriş"), action: remove).buttonStyle(GlazeButtonStyle()).disabled(wait != nil)
            }
            .disabled(isGoing)
            .padding(.top, 24)
        }
        .padding(28)
        .frame(width: 520, alignment: .leading)
        .interactiveDismissDisabled(isGoing)
    }

    private func head(_ text: String) -> some View {
        Text(text).font(.ui(.note, .semibold)).foregroundStyle(.soft).padding(.top, 20).padding(.bottom, 8).padding(.leading, 2).accessibilityAddTraits(.isHeader)
    }
    private func list(@ViewBuilder _ rows: () -> some View) -> some View {
        VStack(spacing: 0, content: rows)
            .padding(.vertical, 5)
            .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
    private func row(_ symbol: String, _ title: String, _ note: String = "", size: Int64? = nil, isOn: Bool = true, @ViewBuilder end: () -> some View = { EmptyView() }) -> some View {
        HStack(spacing: 12) {
            SettingTile(symbol: symbol, isOn: isOn)
            VStack(alignment: .leading, spacing: 0) {
                Text(title).font(.ui(.body, .medium))
                if !note.isEmpty { Text(note).font(.ui(.note)).foregroundStyle(.soft) }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            end()
            if let size { Text(Format.size(size)).font(.ui(.note, digits: true)).foregroundStyle(.soft).fixedSize() }
        }
        .padding(.horizontal, 14).padding(.vertical, 7)
        .frame(minHeight: 50)
        .accessibilityElement(children: .combine)
    }
}
