import CubeamCore
import SwiftUI

/// One step of the way from the home page to where somebody stands.
struct Crumb {
    let title: String
    /// nil for the last one, which is the page itself.
    var go: (() -> Void)?
}

extension AppModel {
    /// From the home page down to this one, and on the disk down to the folder that is open.
    func crumbs(_ page: CubePage, _ list: InsideModel.List?) -> [Crumb] {
        func step(_ title: String, _ go: @escaping () -> Void) -> Crumb { Crumb(title: title) { withAnimation(.easeInOut(duration: 0.35), go) } }
        var all = [step(Section.home.title) { self.current = .home }]
        switch page {
        case .update, .welcome, .home: break
        case .search: all.append(step(Section.search.title) {})
        case .assistant: all.append(step(Section.assistant.title) {})
        case .history:
            all.append(step(Section.map.rowTitle) { self.current = .map; if let disk = self.map.path.first { self.map.go(to: disk) } })
            all.append(step(tr("Tarix")) {})
        case .part(.disk) where !map.isEmpty:
            // Nobody thinks of the home folder as a step, only of what is in it.
            for node in map.path where node.kind != .home {
                all.append(step(node.kind == .disk ? Section.map.rowTitle : MapText.name(node)) { self.inside.show(nil); self.map.go(to: node) })
            }
        case .part(let p): all.append(step(p.section?.rowTitle ?? "") { self.inside.show(nil) })
        }
        if let list, case .part(let p) = page, !p.opensAsList { all.append(step(name(of: list, in: p)) {}) }
        all[all.count - 1].go = nil
        return all
    }

    func name(of list: InsideModel.List, in part: CubePart) -> String {
        switch list { case .all: tr("Hammasi"); case .reason(let r): r.title.text; case .rest: restName(part); case .ice: tr("Muzda") }
    }
}

/// The way back in one line. Every step can be pressed but the last.
struct CubePath: View {
    let steps: [Crumb]

    var body: some View {
        // A deep folder has more steps than there is room for. The first ones then wait in a menu, the home page and the nearest folders stay in sight.
        ViewThatFits(in: .horizontal) {
            ForEach(0...max(0, steps.count - 2), id: \.self) { line(hiding: $0) }
        }
        .font(.ui(.body, .medium))
    }

    private func line(hiding count: Int) -> some View {
        HStack(spacing: 7) {
            if let home = steps.first {
                Button { home.go?() } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "house").font(.system(size: 12, weight: .medium))
                        Text(home.title)
                    }
                    .frame(height: 28)
                }
                .buttonStyle(CubeLinkStyle())
            }
            if count > 0 {
                sign
                Menu {
                    ForEach(1...count, id: \.self) { i in Button(steps[i].title) { steps[i].go?() } }
                } label: {
                    Text("…").foregroundStyle(CubeInk.mark).frame(width: 18, height: 28).contentShape(Rectangle())
                }
                .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden)
                .accessibilityLabel(steps[1...count].map(\.title).joined(separator: ", "))
            }
            ForEach(Array(steps.enumerated()).dropFirst(count + 1), id: \.offset) { _, step in
                sign
                if let go = step.go { Button(action: go) { name(step).frame(height: 28) }.buttonStyle(CubeLinkStyle()) } else { name(step).foregroundStyle(CubeInk.soft) }
            }
        }
        .fixedSize()
    }
    private func name(_ step: Crumb) -> some View { Text(step.title).lineLimit(1).truncationMode(.middle).frame(maxWidth: 200, alignment: .leading).fixedSize() }
    private var sign: some View { Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(CubeInk.soft).accessibilityHidden(true) }
}
