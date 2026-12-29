import CubeamCore
import SwiftUI

extension AppModel {
    /// How far a clean-up has come that was begun from a sentence, in the search or with the assistant. nil while there is none.
    func work(of m: SectionModel) -> CubeStage? {
        switch m.phase {
        case .intro, .scanning, .results: return nil
        case .cleaning: return .cleaning
        case .done:
            if m.isErasing { return .erasing }
            if m.outcome.erased || m.outcome.trashed.isEmpty && !m.outcome.removed.isEmpty { return .free }
            return inside.asks ? .asking : .trash
        }
    }
}

/// From the first thing that goes to the Trash until its room is free again: the same words around the cube, wherever the clean-up was begun.
struct CubeWork: View {
    let model: SectionModel
    let stage: CubeStage
    let at: CubeLayout
    @Environment(AppModel.self) private var app
    @State private var showsFailures = false

    var body: some View {
        let o = model.outcome
        ZStack {
            CubeHeading(text: title(o)) { under(o) }
                .animation(.snappy(duration: 0.3), value: stage)
                .frame(width: min(620, at.size.width - 150))
                .position(x: at.middle, y: at.title)
            line(o).frame(width: 420).position(x: at.middle, y: at.line)
            CubeButtons(at: at) { left(o) } main: { main(o) } right: { right(o) }
        }
        .disabled(model.isReturning)
        .animation(.easeInOut(duration: 0.3), value: stage)
        .sheet(isPresented: $showsFailures) {
            FailureSheet(failures: o.failures, retry: o.failures.contains(where: \.canRetry) ? { showsFailures = false; app.retry(model.section) } : nil) { showsFailures = false }
                .presentationBackground(.dialog)
        }
    }

    private func title(_ o: Outcome) -> String {
        switch stage {
        case .cleaning, .erasing: CubeWords.amount(model.meter, isErasing: stage == .erasing)
        case .asking: tr("\(Format.size(o.trashed.reduce(0) { $0 + $1.item.size })) butunlay öçiriladi")
        case .free: CubeWords.free(o)
        case .trash where o.isHalfway: CubeWords.free(o)
        default: o.removed.isEmpty ? tr("Fayllar köçirilmadi") : tr("\(Format.size(o.trashed.reduce(0) { $0 + $1.item.size })) Savatga köçirildi")
        }
    }

    @ViewBuilder private func under(_ o: Outcome) -> some View {
        switch stage {
        case .cleaning, .erasing: if let meter = model.meter { Text(CubeWords.count(meter, isErasing: stage == .erasing)) }
        case .asking: Text(tr("Fayllarni qayta tiklab bölmaydi"))
        default:
            HStack(spacing: 10) {
                Text(model.notice?.text ?? (stage == .free ? CubeWords.room(o, goal: o.isForGood ? app.assistant.plan?.goal : nil) : CubeWords.trash(o)))
                if !o.failures.isEmpty { Button(tr("\(o.failures.count) tasi öçirilmadi")) { showsFailures = true }.buttonStyle(CubeLinkStyle()) }
            }
        }
    }

    @ViewBuilder private func line(_ o: Outcome) -> some View {
        switch stage {
        case .cleaning, .erasing: if let p = model.meter?.progress { CubeProgress(name: p.name, done: p.done) }
        case .trash, .free: if o.failures.isEmpty, o.removed.contains(where: { if case .worktree = $0.item.kind { true } else { false } }) { WatchOffer() } else { StayedLine(stayed: o.stayed) }
        default: EmptyView()
        }
    }

    @ViewBuilder private func main(_ o: Outcome) -> some View {
        switch stage {
        case .cleaning, .erasing: Button(tr("Töxtatiş")) { model.meter?.stop() }.keyboardShortcut(.cancelAction).disabled(model.meter.map { $0.wasStopped || $0.progress.isOver } ?? true)
        case .asking: Button(tr("Butunlay öçiriş")) { app.inside.asks = false; app.eraseTrashed(model.section) }
        // Without a key: what cannot be brought back is not to be pressed in passing.
        case .trash where !o.trashed.isEmpty: Button(tr("Joyni böşatiş")) { app.inside.asks = true }
        default: Button(tr("Tayyor")) { app.finish(model.section) }.keyboardShortcut(.defaultAction)
        }
    }
    @ViewBuilder private func left(_ o: Outcome) -> some View {
        switch stage {
        case .trash: if !o.trashed.isEmpty, !o.isOld { Button(tr("Qaytariş")) { app.putBack(model.section) }.keyboardShortcut("z") }
        case .asking: Button(tr("Bekor qiliş")) { app.inside.asks = false }.keyboardShortcut(.cancelAction)
        default: EmptyView()
        }
    }
    @ViewBuilder private func right(_ o: Outcome) -> some View {
        if stage == .trash, !o.trashed.isEmpty { Button(tr("Tayyor")) { app.finish(model.section) }.keyboardShortcut(.defaultAction) }
    }
}
