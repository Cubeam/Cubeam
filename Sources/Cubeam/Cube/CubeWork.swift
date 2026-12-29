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
            return .trash
        }
    }
}

/// From the first thing that goes to the Trash until its room is free again: the same words around the cube, wherever the clean-up was begun.
struct CubeWork: View {
    let model: SectionModel
    let stage: CubeStage
    let at: CubeLayout
    @Environment(AppModel.self) private var app
    @Environment(Watch.self) private var watch
    @State private var showsFailures = false

    var body: some View {
        let o = model.outcome
        ZStack {
            CubeHeading(text: title(o)) { under(o) }
                .animation(.snappy(duration: 0.3), value: stage)
                .frame(width: min(620, at.size.width - 150))
                .position(x: at.middle, y: at.title)
            line.frame(width: 640).position(x: at.middle, y: at.line)
            CubeButtons(at: at) { EmptyView() } main: { main } right: { EmptyView() }
            UndoKey(isOn: stage == .trash && !o.trashed.isEmpty) { app.putBack(model.section) }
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
        default: CubeWords.result(o)
        }
    }

    @ViewBuilder private func under(_ o: Outcome) -> some View {
        switch stage {
        case .cleaning, .erasing: if let meter = model.meter { Text(CubeWords.count(meter, isErasing: stage == .erasing)) }
        default: lines.under(CubeWords.under(o, goal: o.isForGood ? app.assistant.plan?.goal : nil)) { showsFailures = true }
        }
    }

    private var lines: ResultLines { ResultLines(app: app, watch: watch, model: model) }
    @ViewBuilder private var line: some View {
        switch stage {
        case .cleaning, .erasing: if let p = model.meter?.progress { CubeProgress(name: p.name, done: p.done) }
        case .trash, .free: lines.line
        default: EmptyView()
        }
    }

    @ViewBuilder private var main: some View {
        switch stage {
        case .cleaning, .erasing: Button(tr("Töxtatiş")) { model.meter?.stop() }.keyboardShortcut(.cancelAction).disabled(model.meter.map { $0.wasStopped || $0.progress.isOver } ?? true)
        default: Button(tr("Tayyor")) { app.finish(model.section) }.keyboardShortcut(.defaultAction)
        }
    }
}
