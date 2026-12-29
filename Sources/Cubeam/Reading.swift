import CubeamCore
import Foundation

/// Reads one section. The window and the panel's own reading find the same things, because both ask here.
struct Reading: Sendable {
    let workspace: Workspace, git: Git?, running: Set<String>
    init(_ w: Workspace, git: Git?, running: Set<String>) { workspace = w; self.git = git; self.running = running }

    /// `also` hears the second of two readers that work side by side.
    func look(at section: Section, progress: @escaping ProgressHandler, also: @escaping ProgressHandler) async throws -> LastLook {
        try await Journal.reading(section.rawValue) { try await read(section, progress: progress, also: also) } sum: { ($0.apps.isEmpty ? $0.items.count : $0.apps.count, $0.items.reduce(0) { $0 + $1.size }) }
    }
    private func read(_ section: Section, progress: @escaping ProgressHandler, also: @escaping ProgressHandler) async throws -> LastLook {
        let w = workspace
        switch section {
        case .junk: return .init(at: .now, items: try await JunkScanner(w, runningApps: running, ownBundleID: BarControl.mainID).scan(progress: progress))
        case .developer: return .init(at: .now, items: try await DeveloperScanner(w, runningApps: running).scan(progress: progress))
        case .large: return .init(at: .now, items: try await LargeFileScanner(w).scan(progress: progress))
        case .agents:
            async let traces = AgentScanner(w, runningApps: running).scan(progress: also)
            var worktrees: [CleanItem] = []
            if let git {
                let scanner = WorktreeScanner(w, git: git), repositories = try await scanner.repositories(progress: progress)
                Watch.remember(repositories)
                worktrees = try await scanner.scan(repositories, known: FinishedStore().settledPulls, progress: progress)
            }
            return .init(at: .now, items: worktrees + (try await traces))
        case .apps:
            let apps = try await AppScanner(w, runningApps: running, ownBundleID: Bundle.main.bundleIdentifier, memory: OriginKeeper.file(in: w, id: BarControl.mainID),
                                            fullAccess: w.trashOverride != nil || AppModel.hasFullAccess()).scan(progress: progress)
            return .init(at: .now, items: apps.flatMap { [$0.app] + $0.leftovers }, apps: apps)
        case .search, .assistant, .home, .copies, .freezer, .map, .history: return .init(at: .now, items: [])
        }
    }
}
